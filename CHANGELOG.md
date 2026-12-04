# Changelog / 変更履歴

Newest first. A release is made from the section of its version (`## 1.2`) — see [releasing](https://github.com/nagata1634/koma/blob/main/docs/RELEASING.md).
新しい順。リリースは、その版の見出し（`## 1.2`）の下から作られます。

## 1.2

- Scroll: when there are more rows than fit (up to 6 rates + 9 indices), the list and the row of names move with the mouse wheel.
- Colours of the change: Japanese style by default (up red, down blue), western style (up green, down red) or none in the settings. The + / − sign always stays. Lines are grey so colour only means up/down.
- Right after login the wallet may still be closed: the wallet is asked only when an index has to be fetched, the last values stay on screen and the piece retries every minute.
- 入りきらないとき（為替 6・指数 9 まで）、一覧と名前の並びをホイールで動かせるようにしました。
- 上がった・下がったの色: はじめは日本式（上昇は赤・下落は青）。設定で欧米式・色なしも選べます。+ / − は必ず付けます。線は灰色にしました。
- ログイン直後でウォレットがまだ開いていなくても、前の値を出したまま 1 分ごとに読み直します（ウォレットは取りに行くときだけ聞きます）。

## 1.1

- Large sizes (4×4, 6×4): a big chart of the item you pick, with news from feeds you choose (official feeds of the Bank of Japan, FSA, Ministry of Finance, Federal Reserve and ECB in the list, or any RSS/Atom address). Off until you choose
- Four exchange rates by default (USD, EUR, GBP, AUD against JPY)
- 大・最大: 選んだ 1 つの大きな折れ線と、選んだ配信のニュース（はじめは出さない）。為替は 4 つに

## 1.0

- First release. Made for koma, also works on its own.
- 最初の公開版。koma のための駒で、単体でも動きます。
