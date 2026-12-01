// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
KCM.SimpleKCM {
    property alias cfg_pairs: pairs.text
    property alias cfg_symbols: symbols.text
    Kirigami.FormLayout {
        QQC2.TextField { id: pairs; Kirigami.FormData.label: i18n("為替（6 つまで）:"); placeholderText: "USD/JPY,EUR/JPY"; Layout.preferredWidth: Kirigami.Units.gridUnit * 16 }
        QQC2.TextField { id: symbols; Kirigami.FormData.label: i18n("ETF の記号（鍵が要る・6 つまで・空なら使わない）:"); placeholderText: "DIA,SPY"; Layout.preferredWidth: Kirigami.Units.gridUnit * 16 }
        QQC2.Label { text: i18n("ETF は指数に連動する商品の値段で、指数そのものではありません。無料の鍵は 1 日 25 回なので、6 時間に 1 回だけ読みます。"); wrapMode: Text.Wrap; Layout.maximumWidth: Kirigami.Units.gridUnit * 20 }
    }
}
