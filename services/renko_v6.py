"""Deterministic, durable price-event Renko. Prices are integer hundredths."""
from contextlib import closing, contextmanager
from dataclasses import dataclass
from datetime import date, datetime, time
from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
from pathlib import Path
from functools import lru_cache
import sqlite3
from threading import Condition
import time as clock
from zoneinfo import ZoneInfo

STORE_PATH = Path("db/renko_v6.sqlite3")

IST = ZoneInfo("Asia/Kolkata")
PILOT = {("NSE_INDEX", "NIFTY"), ("BSE_INDEX", "SENSEX")}


def units(value):
    try:
        price = Decimal(str(value))
        if price.is_finite() and 0 < price < 10_000_000:
            return int((price * 100).to_integral_value(rounding=ROUND_HALF_UP))
    except (InvalidOperation, ValueError):
        pass
    return 0


def session_at(epoch_ms):
    local = datetime.fromtimestamp(epoch_ms / 1000, IST)
    if time(9, 15) <= local.time() < time(15, 30):
        return local.date().isoformat()
    return None


def size_from_history(bars, session, period=14):
    """Use contiguous completed five-minute bars from a prior regular session."""
    latest = {}
    width = 300_000
    for bar in bars:
        try:
            stamp = int(bar["timestamp"])
            stamp = stamp if stamp > 10_000_000_000 else stamp * 1000
            day = session_at(stamp)
            high, low, close = (units(bar[k]) for k in ("high", "low", "close"))
            if day and day < session and stamp % width == 0 and 0 < low <= close <= high:
                latest[stamp] = (day, high, low, close)
        except (KeyError, TypeError, ValueError, OverflowError, OSError):
            continue
    prior = None
    atr = None
    seed = []
    for stamp, (day, high, low, close) in sorted(latest.items()):
        if prior is None or prior[0] != stamp - width or prior[1] != day:
            atr, seed = None, []
            spread = high - low
        else:
            spread = max(high - low, abs(high - prior[2]), abs(low - prior[2]))
        if atr is None:
            seed.append(spread)
            if len(seed) == period:
                atr = Decimal(sum(seed)) / period
        else:
            atr = (atr * (period - 1) + spread) / period
        prior = (stamp, day, close)
    if atr is None or atr <= 0:
        return None
    return max(1, int(atr.to_integral_value(rounding=ROUND_HALF_UP)))


@dataclass(frozen=True)
class Step:
    close: int
    direction: int
    bricks: tuple[tuple[int, int], ...]


def advance(close, direction, price, size):
    """Append full continuation bricks or wait for two boxes to reverse."""
    delta = price - close
    movement = (delta > 0) - (delta < 0)
    count = abs(delta) // size
    reversal = direction != 0 and movement != direction
    if count < (2 if reversal else 1):
        return Step(close, direction, ())
    first = 1 if reversal else 0
    bricks = tuple(
        (close + movement * i * size, close + movement * (i + 1) * size)
        for i in range(first, count)
    )
    return Step(bricks[-1][1], movement, bricks)


class RenkoStore:
    def __init__(self, path: Path):
        self.path = path
        path.parent.mkdir(parents=True, exist_ok=True)
        with self.connection() as db:
            db.execute("PRAGMA journal_mode=WAL")
            db.executescript("""
                CREATE TABLE IF NOT EXISTS sessions (
                    stream TEXT NOT NULL, day TEXT NOT NULL, size INTEGER NOT NULL,
                    source TEXT NOT NULL, segment TEXT, close INTEGER,
                    direction INTEGER NOT NULL DEFAULT 0, last_time INTEGER, last_received INTEGER,
                    PRIMARY KEY (stream, day)
                );
                CREATE TABLE IF NOT EXISTS events (
                    id INTEGER PRIMARY KEY, stream TEXT NOT NULL, day TEXT NOT NULL,
                    segment TEXT NOT NULL, received INTEGER NOT NULL,
                    feed_time INTEGER NOT NULL, price INTEGER NOT NULL, boundary TEXT
                );
                CREATE INDEX IF NOT EXISTS renko_events_stream_id ON events(stream, id);
                CREATE TABLE IF NOT EXISTS bricks (
                    event INTEGER NOT NULL, ordinal INTEGER NOT NULL,
                    open INTEGER NOT NULL, close INTEGER NOT NULL,
                    PRIMARY KEY (event, ordinal)
                );
            """)

    @contextmanager
    def connection(self):
        with closing(sqlite3.connect(self.path, timeout=2)) as db:
            db.row_factory = sqlite3.Row
            with db:
                yield db

    def configure(self, stream, day, size, source):
        with self.connection() as db:
            db.execute(
                "INSERT OR IGNORE INTO sessions(stream, day, size, source) VALUES (?,?,?,?)",
                (stream, day, size, source),
            )
            return db.execute(
                "SELECT size FROM sessions WHERE stream=? AND day=?", (stream, day)
            ).fetchone()["size"]

    def size(self, stream, day):
        with self.connection() as db:
            row = db.execute(
                "SELECT size FROM sessions WHERE stream=? AND day=?", (stream, day)
            ).fetchone()
            return row["size"] if row else None

    def ingest(self, stream, segment, received, feed_time, price):
        day = session_at(received)
        if not day or session_at(feed_time) != day or feed_time > received + 5000:
            return False
        with self.connection() as db:
            db.execute("BEGIN IMMEDIATE")
            row = db.execute(
                "SELECT * FROM sessions WHERE stream=? AND day=?", (stream, day)
            ).fetchone()
            if row is None or (row["last_time"] or 0) > feed_time:
                return False
            boundary = None
            if row["close"] is None:
                boundary = "session"
            elif row["segment"] != segment or received - row["last_received"] > 60_000:
                boundary = "gap"
            if not boundary and abs(price - row["close"]) // row["size"] > 200:
                return False
            step = Step(price, 0, ()) if boundary else advance(
                row["close"], row["direction"], price, row["size"]
            )
            event = db.execute(
                """INSERT INTO events(stream, day, segment, received, feed_time, price, boundary)
                   VALUES (?,?,?,?,?,?,?)""",
                (stream, day, segment, received, feed_time, price, boundary),
            ).lastrowid
            db.executemany(
                "INSERT INTO bricks VALUES (?,?,?,?)",
                [(event, i, o, c) for i, (o, c) in enumerate(step.bricks)],
            )
            db.execute(
                """UPDATE sessions SET segment=?, close=?, direction=?, last_time=?, last_received=?
                   WHERE stream=? AND day=?""",
                (segment, step.close, step.direction, feed_time, received, stream, day),
            )
            return True

    def read(self, stream, after=0, limit=500, visible_only=False):
        with self.connection() as db:
            events = [
                dict(row) for row in db.execute(
                    """SELECT e.id,e.day,e.received,e.feed_time,e.price,e.boundary,s.size
                       FROM events e JOIN sessions s USING (stream,day)
                       WHERE e.stream=? AND e.id>?
                       AND (NOT ? OR e.boundary IS NOT NULL OR
                            EXISTS (SELECT 1 FROM bricks WHERE event=e.id))
                       ORDER BY e.id LIMIT ?""",
                    (stream, after, visible_only, limit),
                )
            ]
            if not events:
                return events
            by_id = {e["id"]: e for e in events}
            for event in events:
                event["bricks"] = []
            for row in db.execute(
                """SELECT b.event,b.open,b.close FROM bricks b JOIN events e ON e.id=b.event
                   WHERE e.stream=? AND b.event BETWEEN ? AND ? ORDER BY b.event,b.ordinal""",
                (stream, events[0]["id"], events[-1]["id"]),
            ):
                by_id[row["event"]]["bricks"].append([row["open"], row["close"]])
            return events

changed = Condition()
SOURCES = {"fyers", "kotak"}


def stream_key(user, broker, exchange, symbol):
    if user and broker in SOURCES and (exchange, symbol) in PILOT:
        return f"{broker}:{exchange}:{symbol}:{user}"
    return None


@lru_cache(maxsize=1)
def store():
    return RenkoStore(STORE_PATH)


@lru_cache(maxsize=16)
def session_window(day, exchange):
    from database.market_calendar_db import get_effective_session_window

    return get_effective_session_window(date.fromisoformat(day), exchange.removesuffix("_INDEX"))


def capture(user, broker, exchange, symbol, segment, timestamp, value):
    key = stream_key(user, broker, exchange, symbol)
    if not key or not segment or not timestamp or not STORE_PATH.is_file():
        return
    try:
        now = clock.time_ns() // 1_000_000
        feed = int(timestamp)
        if feed < 10_000_000_000:
            feed *= 1000
        price = units(value)
        day = session_at(now)
        if not price or not day or not -5_000 <= now - feed <= 15_000:
            return
        window = session_window(day, exchange)
        if not window or not window["start_ms"] <= feed < window["end_ms"]:
            return
        if store().ingest(key, segment, now, feed, price):
            with changed:
                changed.notify_all()
    except (TypeError, ValueError, OSError, sqlite3.Error):
        from utils.logging import get_logger
        get_logger(__name__).exception("Could not capture V6 index update")
