// ============================================================
// CjDash 设置页（QML 渲染，嵌在 Widgets 布局里）
// ------------------------------------------------------------
// 为什么是"自包含展示页"而不是数据绑定页：
//   - CJQT6 的 QQuickWidget **没有** rootContext()/setContextProperty*()/status()
//     （那些在 QQmlApplicationEngine 上），无法从仓颉侧把设置值推给嵌入式 QML（G22）；
//   - QQuickItem 也 **没有** property getter/setter，QML → 仓颉回传同样做不了（G21）。
//   本页因此演示"混合渲染 + QML 内部可交互"，并把"值来自仓颉侧"这件事写成说明文字。
//
// 加载方式：由仓颉侧传**文件系统绝对路径**（G12：不走 qrc:/）。
// 依赖：只用 QtQuick 基础模块，不含 Controls，减少运行时 QML 模块依赖。
// ============================================================
import QtQuick 2.15

Rectangle {
    id: root
    color: "#181A20"

    // QML 内部交互演示（点击计数，不影响 Widgets 侧）
    property int clicks: 0

    Column {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 12

        Text {
            text: "设置 · QML 渲染"
            color: "#E6EAF2"
            font.pixelSize: 20
            font.bold: true
        }

        Rectangle {
            width: parent.width
            height: 1
            color: "#2A2F3A"
        }

        Text {
            text: "渲染方式：Widgets 页签内嵌 QQuickWidget（混合渲染）"
            color: "#9AA4B2"
            font.pixelSize: 13
        }
        Text {
            text: "加载路径：文件系统绝对路径（未使用 .qrc）"
            color: "#9AA4B2"
            font.pixelSize: 13
        }
        Text {
            text: "当前设置：轮询间隔 60 秒 · 温度阈值 28.0 ℃ · 数据源 2 个"
            color: "#9AA4B2"
            font.pixelSize: 13
        }

        Rectangle {
            width: parent.width
            height: 44
            radius: 6
            color: "#1F232B"
            border.color: "#2A2F3A"
            Text {
                anchors.centerIn: parent
                text: "QML 侧可交互：点击计数 = " + root.clicks
                color: "#00D9B5"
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
            color: "#5B6470"
            font.pixelSize: 11
            wrapMode: Text.WordWrap
            width: parent.width
        }
        Text {
            text: "CjDash 0.1.0 · QQuickWidget 内嵌渲染"
            color: "#5B6470"
            font.pixelSize: 11
        }
    }
}
