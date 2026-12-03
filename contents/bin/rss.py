# SPDX-FileCopyrightText: 2026 nagata1634
# SPDX-License-Identifier: MIT
# koma-rss の contents/bin/rss.py の写し（./build.sh が写す。直すのは koma-rss 側）
"""RSS 2.0・RSS 1.0・Atom の見出しを読む。本文は読み捨てる。
  rss.py '<encodeURIComponent した [{"name","url"}] の JSON>'   答えは JSON 1 行
30 分は控え（見出し・リンク・時刻だけ）を使う。取れなければ 1 日までは古い控えを出す。"""
import hashlib
import html
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime

FRESH, KEEP, MAX_BYTES, MAX_ITEMS, MAX_FEEDS = 30 * 60, 24 * 3600, 3_000_000, 100, 12  # 1 日分をスクロールで見られるよう 100 件
AGENT = "koma-rss (desktop feed reader)"


def local(tag):
    return tag.rsplit("}", 1)[-1].lower()


def child(node, *names):
    for n in names:
        for c in node:
            if local(c.tag) == n:
                return c
    return None


def plain(text):
    text = html.unescape(re.sub(r"<[^>]*>", " ", html.unescape(text or "")))
    return re.sub(r"\s+", " ", "".join(c for c in text if c.isprintable() or c.isspace())).strip()[:300]


def when(text):
    text = (text or "").strip()
    if not text:
        return None
    try:
        d = parsedate_to_datetime(text)
    except (TypeError, ValueError, IndexError):
        try:
            d = datetime.fromisoformat(text.replace("Z", "+00:00"))
        except ValueError:
            return None
    if d.tzinfo is None:
        d = d.replace(tzinfo=timezone.utc)
    return d.astimezone(timezone.utc).isoformat()


def web(url):
    return url if re.match(r"https?://[^\s\"'<>]+$", url or "") else None


def parse(data):
    """見出しの並び [{title, link, at, source}]。定義（DOCTYPE・ENTITY）の入った XML は読まない"""
    if re.search(rb"<!\s*(DOCTYPE|ENTITY)", data[:200_000], re.I):
        raise ValueError("doctype")
    root = ET.fromstring(data)
    out = []
    for node in root.iter():
        if local(node.tag) not in ("item", "entry"):
            continue
        title = child(node, "title")
        link = None
        for c in node:
            if local(c.tag) == "link" and c.get("rel", "alternate") == "alternate":
                link = web((c.get("href") or c.text or "").strip())
                if link:
                    break
        if title is None or not link:
            continue
        date = child(node, "pubdate", "date", "published", "updated")
        src = child(node, "source")
        source = plain(src.text if src is not None else "")
        text = plain("".join(title.itertext()))
        if source and text.endswith(" - " + source):  # Google ニュースは見出しの後ろに配布元が付く
            text = text[: -len(source) - 3]
        if text:
            out.append({"title": text, "link": link, "at": when(date.text if date is not None else ""), "source": source})
        if len(out) >= 200:
            break
    return out


def fetch(url):
    if urllib.parse.urlparse(url).scheme != "https":
        raise ValueError("https")
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": AGENT, "Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml"}), timeout=15) as r:
        if urllib.parse.urlparse(r.url).scheme != "https":
            raise ValueError("https")
        data = r.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES:
        raise ValueError("too large")
    return data


def cache_path(url):
    base = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "koma")
    os.makedirs(base, mode=0o700, exist_ok=True)
    return os.path.join(base, f"rss-{hashlib.sha256(url.encode()).hexdigest()[:16]}.json")


def one(feed):
    path, old, age = cache_path(feed["url"]), None, 0.0
    try:
        with open(path) as f:
            old = json.load(f)
        age = time.time() - os.path.getmtime(path)
    except (OSError, ValueError):
        old = None
    if old is not None and 0 <= age < FRESH:
        return {"items": old}
    try:
        items = parse(fetch(feed["url"]))
        items.sort(key=lambda i: i["at"] or "", reverse=True)
        items = items[:MAX_ITEMS]
    except Exception as e:
        if old is not None and 0 <= age < KEEP:
            return {"items": old, "stale": int(age // 60)}
        return {"items": [], "error": type(e).__name__}
    with open(path + ".tmp", "w") as f:
        json.dump(items, f, ensure_ascii=False)
    os.replace(path + ".tmp", path)
    return {"items": items}


def main():
    feeds = [f for f in json.loads(urllib.parse.unquote(sys.argv[1])) if isinstance(f, dict) and web(f.get("url"))][:MAX_FEEDS]
    with ThreadPoolExecutor(4) as pool:
        got = list(pool.map(one, feeds))
    print(json.dumps([{"name": str(f.get("name", ""))[:40], **g} for f, g in zip(feeds, got)], ensure_ascii=False))


if __name__ == "__main__":
    main()
