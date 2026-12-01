from datetime import datetime, timedelta

import pytest

from services.renko_v6 import IST, RenkoStore, advance, size_from_history, stream_key


def milliseconds(day, hour=9, minute=15):
    return int(datetime(2026, 12, day, hour, minute, tzinfo=IST).timestamp() * 1000)


@pytest.mark.parametrize("broker", ["fyers", "kotak"])
@pytest.mark.parametrize("exchange,symbol", [("NSE_INDEX", "NIFTY"), ("BSE_INDEX", "SENSEX")])
def test_confirmed_bricks_survive_restart_gap_and_next_day(tmp_path, broker, exchange, symbol):
    key = stream_key("pilot", broker, exchange, symbol)
    path = tmp_path / "renko.sqlite3"
    store = RenkoStore(path)
    assert store.configure(key, "2026-12-01", 1000, "ATR") == 1000
    start = milliseconds(1)
    for offset, price in enumerate((2_600_000, 2_601_000, 2_600_000, 2_599_000, 2_596_000)):
        assert store.ingest(key, "connection-1", start + offset, start, price)
    original = store.read(key)
    assert [event["bricks"] for event in original] == [
        [], [[2_600_000, 2_601_000]], [], [[2_600_000, 2_599_000]],
        [[2_599_000, 2_598_000], [2_598_000, 2_597_000], [2_597_000, 2_596_000]],
    ]
    reopened = RenkoStore(path)
    assert reopened.configure(key, "2026-12-01", 500, "new estimate") == 1000
    assert reopened.read(key) == original
    after = original[-1]["id"]
    reconnect = start + 100
    assert reopened.ingest(key, "connection-2", reconnect, reconnect, 2_640_000)
    assert reopened.ingest(key, "connection-2", reconnect + 1, reconnect, 2_641_000)
    assert not reopened.ingest(key, "connection-2", reconnect + 2, start, 2_639_000)
    new_events = reopened.read(key, after)
    assert new_events[0]["boundary"] == "gap"
    assert new_events[0]["bricks"] == []
    assert new_events[1]["bricks"] == [[2_640_000, 2_641_000]]
    assert reopened.configure(key, "2026-12-02", 1600, "ATR") == 1600
    tomorrow = milliseconds(2)
    assert reopened.ingest(key, "connection-2", tomorrow, tomorrow, 2_660_000)
    assert reopened.ingest(key, "connection-2", tomorrow + 1, tomorrow, 2_661_600)
    assert reopened.read(key)[-2]["boundary"] == "session"
    assert reopened.read(key)[-1]["bricks"] == [[2_660_000, 2_661_600]]
    assert reopened.read(key)[:len(original)] == original
    assert reopened.read(stream_key("another-user", broker, exchange, symbol)) == []


def test_wilder_atr_only_uses_prior_regular_sessions():
    start = datetime(2026, 12, 1, 9, 15, tzinfo=IST)
    bars = [
        {"timestamp": (start + timedelta(minutes=5*i)).timestamp(), "high": 110, "low": 100, "close": 105}
        for i in range(14)
    ]
    assert size_from_history(bars, "2026-12-02") == 1000
    assert size_from_history(bars, "2026-12-01") is None
    assert size_from_history(bars[1:], "2026-12-02") is None


def test_reverse_only_after_two_boxes():
    assert advance(1000, -1, 1199, 100).bricks == ()
    assert advance(1000, -1, 1200, 100).bricks == ((1100, 1200),)


def test_chart_endpoint_scopes_events_to_logged_in_broker(tmp_path, monkeypatch):
    from flask import Flask
    from blueprints import renko_v6 as route

    app = Flask(__name__)
    app.secret_key = "renko-test-only"
    app.register_blueprint(route.renko_v6_bp)
    monkeypatch.setattr("utils.session.is_session_valid", lambda: True)
    repository = RenkoStore(tmp_path / "renko.sqlite3")
    monkeypatch.setattr(route, "store", lambda: repository)
    stamp = milliseconds(1)
    for broker, price in [("fyers", 2_600_000), ("kotak", 2_601_000)]:
        key = stream_key("pilot", broker, "NSE_INDEX", "NIFTY")
        repository.configure(key, "2026-12-01", 1000, "ATR")
        repository.ingest(key, "connection-1", stamp, stamp, price)
        repository.ingest(key, "connection-1", stamp + 1, stamp, price + 500)
        repository.ingest(key, "connection-1", stamp + 2, stamp, price + 1000)
    client = app.test_client()
    with client.session_transaction() as current:
        current.update(user="pilot", broker="fyers")
    result = client.get("/trading/api/renko-v6?symbol=NIFTY&exchange=NSE_INDEX")
    assert result.status_code == 200
    assert result.headers["Cache-Control"] == "no-store"
    first, latest = result.json["events"]
    assert first["boundary"] == "session"
    assert latest["bricks"] == [[2_600_000, 2_601_000]]
    after = client.get(f"/trading/api/renko-v6?symbol=NIFTY&exchange=NSE_INDEX&after={latest['id']}")
    assert after.json["events"] == []
