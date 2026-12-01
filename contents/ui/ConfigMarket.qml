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
        QQC2.TextField { id: symbols; Kirigami.FormData.label: i18n("指数の記号（鍵が要る・9 つまで・空なら使わない）:"); placeholderText: "DJI,N225"; Layout.preferredWidth: Kirigami.Units.gridUnit * 16 }
        QQC2.Label { text: i18n("指数は終値です。無料の鍵は 1 日 20 回なので、1 つにつき 12 時間に 1 回だけ読みます。鍵は自分で作り、個人で見るためだけに使ってください（EODHD の条件）。"); wrapMode: Text.Wrap; Layout.maximumWidth: Kirigami.Units.gridUnit * 20 }
    }
}
