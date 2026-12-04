// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
KCM.SimpleKCM {
    id: page
    property alias cfg_pairs: pairs.text
    property alias cfg_symbols: symbols.text
    property string cfg_feeds
    property string cfg_colors
    readonly property var colorChoices: [
        { key: "jp", text: i18n("日本式（上昇は赤・下落は青）") },
        { key: "west", text: i18n("欧米式（上昇は緑・下落は赤）") },
        { key: "none", text: i18n("色を付けない") }
    ]
    readonly property var feeds: { try { return JSON.parse(cfg_feeds) } catch (e) { return [] } }
    function save(list) { cfg_feeds = JSON.stringify(list) }
    function add(name, url) { if (page.feeds.length < 12) save(page.feeds.filter(f => f.url !== url).concat([{ name: name || url.split("/")[2], url: url }])) }
    // はじめから選べる配信: 公的機関が自分で出している公式の RSS だけ（2026-12-03 に読めることを確かめた）
    readonly property var presets: [
        { name: i18n("日本銀行 新着"), url: "https://www.boj.or.jp/rss/whatsnew.xml" },
        { name: i18n("金融庁 新着"), url: "https://www.fsa.go.jp/fsaNewsListAll_rss2.xml" },
        { name: i18n("財務省 新着"), url: "https://www.mof.go.jp/news.rss" },
        { name: i18n("米連邦準備制度（FRB）発表"), url: "https://www.federalreserve.gov/feeds/press_all.xml" },
        { name: i18n("欧州中央銀行（ECB）発表"), url: "https://www.ecb.europa.eu/rss/press.xml" }
    ]
    Kirigami.FormLayout {
        QQC2.TextField { id: pairs; Kirigami.FormData.label: i18n("為替（6 つまで）:"); placeholderText: "USD/JPY,EUR/JPY"; Layout.preferredWidth: Kirigami.Units.gridUnit * 16 }
        QQC2.TextField { id: symbols; Kirigami.FormData.label: i18n("指数の記号（鍵が要る・9 つまで・空なら使わない）:"); placeholderText: "DJI,N225"; Layout.preferredWidth: Kirigami.Units.gridUnit * 16 }
        QQC2.Label { text: i18n("指数は終値です。無料の鍵は 1 日 20 回なので、1 つにつき 12 時間に 1 回だけ読みます。鍵は自分で作り、個人で見るためだけに使ってください（EODHD の条件）。"); wrapMode: Text.Wrap; Layout.maximumWidth: Kirigami.Units.gridUnit * 20 }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("上がった・下がったの色:")
            model: page.colorChoices.map(c => c.text)
            currentIndex: Math.max(0, page.colorChoices.findIndex(c => c.key === page.cfg_colors))
            onActivated: i => page.cfg_colors = page.colorChoices[i].key
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("ニュース（大・最大の大きさで下に出す）") }
        Repeater {
            model: page.feeds
            RowLayout {
                required property var modelData
                required property int index
                Layout.preferredWidth: Kirigami.Units.gridUnit * 20
                QQC2.Label { text: modelData.name; Layout.fillWidth: true; elide: Text.ElideRight }
                QQC2.Button { icon.name: "go-up"; enabled: index > 0; onClicked: { const l = page.feeds.slice(); l.splice(index - 1, 0, l.splice(index, 1)[0]); page.save(l) } }
                QQC2.Button { icon.name: "list-remove"; onClicked: page.save(page.feeds.filter((f, i) => i !== index)) }
            }
        }
        RowLayout {
            Kirigami.FormData.label: i18n("選んで足す:")
            QQC2.ComboBox { id: preset; model: page.presets; textRole: "name"; Layout.preferredWidth: Kirigami.Units.gridUnit * 14 }
            QQC2.Button { text: i18n("足す"); enabled: !page.feeds.some(f => f.url === page.presets[preset.currentIndex].url); onClicked: page.add(page.presets[preset.currentIndex].name, page.presets[preset.currentIndex].url) }
        }
        RowLayout {
            Kirigami.FormData.label: i18n("アドレスで足す:")
            QQC2.TextField { id: name; placeholderText: i18n("名前"); Layout.preferredWidth: Kirigami.Units.gridUnit * 6 }
            QQC2.TextField { id: url; placeholderText: "https://"; Layout.preferredWidth: Kirigami.Units.gridUnit * 10; inputMethodHints: Qt.ImhUrlCharactersOnly; onAccepted: addUrl.clicked() }
            QQC2.Button {
                id: addUrl
                text: i18n("足す")
                enabled: /^https:\/\/[^\s"'<>]+$/.test(url.text.trim()) && page.feeds.length < 12
                onClicked: if (enabled) { page.add(name.text.trim(), url.text.trim()); name.clear(); url.clear() }
            }
        }
        RowLayout {
            Kirigami.FormData.label: i18n("配信を探す:")
            QQC2.TextField { id: word; placeholderText: i18n("新聞社・証券会社などの名前"); Layout.preferredWidth: Kirigami.Units.gridUnit * 10; onAccepted: search.clicked() }
            QQC2.Button { id: search; icon.name: "search"; text: i18n("ウェブで探す"); enabled: word.text.trim() !== ""; onClicked: Qt.openUrlExternally("https://www.google.com/search?q=" + encodeURIComponent(word.text.trim() + " RSS")) }
        }
        QQC2.Label { text: i18n("見つけた配信のアドレス（https）を上の欄に入れてください。配信元の利用条件は、それぞれの場所で確かめてください。"); wrapMode: Text.Wrap; Layout.maximumWidth: Kirigami.Units.gridUnit * 20; opacity: 0.75 }
    }
}
