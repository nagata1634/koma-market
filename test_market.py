import json, os, sys, tempfile, time
os.environ["XDG_CACHE_HOME"] = tempfile.mkdtemp(); sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "contents/bin")); import market as m
urls, argv, key, reply, dialog = [], [], [None], {}, ["KEY12345678"]
def get(u):
    urls.append(u)
    if "frankfurter" in u: return {"rates": {"2026-11-27": {"JPY": 150.0}, "2026-11-30": {"JPY": 151.5}}}
    r = reply.get("index")
    if isinstance(r, Exception): raise r
    return r
calls = [0]
def load_key():
    calls[0] += 1
    if isinstance(key[0], Exception): raise key[0]
    return key[0]
m.get = get; m.load_key = load_key
class R:
    def __init__(s, c, o): s.returncode, s.stdout = c, o
def run(cmd, **k):
    argv.append((cmd, k.get("input"))); return R(0 if dialog[0] else 1, (dialog[0] or "") + "\n")
m.subprocess.run = run
Q = [{"date": "2026-11-27", "close": 402.0}, {"date": "2026-11-30", "close": 400.5}]
import urllib.error
H = lambda c: urllib.error.HTTPError("https://eodhd.com/?api_token=SECRETKEY1", c, "SECRETKEY1", None, None)
d = m.collect("usd/jpy,EUR/JPY,x;rm,A/B", "DJI,$(x)"); assert [x["name"] for x in d["fx"]] == ["USD/JPY", "EUR/JPY"] and d["fx"][0]["value"] == 151.5 and d["fx"][0]["before"] == 150.0 and d["index"] == [] and not d["key"]
n = len(urls); m.collect("USD/JPY,EUR/JPY", ""); assert len(urls) == n                          # 控え
key[0] = "SECRETKEY1"; reply["index"] = Q; d = m.collect("", "DJI,GSPC"); assert d["key"] and d["index"][0]["value"] == 400.5 and "SECRETKEY1" not in json.dumps(d)
reply["index"] = H(402); d = m.collect("", "DJI,N225"); assert d["index"][0]["value"] == 400.5 and d["index"][0]["name"] == "DJI.INDX" and d["index"][1] == {"name": "N225.INDX", "error": "refused"} and "SECRETKEY1" not in json.dumps(d)
n = len(urls); m.collect("", "N225"); assert len(urls) == n and m.collect("", "N225")["index"][0]["error"] == "resting"   # 失敗も、しばらく取り直さない（回数を守る）
assert len(m.collect("", ",".join("A%d" % i for i in range(20)))["index"]) == 9
for f in os.listdir(os.environ["XDG_CACHE_HOME"] + "/koma"):
    p = os.environ["XDG_CACHE_HOME"] + "/koma/" + f
    if f.endswith(".fail"): continue
    assert "SECRETKEY1" not in open(p).read(); os.utime(p, (time.time() - 90000,) * 2)
reply["index"] = OSError("x"); assert m.collect("", "DJI")["index"][0].get("stale")                   # 取れなければ古い値に印
for dia, rep, want in ((None, Q, "cancelled"), ("短い", Q, "bad"), ("KEY12345678", H(401), "bad"), ("KEY12345678", OSError(), "network"), ("KEY12345678", Q, "ok")):
    argv.clear(); dialog[0], reply["index"] = dia, rep; assert m.setkey() == {"result": want}, want
    assert (len(argv) == 2) == (want == "ok")                                                      # 使えると確かめた時だけ保存
assert argv[1][1] == "KEY12345678" and "KEY12345678" not in " ".join(argv[1][0])                   # 鍵は命令行に出さない
# ウォレットがまだ開いていない（ログイン直後。2026-12-04）
C = os.environ["XDG_CACHE_HOME"] + "/koma"
os.environ["XDG_CACHE_HOME"] = tempfile.mkdtemp(); C = os.environ["XDG_CACHE_HOME"] + "/koma"
key[0] = m.WalletWait(); d = m.collect("", "DJI"); assert "wallet" not in d and not d["key"] and d["index"] == []   # 印も無い: 待たずに鍵の案内（ウォレットの無い PC）
key[0] = "SECRETKEY1"; reply["index"] = Q; d = m.collect("", "DJI"); assert d["key"] and d["index"][0]["value"] == 400.5 and os.path.exists(C + "/market-has-key")
key[0] = m.WalletWait(); calls[0] = 0; d = m.collect("", "DJI"); assert d["key"] and d["index"][0]["value"] == 400.5 and calls[0] == 0 and "wallet" not in d   # 控えが新しければウォレットに聞かない
for f in os.listdir(C): os.utime(C + "/" + f, (time.time() - 90000,) * 2)
d = m.collect("", "DJI"); assert d["key"] and d["index"][0].get("stale") and d["wallet"] == "wait"                         # 古い値を出して待つ
assert not [f for f in os.listdir(C) if f.endswith(".fail")]                                                              # 回数を使っていないので休ませない
key[0] = None; d = m.collect("", "DJI"); assert not d["key"] and d["index"] == [] and not os.path.exists(C + "/market-has-key")  # 鍵が消されていた
key[0] = m.WalletWait(); assert "wallet" not in m.collect("", "DJI")                                                      # 鍵を消した後は印が無いので待たない
key[0] = "SECRETKEY1"; d = m.collect("", "DJI"); assert d["key"] and not d["index"][0].get("stale")                         # 開いたら取り直す（休みに入っていない）
print("市況の試験 合格")
