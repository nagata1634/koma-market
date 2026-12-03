#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# 写しを作る（--check は古くないか見るだけ）。koma の core/grid.js を contents/ui/code/core.js へ
# koma の場所は KOMA=…（はじめは隣の ../koma。無ければ git clone https://github.com/nagata1634/koma ../koma）
set -euo pipefail
cd "$(dirname "$0")"
KOMA="${KOMA:-../koma}"
[ -x "$KOMA/koma" ] || { echo "koma が見つかりません: git clone https://github.com/nagata1634/koma ../koma（または KOMA=場所）" >&2; exit 1; }
"$KOMA/koma" core . ${1:-}
# 見出しの読み取りは koma-rss の rss.py の写し（RSS=…、はじめは隣の ../koma-rss。無ければ写さず今の写しを使う）
RSS="${RSS:-../koma-rss}"
if [ -f "$RSS/contents/bin/rss.py" ]; then
  new="$(sed -n 1,2p "$RSS/contents/bin/rss.py"; echo "# koma-rss の contents/bin/rss.py の写し（./build.sh が写す。直すのは koma-rss 側）"; sed -n '3,$p' "$RSS/contents/bin/rss.py")"
  if [ "${1:-}" = --check ]; then [ "$new" = "$(cat contents/bin/rss.py)" ] || { echo "contents/bin/rss.py が koma-rss と違います: ./build.sh で写し直してください" >&2; exit 1; }
  else printf '%s\n' "$new" > contents/bin/rss.py; fi
fi
