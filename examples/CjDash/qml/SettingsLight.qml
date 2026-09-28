// ============================================================
// CjDash 设置页（浅色皮肤）
// ------------------------------------------------------------
// 为什么是两份 QML 文件而不是一份带参数：
//   CJQT6 的 QQuickWidget **没有** rootContext()/setContextProperty*()（G22），
//   QQuickItem 也没有 property getter/setter（G21）—— 仓颉侧无法把"当前主题"推给
//   已加载的 QML，所以切主题时改为**换一份皮肤文件重新 setSource**（见 SettingsPage.applyTheme）。
//   将来库补上属性通道后，这两份可合并为一份 + 一个 theme 属性。
//
// 其余约定同 Settings.qml：值不绑定、只展示；只用 QtQuick 基础模块；走文件系统绝对路径。
// ============================================================
import QtQuick 2.15

Rectangle {
    id: root
    color: "#ffffff"

    // QML 内部交互演示（点击计数，不影响 Widgets 侧）
    property int clicks: 0

    Column {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 12

        Text {
            text: "设置 · QML 渲染（浅色）"
            color: "#1f2329"
            font.pixelSize: 20
            font.bold: true
        }

        Rectangle {
            width: parent.width
            height: 1
            color: "#e5e7eb"
        }

        Text {
            text: "渲染方式：Widgets 页签内嵌 QQuickWidget（混合渲染）"
            color: "#5b6470"
            font.pixelSize: 13
        }
        Text {
            text: "加载路径：文件系统绝对路径（未使用 .qrc）"
            color: "#5b6470"
            font.pixelSize: 13
        }
        Text {
            text: "当前设置：轮询间隔 60 秒 · 温度阈值 28.0 ℃ · 数据源 2 个"
            color: "#5b6470"
            font.pixelSize: 13
        }

        Rectangle {
            width: parent.width
            height: 44
            radius: 6
            color: "#f5f7fa"
            border.color: "#e5e7eb"
            Text {
                anchors.centerIn: parent
                text: "QML 侧可交互：点击计数 = " + root.clicks
                color: "#0f9b84"
                font.pixelSize: 13
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.clicks = root.clicks + 1
            }
        }

        Text {
            text: "说明：设置值的双向绑定需要库侧补接口 —— 嵌入版推值需 QQuickWidget.rootContext()"
                + " / setContextProperty*，回传需 QQuickItem.property / setProperty（见方案 0.3 的 G21/G22）。"
            color: "#8a93a0"
            font.pixelSize: 11
            wrapMode: Text.WordWrap
            width: parent.width
        }
        Text {
            text: "CjDash 0.1.0 · QQuickWidget 内嵌渲染 · 浅色皮肤"
            color: "#8a93a0"
            font.pixelSize: 11
        }
    }
}
