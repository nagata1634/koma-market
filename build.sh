#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# 写しを作る（--check は古くないか見るだけ）。koma の core/grid.js を contents/ui/code/core.js へ
# koma の場所は KOMA=…（はじめは隣の ../koma。無ければ git clone https://github.com/nagata1634/koma ../koma）
set -euo pipefail
cd "$(dirname "$0")"
KOMA="${KOMA:-../koma}"
[ -x "$KOMA/koma" ] || { echo "koma が見つかりません: git clone https://github.com/nagata1634/koma ../koma（または KOMA=場所）" >&2; exit 1; }
"$KOMA/koma" core . ${1:-}
