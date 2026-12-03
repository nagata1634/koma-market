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
    readonly property var labels: ({ "DJI.INDX": i18n("NYダウ"), "GSPC.INDX": "S&P500", "IXIC.INDX": i18n("ナスダック総合"), "N225.INDX": i18n("日経平均"), "GDAXI.INDX": i18n("ドイツ DAX"), "HSI.INDX": i18n("香港ハンセン"), "SSEC.INDX": i18n("上海総合"), "KS11.INDX": i18n("韓国 KOSPI"), "FCHI.INDX": i18n("フランス CAC40"), "STOXX50E.INDX": i18n("ユーロ STOXX50"), "AXJO.INDX": i18n("豪州 ASX200"), "NSEI.INDX": i18n("インド NIFTY50"), "TWII.INDX": i18n("台湾加権"), "USD/JPY": i18n("ドル円"), "EUR/JPY": i18n("ユーロ円"), "GBP/JPY": i18n("ポンド円"), "AUD/JPY": i18n("豪ドル円"), "CNY/JPY": i18n("人民元円") })
    readonly property var rows: data_ ? data_.fx.concat(data_.index).filter(r => r.value !== undefined) : []
    readonly property bool wantsKey: !!data_ && !data_.key && Plasmoid.configuration.symbols.trim() !== ""
    readonly property string problem: data_ && data_.fx.concat(data_.index).some(r => r.error) ? i18n("一部を取れませんでした") : ""
    function label(r) { return labels[r.name] ?? r.name }
    function number(v) { return v.toLocaleString(Qt.locale(), "f", 2) }
    function diff(r) { return r.before ? r.value - r.before : null }
    function diffText(r) { const d = diff(r); return d === null ? "" : (d >= 0 ? "+" : "−") + number(Math.abs(d)) + "（" + (d >= 0 ? "+" : "−") + Math.abs(d / r.before * 100).toFixed(2) + "%）" }
    function shortDate(d) { return Number(d.slice(5, 7)) + "/" + Number(d.slice(8, 10)) }

    function run(args) {
        const program = Qt.resolvedUrl("../bin/market.py").toString().replace("file://", "")
        runner.connectSource("python3 -B '" + program.replace(/'/g, "'\\''") + "' " + args)
    }
    function quoted(t) { return "'" + encodeURIComponent(t).replace(/'/g, "%27") + "'" }
    function refresh() { run("get " + quoted(Plasmoid.configuration.pairs) + " " + quoted(Plasmoid.configuration.symbols)) }
    function setKey() { note = ""; run("setkey") }
    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, result) => {
            disconnectSource(source)
            let d = null
            try { d = JSON.parse(result.stdout) } catch (e) { return }
            if (d.result) {
                root.note = ({ ok: "", cancelled: "", bad: i18n("その鍵は使えませんでした（誤りか、今日の回数の上限）"), network: i18n("つながりませんでした"), store: i18n("ウォレットに保存できませんでした") })[d.result] ?? ""
                if (d.result === "ok") root.refresh()
            } else if (d.fx) {
                root.data_ = d
            }
        }
    }
    Connections {
        target: Plasmoid.configuration
        function onPairsChanged() { root.refresh() }
        function onSymbolsChanged() { root.refresh() }
    }
    Timer { interval: 30 * 60 * 1000; running: true; repeat: true; onTriggered: root.refresh() }
    Component.onCompleted: refresh()

    component Spark: Canvas {
        property var line: []
        property color ink: Kirigami.Theme.highlightColor
        onLineChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            if (line.length < 2) return
            const lo = Math.min(...line), hi = Math.max(...line), span = hi - lo || 1
            c.strokeStyle = ink; c.lineWidth = 2; c.lineJoin = "round"; c.beginPath()
            line.forEach((v, i) => { const x = 2 + (width - 4) * i / (line.length - 1), y = 3 + (height - 6) * (1 - (v - lo) / span); i ? c.lineTo(x, y) : c.moveTo(x, y) })
            c.stroke()
        }
    }

    fullRepresentation: Item {
        id: full
        readonly property real gu: Kirigami.Units.gridUnit
        Layout.preferredWidth: gu * 24
        Layout.preferredHeight: gu * 12
        Layout.minimumWidth: gu * 6
        Layout.minimumHeight: gu * 3
        // 大きさは 7 種。最小=代表 1 つの数字 / 小=代表 1 つと折れ線 / 縦長=一覧（数字だけ） / 中・横長・大・最大=一覧と折れ線
        readonly property string size: Core.sizeName(width, height)
        readonly property bool tiny: size === "small" || size === "tiny"
        readonly property bool wide: !tiny && size !== "tall"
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
            PC.Label { Layout.fillWidth: true; elide: Text.ElideRight; visible: full.size !== "tiny"; text: root.rows.length ? root.diffText(root.rows[0]) : ""; font: Kirigami.Theme.smallFont; opacity: 0.85 }
            Spark { visible: full.size !== "tiny"; Layout.fillWidth: true; Layout.fillHeight: true; Layout.topMargin: Kirigami.Units.smallSpacing; line: root.rows[0]?.line ?? [] }
            Item { visible: full.size === "tiny"; Layout.fillHeight: true }
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing * 2
            visible: !full.tiny && root.rows.length > 0
            spacing: 2
            Repeater {
                model: root.rows.slice(0, Math.max(1, Math.floor((full.height - full.gu * (root.wantsKey ? 4.5 : 2)) / (full.gu * 2.2))))
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: full.gu * 2.4
                    Layout.fillHeight: false // 中の折れ線に引き伸ばされない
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
                        PC.Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; font: Kirigami.Theme.smallFont; opacity: 0.85; text: full.wide ? root.diffText(modelData) : root.diffText(modelData).replace(/^[^（]*（(.*)）$/, "$1") }
                    }
                }
            }
            Item { Layout.fillHeight: true } // 行は上から詰める
            RowLayout {
                visible: root.wantsKey
                Layout.fillWidth: true
                PC.Label { Layout.fillWidth: true; wrapMode: Text.Wrap; font: Kirigami.Theme.smallFont; textFormat: Text.StyledText; text: root.note || i18n("世界の指数も見るには、<a href=\"https://eodhd.com/register\">無料の鍵</a>を入れてください"); onLinkActivated: l => Qt.openUrlExternally(l) }
                PC.Button { text: i18n("鍵を入れる"); onClicked: root.setKey() }
            }
            PC.Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; font: Kirigami.Theme.smallFont; opacity: 0.6; text: root.problem || "Frankfurter" + (root.data_?.index.length ? "・EODHD" : "") }
        }
    }
}
