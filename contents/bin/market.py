# SPDX-FileCopyrightText: 2026 nagata1634
# SPDX-License-Identifier: MIT
"""為替（Frankfurter・鍵なし・1 日単位）と、指数に連動する ETF（Alpha Vantage・自分の鍵）。値だけ。
  market.py get 'USD/JPY,EUR/JPY' 'DIA,SPY'   答えは JSON 1 行
  market.py setkey                             パスワード欄で鍵を受け取り、使えることを確かめてから Secret Service へ
  market.py clearkey
鍵は命令行・記録・控えに出さない。無料枠は 1 日 25 回なので、ETF は 6 時間に 1 回だけ取る。"""
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.parse
import urllib.request
from datetime import date, timedelta

AGENT = "koma-market (desktop widget)"
ATTRS = ["app", "koma", "service", "alphavantage", "kind", "key"]
FX_FRESH, ETF_FRESH, KEEP = 3 * 3600, 6 * 3600, 7 * 24 * 3600
MAX = 6


class Refused(Exception):
    """回数の上限・鍵の誤り。文は固定（鍵を含む応答をそのまま出さない）"""


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": AGENT}), timeout=15) as r:
        return json.loads(r.read(1_000_000))


def load_key():
    try:
        r = subprocess.run(["secret-tool", "lookup", *ATTRS], capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return r.stdout.strip() if r.returncode == 0 and r.stdout.strip() else None


def fx(pair):
    base, quote = pair.split("/")
    d = get("https://api.frankfurter.dev/v1/%s..?%s" % (date.today() - timedelta(days=35), urllib.parse.urlencode({"base": base, "symbols": quote})))
    days = sorted(d["rates"].items())
    line = [v[quote] for _, v in days]
    return {"name": pair, "value": line[-1], "before": line[-2] if len(line) > 1 else None, "date": days[-1][0], "line": line}


def etf(symbol, key):
    d = get("https://www.alphavantage.co/query?" + urllib.parse.urlencode({"function": "GLOBAL_QUOTE", "symbol": symbol, "apikey": key}))
    if any(k in d for k in ("Note", "Information", "Error Message")):
        raise Refused("limit or key")
    q = d["Global Quote"]
    return {"name": symbol, "value": float(q["05. price"]), "before": float(q["08. previous close"]), "date": q["07. latest trading day"], "line": []}


def cached(kind, name, fresh, make):
    base = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "koma")
    os.makedirs(base, mode=0o700, exist_ok=True)
    path = os.path.join(base, f"market-{hashlib.sha256((kind + name).encode()).hexdigest()[:16]}.json")
    old, age = None, 0.0
    try:
        with open(path) as f:
            old = json.load(f)
        age = time.time() - os.path.getmtime(path)
    except (OSError, ValueError):
        old = None
    if old is not None and 0 <= age < fresh:
        return old
    try:
        new = make()
    except Exception as e:
        if old is not None and 0 <= age < KEEP:
            return {**old, "stale": True}
        return {"name": name, "error": "refused" if isinstance(e, Refused) else "failed"}
    with open(path + ".tmp", "w") as f:
        json.dump(new, f)
    os.replace(path + ".tmp", path)
    return new


def collect(pairs, symbols):
    pairs = [p for p in pairs.upper().split(",") if re.fullmatch(r"[A-Z]{3}/[A-Z]{3}", p)][:MAX]
    symbols = [s for s in symbols.upper().split(",") if re.fullmatch(r"[A-Z0-9.]{1,12}", s)][:MAX]
    out = {"fx": [cached("fx", p, FX_FRESH, lambda p=p: fx(p)) for p in pairs], "etf": [], "key": False}
    key = load_key() if symbols else None
    if key:
        out["key"] = True
        out["etf"] = [cached("etf", s, ETF_FRESH, lambda s=s: etf(s, key)) for s in symbols]
    return out


def setkey():
    r = subprocess.run(["kdialog", "--title", "コマの市況", "--password", "Alpha Vantage の鍵（無料で作れます）\n確かめてから、ウォレットにだけ保存します"], capture_output=True, text=True)
    key = r.stdout.strip()
    if r.returncode or not key:
        return {"result": "cancelled"}
    if not re.fullmatch(r"[A-Za-z0-9]{8,40}", key):
        return {"result": "bad"}
    try:
        etf("DIA", key)
    except Refused:
        return {"result": "bad"}
    except Exception:
        return {"result": "network"}
    try:
        subprocess.run(["secret-tool", "store", "--label=Koma: Alpha Vantage key", *ATTRS], input=key, text=True, check=True, timeout=60)
    except (OSError, subprocess.SubprocessError):
        return {"result": "store"}
    return {"result": "ok"}


def main():
    what = sys.argv[1]
    try:
        if what == "setkey":
            out = setkey()
        elif what == "clearkey":
            subprocess.run(["secret-tool", "clear", *ATTRS], timeout=60)
            out = {"result": "ok"}
        else:
            out = collect(urllib.parse.unquote(sys.argv[2]), urllib.parse.unquote(sys.argv[3]))
    except Exception as e:
        out = {"error": type(e).__name__}
    print(json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
