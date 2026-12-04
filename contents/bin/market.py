# SPDX-FileCopyrightText: 2026 nagata1634
# SPDX-License-Identifier: MIT
"""為替（Frankfurter・鍵なし・1 日単位）と、世界の指数の終値（EODHD・自分の鍵・個人で見る用）。値だけ。
  market.py get 'USD/JPY,EUR/JPY' 'DJI,N225'   答えは JSON 1 行
  market.py setkey                             パスワード欄で鍵を受け取り、使えることを確かめてから Secret Service へ
  market.py clearkey
鍵は命令行・記録・控えに出さない。無料枠は 1 日 20 回なので、指数は 1 つにつき 12 時間に 1 回、合わせて 9 つまで（失敗も 3 時間は取り直さない）。"""
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import date, timedelta

AGENT = "koma-market (desktop widget)"
ATTRS = ["app", "koma", "service", "eodhd", "kind", "key"]
FX_FRESH, INDEX_FRESH, KEEP = 3 * 3600, 12 * 3600, 7 * 24 * 3600
MAX_FX, MAX_INDEX, FAIL_REST = 6, 9, 3 * 3600


class WalletWait(Exception):
    """ウォレットがまだ開いていない・答えない（ログイン直後など。2026-12-04 本人）。鍵が無いのとは別に扱う"""


class Refused(Exception):
    """回数の上限・鍵の誤り。文は固定（鍵を含む応答をそのまま出さない）"""


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": AGENT}), timeout=15) as r:
        return json.loads(r.read(1_000_000))


def load_key():
    """鍵か None（入れていない）。ウォレットが答えなければ WalletWait"""
    try:
        r = subprocess.run(["secret-tool", "lookup", *ATTRS], capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.TimeoutExpired):
        raise WalletWait() from None
    if r.returncode == 0 and r.stdout.strip():
        return r.stdout.strip()
    if (r.stderr or "").strip():  # 見つからないだけなら何も言わない。言うのはウォレットの不調
        raise WalletWait()
    return None


def cache_dir():
    base = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "koma")
    os.makedirs(base, mode=0o700, exist_ok=True)
    return base


def has_key_mark():
    """鍵を入れてあるという印（鍵そのものではない）。ウォレットが開く前でも「鍵を入れて」と言わないため"""
    return os.path.join(cache_dir(), "market-has-key")


def mark_key(present):
    p = has_key_mark()
    if present:
        open(p, "w").close()
    elif os.path.exists(p):
        os.unlink(p)


def fx(pair):
    base, quote = pair.split("/")
    d = get("https://api.frankfurter.dev/v1/%s..?%s" % (date.today() - timedelta(days=35), urllib.parse.urlencode({"base": base, "symbols": quote})))
    days = sorted(d["rates"].items())
    line = [v[quote] for _, v in days]
    return {"name": pair, "value": line[-1], "before": line[-2] if len(line) > 1 else None, "date": days[-1][0], "from": days[0][0], "line": line}


def index(symbol, key):
    try:
        rows = get("https://eodhd.com/api/eod/%s?%s" % (urllib.parse.quote(symbol, safe="."), urllib.parse.urlencode({"api_token": key, "fmt": "json", "from": str(date.today() - timedelta(days=45))})))
    except urllib.error.HTTPError as e:
        raise Refused(str(e.code)) from None  # 元の例外には鍵の入った URL が付くので捨てる
    line = [float(r["close"]) for r in rows if r.get("close")]
    return {"name": symbol, "value": line[-1], "before": line[-2] if len(line) > 1 else None, "date": rows[-1]["date"], "from": rows[0]["date"], "line": line}


def cached(kind, name, fresh, make):
    path = os.path.join(cache_dir(), f"market-{hashlib.sha256((kind + name).encode()).hexdigest()[:16]}.json")
    old, age = None, 0.0
    try:
        with open(path) as f:
            old = json.load(f)
        age = time.time() - os.path.getmtime(path)
    except (OSError, ValueError):
        old = None
    if old is not None and "value" in old and 0 <= age < fresh:
        return old
    rest = path + ".fail"
    try:
        if kind == "index" and 0 <= time.time() - os.path.getmtime(rest) < FAIL_REST:
            return {**old, "stale": True} if old else {"name": name, "error": "resting"}
    except OSError:
        pass
    try:
        new = make()
    except (WalletWait, LookupError):  # 回数は使っていないので休ませない（ウォレット待ち・鍵が消えた）。古い値があれば出す
        if old is not None and 0 <= age < KEEP:
            return {**old, "stale": True}
        return {"name": name, "error": "wallet"}
    except Exception as e:
        if kind == "index":
            open(rest, "w").close()
        if old is not None and 0 <= age < KEEP:
            return {**old, "stale": True}
        return {"name": name, "error": "refused" if isinstance(e, Refused) else "failed"}
    with open(path + ".tmp", "w") as f:
        json.dump(new, f)
    os.replace(path + ".tmp", path)
    if os.path.exists(rest):
        os.unlink(rest)
    return new


def collect(pairs, symbols):
    pairs = [p for p in pairs.upper().split(",") if re.fullmatch(r"[A-Z]{3}/[A-Z]{3}", p)][:MAX_FX]
    symbols = [s for s in symbols.upper().split(",") if re.fullmatch(r"[A-Z0-9]{1,12}(\.[A-Z]{1,6})?", s)][:MAX_INDEX]
    symbols = [s if "." in s else s + ".INDX" for s in symbols]
    out = {"fx": [cached("fx", p, FX_FRESH, lambda p=p: fx(p)) for p in pairs], "index": [], "key": False}
    if not symbols:
        return out
    # ウォレットは取りに行くときだけ聞く（指数は 12 時間の控えがあるので、ログイン直後はたいてい聞かずに済む）
    got, waited = [], []
    def need_key():
        if not got:
            try:
                got.append(load_key())
            except WalletWait:
                waited.append(True)
                raise
            mark_key(bool(got[0]))
        if not got[0]:
            raise LookupError("no key")
        return got[0]
    if not os.path.exists(has_key_mark()):
        try:
            need_key()  # 印が無い: 鍵を入れてあるかをまず確かめる
        except (WalletWait, LookupError):
            pass
        if not (got and got[0]):
            out["wallet"] = "wait" if waited else ""
            return out
    out["key"] = True
    out["index"] = [cached("index", s, INDEX_FRESH, lambda s=s: index(s, need_key())) for s in symbols]
    if got and not got[0]:  # 鍵が消されていた
        out["key"], out["index"] = False, []
    if waited:
        out["wallet"] = "wait"
    return out


def setkey():
    r = subprocess.run(["kdialog", "--title", "コマの市況", "--password", "EODHD の鍵（無料で作れます）\n確かめてから、ウォレットにだけ保存します"], capture_output=True, text=True)
    key = r.stdout.strip()
    if r.returncode or not key:
        return {"result": "cancelled"}
    if not re.fullmatch(r"[A-Za-z0-9.]{8,60}", key):
        return {"result": "bad"}
    try:
        index("GSPC.INDX", key)
    except Refused:
        return {"result": "bad"}
    except Exception:
        return {"result": "network"}
    try:
        subprocess.run(["secret-tool", "store", "--label=Koma: EODHD key", *ATTRS], input=key, text=True, check=True, timeout=60)
    except (OSError, subprocess.SubprocessError):
        return {"result": "store"}
    mark_key(True)
    return {"result": "ok"}


def main():
    what = sys.argv[1]
    try:
        if what == "setkey":
            out = setkey()
        elif what == "clearkey":
            subprocess.run(["secret-tool", "clear", *ATTRS], timeout=60)
            mark_key(False)
            out = {"result": "ok"}
        else:
            out = collect(urllib.parse.unquote(sys.argv[2]), urllib.parse.unquote(sys.argv[3]))
    except Exception as e:
        out = {"error": type(e).__name__}
    print(json.dumps(out, ensure_ascii=False))


if __name__ == "__main__":
    main()
