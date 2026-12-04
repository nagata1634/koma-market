# Koma Market

**Made for [koma](https://github.com/nagata1634/koma)** — a grid desktop for KDE Plasma 6 — and also works on its own
as an ordinary Plasma widget.

Exchange rates (no key), closing values of world indices with your own key, and news from feeds you choose. Values only — no advice.

![Koma Market](store/gallery.png)

Every size (columns × rows on the koma grid):

![Every size](store/sizes/sizes.png)

Sizes on the koma grid: 1×1, 2×2, 4×2, 4×4, 6×2, 2×4, 6×4 (columns × rows). On a normal desktop, resize it freely.

- Exchange rates: [Frankfurter](https://frankfurter.dev/) (ECB reference rates, no key). Default USD/JPY, EUR/JPY, GBP/JPY, AUD/JPY.
- Indices: [EODHD](https://eodhd.com/) with your own free key (the key stays on your PC). Default Dow, S&P 500, Nasdaq, Nikkei 225, DAX, CAC 40, Hang Seng, Shanghai, KOSPI.
- Large sizes (4×4, 6×4): a big chart of the item you pick, with news below. News is off until you choose feeds in the
  settings: official feeds of the Bank of Japan, the FSA, Japan's Ministry of Finance, the Federal Reserve and the ECB
  are in the list, or add any RSS/Atom address (a web-search button helps to find one). Check each source's terms yourself.
- More rows than fit (up to 6 rates + 9 indices): scroll the list and the row of names with the mouse wheel.
- Colours of the change: Japanese style by default (up red, down blue — also easy to tell apart with red-green colour
  blindness), western style (up green, down red) or none in the settings. The + / − sign always stays.
- Right after login the wallet may still be closed: the last values stay on screen and the piece retries every minute.

日本語は下にあります（[日本語](#日本語)）

## Install

KDE Store: right-click the desktop → Add or Manage Widgets… → Get New Widgets… → search “Koma Market”.
Or download the `.plasmoid` from [Releases](../../releases): `kpackagetool6 -t Plasma/Applet -i koma-market-1.2.plasmoid`.

## Develop

```sh
git clone https://github.com/nagata1634/koma ../koma   # once: koma's tools and grid math
./build.sh                      # refresh the copies (core.js)
../koma/koma try .              # try it in a window
# the news reader contents/bin/rss.py is a copy of koma-rss's; ./build.sh refreshes it from ../koma-rss when present
../koma/koma check .            # lint
../koma/koma pack . dist        # make the .plasmoid
```
Tests: `python3 -B test_market.py`. The rules every piece follows: [PIECES.md](https://github.com/nagata1634/koma/blob/main/PIECES.md).

License: MIT. A hobby project; replies may be slow.

---

## 日本語

# コマの市況

**[koma](https://github.com/nagata1634/koma)（KDE Plasma 6 のマス目のデスクトップ）のための駒**です。koma が無くても、普通の Plasma のウィジェットとして動きます。

為替（鍵なし）・自分の鍵を入れた人だけ世界の指数の終値・選んだ配信のニュース。値だけで、助言はしません。

koma のマス目での大きさ: 1×1, 2×2, 4×2, 4×4, 6×2, 2×4, 6×4（列×行）。普通のデスクトップでは自由な大きさで使えます。

![大きさごとの見え方](store/sizes/sizes.png)

- 為替: [Frankfurter](https://frankfurter.dev/)（欧州中央銀行の参考値、鍵なし）。はじめは ドル円・ユーロ円・ポンド円・豪ドル円
- 指数: [EODHD](https://eodhd.com/) の自分の無料の鍵で（鍵は PC の中だけ）。はじめはダウ・S&P 500・ナスダック・日経平均・DAX・CAC 40・ハンセン・上海・KOSPI
- 大・最大（4×4・6×4）: 選んだ 1 つの大きな折れ線と、下にニュース。ニュースは設定で配信を選ぶまで出しません。日本銀行・金融庁・財務省・米連邦準備制度・欧州中央銀行の公式の配信から選べるほか、好きな RSS・Atom のアドレスも足せます（探すためのウェブ検索のボタンあり）。配信元の利用条件は自分で確かめてください
- 入りきらないとき（為替 6・指数 9 まで）: 一覧と名前の並びをマウスのホイールで動かせます
- 上がった・下がったの色: はじめは日本式（上昇は赤・下落は青。赤と緑の見分けにくい人にも区別しやすい）。設定で欧米式（上昇は緑・下落は赤）か色なしにできます。+ / − の符号は必ず付けます
- ログイン直後でウォレットがまだ開いていないときは、前の値を出したまま 1 分ごとに読み直します

入れ方: デスクトップを右クリック →「ウィジェットを追加・管理」→「新しいウィジェットを入手」で「Koma Market」を探す。
[リリース](../../releases)の `.plasmoid` を `kpackagetool6 -t Plasma/Applet -i` で入れても同じです。

作る・試す: 隣に koma を置き（`git clone https://github.com/nagata1634/koma ../koma`）、`./build.sh` → `../koma/koma try .`。試験は `python3 -B test_market.py`。

許諾: MIT。個人の趣味なので、返事は遅いことがあります。
