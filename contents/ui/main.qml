// SPDX-FileCopyrightText: 2026 nagata1634
// SPDX-License-Identifier: MIT
// 市況の駒。値だけ（助言・予測は出さない）。為替は 1 日単位の公表値、指数は終値
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import "code/core.js" as Core

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    property var data_: null
    property string note: ""
    property var news: []      // ニュース（配信をまとめて新しい順）[{title, link, at, feed}]
    property int pick: 0       // 大きな折れ線に出す行
    readonly property var feeds: { try { return JSON.parse(Plasmoid.configuration.feeds).filter(f => /^https:\/\//.test(f.url)) } catch (e) { return [] } }
    readonly property var labels: ({ "DJI.INDX": i18n("NYダウ"), "GSPC.INDX": "S&P500", "IXIC.INDX": i18n("ナスダック総合"), "N225.INDX": i18n("日経平均"), "GDAXI.INDX": i18n("ドイツ DAX"), "HSI.INDX": i18n("香港ハンセン"), "SSEC.INDX": i18n("上海総合"), "KS11.INDX": i18n("韓国 KOSPI"), "FCHI.INDX": i18n("フランス CAC40"), "STOXX50E.INDX": i18n("ユーロ STOXX50"), "AXJO.INDX": i18n("豪州 ASX200"), "NSEI.INDX": i18n("インド NIFTY50"), "TWII.INDX": i18n("台湾加権"), "USD/JPY": i18n("ドル円"), "EUR/JPY": i18n("ユーロ円"), "GBP/JPY": i18n("ポンド円"), "AUD/JPY": i18n("豪ドル円"), "CNY/JPY": i18n("人民元円") })
    readonly property var rows: data_ ? data_.fx.concat(data_.index).filter(r => r.value !== undefined) : []
    readonly property bool wantsKey: !!data_ && !data_.key && !data_.wallet && Plasmoid.configuration.symbols.trim() !== ""
    readonly property bool walletWait: !!data_ && data_.wallet === "wait"
    readonly property string problem: data_ && data_.fx.concat(data_.index).some(r => r.error) ? i18n("一部を取れませんでした") : ""
    function label(r) { return labels[r.name] ?? r.name }
    function number(v) { return v.toLocaleString(Qt.locale(), "f", 2) }
    function diff(r) { return r.before ? r.value - r.before : null }
    function diffText(r) { const d = diff(r); return d === null ? "" : (d >= 0 ? "+" : "−") + number(Math.abs(d)) + "（" + (d >= 0 ? "+" : "−") + Math.abs(d / r.before * 100).toFixed(2) + "%）" }
    // 上がった・下がったの色（設定 colors）。符号（+ / −）は色が無くても読めるよう必ず残す
    readonly property color upColor: Plasmoid.configuration.colors === "west" ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.negativeTextColor
    readonly property color downColor: Plasmoid.configuration.colors === "west" ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.linkColor
    readonly property font smallBold: { const f = Kirigami.Theme.smallFont; f.weight = Font.DemiBold; return f } // 小さい字のまま太く
    function tone(r) {
        const d = r ? diff(r) : null
        return Plasmoid.configuration.colors === "none" || !d ? Kirigami.Theme.textColor : d > 0 ? upColor : downColor
    }
    function shortDate(d) { return d ? Number(d.slice(5, 7)) + "/" + Number(d.slice(8, 10)) : "" }
    function ago(at) {
        if (!at) return ""
        const min = Math.max(0, Math.round((Date.now() - new Date(at)) / 60000))
        return min < 60 ? i18n("%1 分前", min) : min < 1440 ? i18n("%1 時間前", Math.floor(min / 60)) : i18n("%1 日前", Math.floor(min / 1440))
    }

    function run(args) {
        const program = Qt.resolvedUrl("../bin/market.py").toString().replace("file://", "")
        runner.connectSource("python3 -B '" + program.replace(/'/g, "'\\''") + "' " + args)
    }
    function quoted(t) { return "'" + encodeURIComponent(t).replace(/'/g, "%27") + "'" }
    function refresh() { run("get " + quoted(Plasmoid.configuration.pairs) + " " + quoted(Plasmoid.configuration.symbols)) }
    function setKey() { note = ""; run("setkey") }
    function refreshNews() {
        if (!feeds.length) { news = []; return }
        const program = Qt.resolvedUrl("../bin/rss.py").toString().replace("file://", "")
        runner.connectSource("python3 -B '" + program.replace(/'/g, "'\\''") + "' " + quoted(JSON.stringify(feeds)))
    }
    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, result) => {
            disconnectSource(source)
            let d = null
            try { d = JSON.parse(result.stdout) } catch (e) { return }
            if (Array.isArray(d)) { // ニュース: 配信をまとめ、新しい順（時刻の無い記事は後ろ）
                root.news = [].concat(...d.map(f => (f.items || []).map(i => Object.assign({ feed: f.name }, i)))) // Qt の JS には flatMap が無い
                    .sort((x, y) => (y.at || "").localeCompare(x.at || "")).slice(0, 60)
            } else if (d.result) {
                root.note = ({ ok: "", cancelled: "", bad: i18n("その鍵は使えませんでした（誤りか、今日の回数の上限）"), network: i18n("つながりませんでした"), store: i18n("ウォレットに保存できませんでした") })[d.result] ?? ""
                if (d.result === "ok") root.refresh()
            } else if (d.fx) {
                root.data_ = d
                // ウォレットがまだ開いていない（ログイン直後）: 1 分ごとに 30 回まで読み直す（2026-12-04 本人）
                if (d.wallet === "wait" && walletRetry.left > 0) { walletRetry.left--; walletRetry.restart() }
                else if (d.wallet !== "wait") walletRetry.left = 30
            }
        }
    }
    Connections {
        target: Plasmoid.configuration
        function onPairsChanged() { root.refresh() }
        function onSymbolsChanged() { root.refresh() }
        function onFeedsChanged() { root.refreshNews() }
    }
    Timer { id: walletRetry; property int left: 30; interval: 60 * 1000; onTriggered: root.refresh() }
    Timer { interval: 30 * 60 * 1000; running: true; repeat: true; onTriggered: { root.refresh(); root.refreshNews() } }
    Component.onCompleted: { refresh(); refreshNews() }

    component Spark: Canvas {
        property var line: []
        // 色は「上がった・下がった」だけに使うので、線は落ち着いた文字色（色なしの設定では今までどおりの強調色）
        property color ink: Plasmoid.configuration.colors === "none" ? Kirigami.Theme.highlightColor
                          : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.55)
        onInkChanged: requestPaint()
        property bool fill: false // 大きな折れ線は下を薄く塗る
        onLineChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            if (line.length < 2) return
            const lo = Math.min(...line), hi = Math.max(...line), span = hi - lo || 1
            c.strokeStyle = ink; c.lineWidth = 2; c.lineJoin = "round"; c.beginPath()
            const at = i => [2 + (width - 4) * i / (line.length - 1), 3 + (height - 6) * (1 - (line[i] - lo) / span)]
            line.forEach((v, i) => { const [x, y] = at(i); i ? c.lineTo(x, y) : c.moveTo(x, y) })
            c.stroke()
            if (fill) { c.lineTo(width - 2, height); c.lineTo(2, height); c.closePath(); c.globalAlpha = 0.12; c.fillStyle = ink; c.fill() }
        }
    }

    // 大・最大: 選んだ 1 つの大きな折れ線。上の名前を押すと替わる
    component Chart: ColumnLayout {
        id: chart
        readonly property var row: root.rows[Math.min(root.pick, root.rows.length - 1)] ?? null
        spacing: Kirigami.Units.smallSpacing
        // 名前は 1 段に並べ、入りきらなければホイール（またはつまんで）横へ動かす。為替 6・指数 9 で 15 個になる（2026-12-04 本人）
        ListView {
            id: tabs
            Layout.fillWidth: true
            Layout.preferredHeight: currentItem ? currentItem.implicitHeight : Kirigami.Units.gridUnit * 1.5
            visible: root.rows.length > 1
            orientation: ListView.Horizontal
            spacing: Kirigami.Units.smallSpacing
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.rows
            currentIndex: Math.min(root.pick, root.rows.length - 1)
            highlightFollowsCurrentItem: false
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: PC.ToolButton {
                required property var modelData
                required property int index
                text: root.label(modelData)
                checkable: true
                checked: chart.row === modelData
                font: Kirigami.Theme.smallFont
                onClicked: root.pick = index
            }
            WheelHandler { // 縦のホイールで横へ
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: e => { tabs.contentX = Math.max(0, Math.min(tabs.contentWidth - tabs.width, tabs.contentX - (e.angleDelta.y || e.angleDelta.x))); e.accepted = true }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            PC.Label { text: chart.row ? root.number(chart.row.value) : ""; font.pixelSize: Kirigami.Units.gridUnit * 1.6; font.weight: Font.DemiBold }
            PC.Label { Layout.fillWidth: true; elide: Text.ElideRight; text: chart.row ? root.diffText(chart.row) : ""; color: root.tone(chart.row); font.weight: Font.DemiBold }
            PC.Label { text: chart.row ? root.shortDate(chart.row.date) + (chart.row.stale ? "（" + i18n("前の値") + "）" : "") : ""; font: Kirigami.Theme.smallFont; opacity: 0.65 }
        }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            readonly property var line: chart.row?.line ?? []
            Spark { id: big; anchors.fill: parent; anchors.bottomMargin: Kirigami.Units.gridUnit; line: parent.line; fill: true }
            PC.Label { anchors { right: parent.right; top: parent.top } visible: parent.line.length > 1; text: root.number(Math.max(...parent.line)); font: Kirigami.Theme.smallFont; opacity: 0.6 }
            PC.Label { anchors { right: parent.right; bottom: parent.bottom; bottomMargin: Kirigami.Units.gridUnit } visible: parent.line.length > 1; text: root.number(Math.min(...parent.line)); font: Kirigami.Theme.smallFont; opacity: 0.6 }
            PC.Label { anchors { left: parent.left; bottom: parent.bottom } text: chart.row?.from ? root.shortDate(chart.row.from) : ""; font: Kirigami.Theme.smallFont; opacity: 0.6 }
            PC.Label { anchors { right: parent.right; bottom: parent.bottom } text: chart.row ? root.shortDate(chart.row.date) : ""; font: Kirigami.Theme.smallFont; opacity: 0.6 }
        }
    }

    // 大・最大: 選んだ配信のニュース。押すとブラウザで開く
    component News: Item {
        id: newsBox
        clip: true
        readonly property real rowHeight: Kirigami.Units.gridUnit * 2.4
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width
            visible: !root.feeds.length
            PC.Label { Layout.fillWidth: true; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; opacity: 0.75; text: i18n("ここにニュースを出せます。日本銀行・金融庁などの配信から選べます") }
            PC.Button { Layout.alignment: Qt.AlignHCenter; icon.name: "configure"; text: i18n("配信を選ぶ"); onClicked: Plasmoid.internalAction("configure").trigger() }
        }
        PC.Label { anchors.centerIn: parent; visible: root.feeds.length > 0 && !root.news.length; text: i18n("ニュースを読んでいます"); opacity: 0.6 }
        Column {
            width: parent.width
            Repeater {
                model: root.news.slice(0, Math.max(1, Math.floor(newsBox.height / newsBox.rowHeight)))
                MouseArea {
                    required property var modelData
                    width: newsBox.width; height: newsBox.rowHeight
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (/^https?:\/\//.test(modelData.link)) Qt.openUrlExternally(modelData.link)
                    Rectangle { anchors.fill: parent; radius: 4; color: Kirigami.Theme.highlightColor; opacity: parent.containsMouse ? 0.15 : 0 }
                    ColumnLayout {
                        anchors { fill: parent; leftMargin: 4; rightMargin: 4 }
                        spacing: 0
                        PC.Label { Layout.fillWidth: true; text: modelData.title; textFormat: Text.PlainText; elide: Text.ElideRight }
                        PC.Label { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; font: Kirigami.Theme.smallFont; opacity: 0.65; text: [modelData.source || modelData.feed, root.ago(modelData.at)].filter(x => x).join("・") }
                    }
                }
            }
        }
    }

    // 鍵の案内と出どころ
    component Footer: ColumnLayout {
        spacing: 2
        RowLayout {
            visible: root.wantsKey
            Layout.fillWidth: true
            PC.Label { Layout.fillWidth: true; wrapMode: Text.Wrap; font: Kirigami.Theme.smallFont; textFormat: Text.StyledText; text: root.note || i18n("世界の指数も見るには、<a href=\"https://eodhd.com/register\">無料の鍵</a>を入れてください"); onLinkActivated: l => Qt.openUrlExternally(l) }
            PC.Button { text: i18n("鍵を入れる"); onClicked: root.setKey() }
        }
        PC.Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; font: Kirigami.Theme.smallFont; opacity: 0.6; text: root.walletWait ? i18n("ウォレットが開くのを待っています") : root.problem || "Frankfurter" + (root.data_?.index.length ? "・EODHD" : "") }
    }
    fullRepresentation: Item {
        id: full
        readonly property real gu: Kirigami.Units.gridUnit
        Layout.preferredWidth: gu * 24
        Layout.preferredHeight: gu * 12
        Layout.minimumWidth: gu * 6
        Layout.minimumHeight: gu * 3
        // 大きさは 7 種。最小=代表 1 つの数字 / 小=代表 1 つと折れ線 / 縦長=一覧（数字だけ） / 中・横長=一覧と折れ線
        // 大=選んだ 1 つの大きな折れ線と、下にニュース / 最大=大きな折れ線と一覧（数字だけ）、下にニュース
        readonly property string size: Core.sizeName(width, height)
        readonly property bool tiny: size === "small" || size === "tiny"
        readonly property bool big: size === "large" || size === "huge"
        readonly property bool wide: !tiny && size !== "tall" && size !== "huge"
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - 16
            visible: !root.rows.length
            PC.Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                text: root.data_ ? i18n("値を取れませんでした。ネットにつながっていないか、取得元が休んでいます。30分ごとに試し直します") : i18n("読んでいます")
            }
            PC.Button { Layout.alignment: Qt.AlignHCenter; visible: !!root.data_; icon.name: "view-refresh"; text: i18n("いま試す"); onClicked: root.refresh() }
        }
        // 最小・小: 先頭の 1 つ（小は下に折れ線）
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing * 2
            visible: full.tiny && root.rows.length > 0
            spacing: 0
            PC.Label { Layout.fillWidth: true; elide: Text.ElideRight; text: root.rows.length ? root.label(root.rows[0]) : ""; opacity: 0.75; font: Kirigami.Theme.smallFont }
            PC.Label { Layout.fillWidth: true; text: root.rows.length ? root.number(root.rows[0].value) : ""; font.pixelSize: 34; minimumPixelSize: 12; fontSizeMode: Text.HorizontalFit; font.weight: Font.DemiBold }
            PC.Label { Layout.fillWidth: true; elide: Text.ElideRight; visible: full.size !== "tiny"; text: root.rows.length ? root.diffText(root.rows[0]) : ""; font: root.smallBold; color: root.tone(root.rows[0]) }
            Spark { visible: full.size !== "tiny"; Layout.fillWidth: true; Layout.fillHeight: true; Layout.topMargin: Kirigami.Units.smallSpacing; line: root.rows[0]?.line ?? [] }
            Item { visible: full.size === "tiny"; Layout.fillHeight: true }
        }
        // 大・最大
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing * 2
            visible: full.big && root.rows.length > 0
            spacing: Kirigami.Units.largeSpacing
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                Layout.preferredHeight: 5
                spacing: Kirigami.Units.largeSpacing * 2
                Chart { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 3 }
                Loader { active: full.size === "huge"; visible: active; Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 2; sourceComponent: rowList }
            }
            Kirigami.Separator { Layout.fillWidth: true; opacity: 0.5 }
            News { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredHeight: full.size === "huge" ? 4 : 5 }
            Footer { Layout.fillWidth: true }
        }
        // 中・横長・縦長
        Loader {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing * 2
            active: !full.tiny && !full.big && root.rows.length > 0
            visible: active
            sourceComponent: ColumnLayout {
                spacing: 2
                Loader { Layout.fillWidth: true; Layout.fillHeight: true; sourceComponent: rowList }
                Footer { Layout.fillWidth: true }
            }
        }
        // 一覧（行は上から詰める。最大の右側は数字だけ）。入りきらなければホイールで縦に動かす（2026-12-04 本人）
        Component {
            id: rowList
            ListView {
                id: listBox
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: root.rows
                PC.ScrollBar.vertical: PC.ScrollBar { id: vbar; policy: listBox.contentHeight > listBox.height ? PC.ScrollBar.AlwaysOn : PC.ScrollBar.AlwaysOff }
                delegate: RowLayout {
                    required property var modelData
                    width: ListView.view.width - (vbar.visible ? vbar.width + 2 : 0)
                    height: full.gu * 2.4
                    spacing: Kirigami.Units.largeSpacing
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: full.gu * 3
                        spacing: 0
                        PC.Label { Layout.fillWidth: true; elide: Text.ElideRight; text: root.label(modelData) }
                        PC.Label { Layout.fillWidth: true; elide: Text.ElideRight; font: Kirigami.Theme.smallFont; opacity: 0.65; text: root.shortDate(modelData.date) + (modelData.stale ? "（" + i18n("前の値") + "）" : "") }
                    }
                    Spark { visible: full.wide && modelData.line.length > 1; Layout.fillHeight: true; Layout.preferredWidth: full.width * 0.22; line: modelData.line }
                    ColumnLayout {
                        Layout.fillWidth: false
                        Layout.preferredWidth: full.wide ? full.gu * 8 : full.gu * 6
                        spacing: 0
                        PC.Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; font.weight: Font.DemiBold; text: root.number(modelData.value) }
                        PC.Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; font: root.smallBold; color: root.tone(modelData); text: full.wide ? root.diffText(modelData) : root.diffText(modelData).replace(/^[^（]*（(.*)）$/, "$1") }
                    }
                }
            }
        }
    }
}
