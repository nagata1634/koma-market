import json, os, sys, tempfile, time
os.environ["XDG_CACHE_HOME"] = tempfile.mkdtemp(); sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "contents/bin")); import market as m
urls, argv, key, reply, dialog = [], [], [None], {}, ["KEY12345678"]
def get(u):
    urls.append(u)
    if "frankfurter" in u: return {"rates": {"2026-11-27": {"JPY": 150.0}, "2026-11-30": {"JPY": 151.5}}}
    r = reply.get("etf"); 
    if isinstance(r, Exception): raise r
    return r
m.get = get; m.load_key = lambda: key[0]
class R:
    def __init__(s, c, o): s.returncode, s.stdout = c, o
def run(cmd, **k):
    argv.append((cmd, k.get("input"))); return R(0 if dialog[0] else 1, (dialog[0] or "") + "\n")
m.subprocess.run = run
Q = {"Global Quote": {"05. price": "400.5", "08. previous close": "402.0", "07. latest trading day": "2026-11-30"}}
d = m.collect("usd/jpy,EUR/JPY,x;rm,A/B", "DIA,$(x)"); assert [x["name"] for x in d["fx"]] == ["USD/JPY", "EUR/JPY"] and d["fx"][0]["value"] == 151.5 and d["fx"][0]["before"] == 150.0 and d["etf"] == [] and not d["key"]
n = len(urls); m.collect("USD/JPY,EUR/JPY", ""); assert len(urls) == n                          # 控え
key[0] = "SECRETKEY1"; reply["etf"] = Q; d = m.collect("", "DIA,SPY"); assert d["key"] and d["etf"][0]["value"] == 400.5 and "SECRETKEY1" not in json.dumps(d)
reply["etf"] = {"Note": "limit SECRETKEY1"}; d = m.collect("", "DIA,QQQ"); assert d["etf"][0]["value"] == 400.5 and d["etf"][1] == {"name": "QQQ", "error": "refused"} and "SECRETKEY1" not in json.dumps(d)
for f in os.listdir(os.environ["XDG_CACHE_HOME"] + "/koma"):
    p = os.environ["XDG_CACHE_HOME"] + "/koma/" + f; assert "SECRETKEY1" not in open(p).read(); os.utime(p, (time.time() - 90000,) * 2)
reply["etf"] = OSError("x"); assert m.collect("", "DIA")["etf"][0].get("stale")                   # 取れなければ古い値に印
for dia, rep, want in ((None, Q, "cancelled"), ("短い", Q, "bad"), ("KEY12345678", {"Information": "bad"}, "bad"), ("KEY12345678", OSError(), "network"), ("KEY12345678", Q, "ok")):
    argv.clear(); dialog[0], reply["etf"] = dia, rep; assert m.setkey() == {"result": want}, want
    assert (len(argv) == 2) == (want == "ok")                                                      # 使えると確かめた時だけ保存
assert argv[1][1] == "KEY12345678" and "KEY12345678" not in " ".join(argv[1][0])                   # 鍵は命令行に出さない
print("市況の試験 合格")
