from datetime import datetime, timedelta
import time

from flask import Blueprint, jsonify, request, session

from database.auth_db import get_api_key_for_tradingview
from services.history_service import get_history
from services.renko_v6 import IST, changed, size_from_history, store, stream_key
from utils.session import check_session_validity

renko_v6_bp = Blueprint("renko_v6", __name__)


@renko_v6_bp.get("/trading/api/renko-v6")
@check_session_validity
def renko_v6():
    symbol = request.args.get("symbol", "")
    exchange = request.args.get("exchange", "")
    user = session.get("user")
    key = stream_key(user, session.get("broker"), exchange, symbol)
    if key is None:
        return jsonify(status="unsupported"), 400
    after = max(0, request.args.get("after", 0, type=int))
    repository = store()
    day = datetime.now(IST).date()
    size = repository.size(key, day.isoformat())
    if size is None and request.args.get("prepare") == "1":
        api_key = get_api_key_for_tradingview(user)
        if api_key:
            success, body, _ = get_history(
                symbol=symbol, exchange=exchange, interval="5m", api_key=api_key,
                start_date=(day - timedelta(days=8)).isoformat(),
                end_date=(day - timedelta(days=1)).isoformat(),
            )
            if success:
                estimate = size_from_history(body.get("data", []), day.isoformat())
                if estimate:
                    size = repository.configure(key, day.isoformat(), estimate, "Wilder ATR(14), 5m")
    deadline = time.monotonic() + (8 if request.args.get("wait") == "1" and size else 0)
    with changed:
        while True:
            events = repository.read(key, after, visible_only=True)
            remaining = deadline - time.monotonic()
            if events or remaining <= 0:
                break
            changed.wait(min(remaining, 0.5))
    response = jsonify(status="ready" if size else "sizing_unavailable", size=size, events=events)
    response.headers["Cache-Control"] = "no-store"
    return response
