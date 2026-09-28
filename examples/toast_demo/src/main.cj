package toast_demo

import std.env.*
import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.richwidgets.*
import cjqt6.widgets.*

// ============================================================
// 轻提示演示：点按钮弹卡片
// ------------------------------------------------------------
// 两条路各有一个按钮，便于对照：
//   - `Toast`       独立无边框顶层窗口（可超出窗口边界；默认半透明卡片）
//   - `InlineToast` 锚点窗口的**子控件**卡片（不越出窗口；不依赖窗口合成）
// 状态面板每 300ms 刷新，实时显示两条路的状态（可见性 / 坐标 / 尺寸）。
//
// 环境变量（可选）：
//   TOASTDEMO_AUTO=1    每 2 秒自动循环弹三种轻提示（演示 / 冒烟用，无需点按钮）
//   TOASTDEMO_OPAQUE=1  用 `Toast.setOpaqueCard(true)`：卡片改不透明窗口。
//                       半透明（分层）窗口在部分机器上**只有应用处于前台时才被合成**，
//                       症状是"提示不显示，先用鼠标点一下应用窗口才冒出来"；开着可靠。
//
// 运行：cd examples/toast_demo && cjpm run
//      或根目录：pwsh -File examples/run-example.ps1 toast_demo
// ============================================================

/// 状态面板
var gStatus: ?QLabel = None
/// 状态面板刷新计时器
var gRefreshTimer: ?QTimer = None
/// 连发计时器与剩余条数
var gBurstTimer: ?QTimer = None
var gBurstLeft: Int32 = 0
/// 自动演示（脚本化验证用）
var gAutoTimer: ?QTimer = None
var gAutoSeq: Int32 = 0
/// 【成功】按钮（自动模式用它验证"点击"这条路）
var gBtnSuccess: ?QPushButton = None

/// 窗口内提示（`InlineToast`）的状态行
func inlineStatusText(): String {
    match (InlineToast.latestInstance()) {
        case Some(t) =>
            let vis = if (t.isVisible()) {
                "可见"
            } else {
                "不可见"
            }
            let state = if (t.isClosed()) {
                "已隐藏"
            } else {
                "显示中"
            }
            return "窗口内提示：${ToastType.name(t.kindOf())} @ ${ToastPosition.name(t.currentPosition())} " +
                "${vis}（${state}）  窗口内坐标：(${t.x()}, ${t.y()})  ${t.width()}x${t.height()}"
        case None => return "窗口内提示：无"
    }
}

/// 状态面板文案
func statusText(): String {
    match (Toast.latestInstance()) {
        case Some(t) =>
            let vis = if (t.isVisible()) {
                "可见"
            } else {
                "不可见"
            }
            let state = if (t.isClosed()) {
                "已关闭"
            } else {
                "显示中"
            }
            return "最近一条：${ToastType.name(t.kindOf())} @ ${ToastPosition.name(t.currentPosition())}\n" +
                "窗口系统：${vis}（${state}）    底板自绘次数：${t.paintCount()}\n" +
                "屏幕坐标：(${t.x()}, ${t.y()})    尺寸：${t.width()} x ${t.height()}\n\n" + inlineStatusText()
        case None => return "最近一条：无（尚未调用 Toast）\n\n点下面任意按钮弹一张卡片；\n" +
            "【窗口内浮层】那条路在窗口内部，任何环境都可见。\n\n" + inlineStatusText()
    }
}

func refreshStatus(): Unit {
    if (let Some(l) <- gStatus) {
        l.setText(statusText())
    }
}

/// 是否自动演示（每 2 秒自动弹一条，三拍循环）
func autoMode(): Bool {
    match (getVariable("TOASTDEMO_AUTO")) {
        case Some(v) => v == "1"
        case None => false
    }
}

/// 是否使用不透明卡片（`TOASTDEMO_OPAQUE=1`）
func opaqueMode(): Bool {
    match (getVariable("TOASTDEMO_OPAQUE")) {
        case Some(v) => v == "1"
        case None => false
    }
}

// ---- 回调：不能捕获可变局部变量，一律走全局 ----

let onRefreshTick: VoidCallback = {
    => refreshStatus()
}
let onBurstTick: VoidCallback = {
    =>
        gBurstLeft -= 1
        Toast.warning("连发第 ${3 - gBurstLeft} 条（上一条会被替换）", durationMs: 4000,
            position: ToastPosition.TopRight)
        if (gBurstLeft <= 0) {
            if (let Some(t) <- gBurstTimer) {
                t.stop()
            }
        }
}

/// 自动演示三拍循环：① 定时器弹 ② 等价于"用户点【成功】" ③ 窗口内浮层
let onAutoTick: VoidCallback = {
    =>
        gAutoSeq += 1
        let phase = gAutoSeq % 3
        if (phase == 1) {
            Toast.success("自动演示第 ${gAutoSeq} 拍（定时器触发）", durationMs: 3000, position: ToastPosition.TopRight)
        } else if (phase == 2) {
            match (gBtnSuccess) {
                case Some(b) => b.click()
                case None => ()
            }
        } else {
            InlineToast.success("窗口内提示（自动第 ${gAutoSeq} 拍）", durationMs: 4000)
        }
}

// ---- 按钮工厂（闭包捕获的是不可变参数，安全）----

/// 「弹某类型提示」按钮（走顶层 `Toast`）
func makeKindButton(text: String, kind: Int32): QPushButton {
    let btn = QPushButton()
    btn.setText(text)
    btn.setFixedSize(118, 34)
    btn.setOnClickCapture(
        {
            =>
                Toast.showAt("${text}：这是一条轻提示", durationMs: 4000, kind: kind, position: ToastPosition.TopRight)
                println("[toast_demo] 点击「${text}」 → ${statusText()}")
        }
    )
    btn
}

/// 「弹在某位置」按钮（走顶层 `Toast`）
func makePosButton(text: String, pos: Int32): QPushButton {
    let btn = QPushButton()
    btn.setText(text)
    btn.setFixedSize(118, 34)
    btn.setOnClickCapture(
        {
            =>
                Toast.info("位置：${ToastPosition.name(pos)}", durationMs: 4000, position: pos)
                println("[toast_demo] 点击「${text}」 → ${statusText()}")
        }
    )
    btn
}

/// 开始连发（展示"新提示替换旧提示"）
func startBurst(): Unit {
    gBurstLeft = 3
    if (let Some(t) <- gBurstTimer) {
        t.start()
    }
    println("[toast_demo] 连发 3 条（每 900ms 一条）")
}

main(): Int32 {
    let app = QApplication()

    let window = QWidget()
    window.setTitle("轻提示演示：点按钮弹卡片")
    window.resize(960, 540)

    // ★ 关主窗口时收尾：轻提示卡片是**无父顶层窗口**（且 QuitOnClose=false），
    //   既不随主窗口消失、也不会让进程退出 —— 应用必须自己清理并退出。
    window.setOnCloseCapture(
        {
            =>
                Toast.clear()
                InlineToast.clear()
                QApp.quit()
        }
    )

    // 定位基准 = 本窗口：顶层卡片贴窗口右上角；窗口内卡片贴窗口内部右上角
    Toast.setDefaultAnchor(Some(window))
    Toast.setDefaultPosition(ToastPosition.TopRight)
    InlineToast.setDefaultAnchor(Some(window))
    InlineToast.setDefaultPosition(ToastPosition.TopRight)
    if (opaqueMode()) {
        Toast.setOpaqueCard(true)
        println("[toast_demo] 已开启不透明卡片（TOASTDEMO_OPAQUE=1）")
    }

    // ---- 说明 ----
    let title = QLabel()
    title.setText("点按钮弹轻提示：【类型】/【位置】走顶层 Toast，【窗口内浮层】走 InlineToast")
    title.setMaximumSize(700, 30)
    title.setStyleSheet("QLabel { font-size: 14px; font-weight: bold; color: #303133; }")

    let hint = QLabel()
    hint.setText(
        "顶层卡片是不进任务栏、不抢焦点的独立小窗（可超出窗口边界）；\n" +
            "窗口内浮层是窗口的子控件，任何环境都可见（不依赖窗口合成）。\n" +
            "右侧面板每 300ms 刷新两条路的状态。")
    hint.setWordWrap(true)
    hint.setMinimumSize(500, 48)
    hint.setMaximumSize(620, 90)
    hint.setStyleSheet("QLabel { color: #606266; font-size: 12px; }")

    let status = QLabel()
    status.setText(statusText())
    status.setWordWrap(true)
    status.setMinimumSize(270, 150)
    status.setStyleSheet(
        "QLabel { background-color: #f5f7fa; border: 1px solid #e4e7ed; border-radius: 6px;" +
            " padding: 10px; color: #303133; font-size: 12px; }")
    gStatus = Some(status)

    // ---- 按钮：每行末尾都要 addStretch()，否则行内剩余空间会被摊进间距、把按钮挤出窗口 ----
    let row1 = QHBoxLayout()
    row1.setSpacing(8)
    let btnSuccess = makeKindButton("成功", ToastType.Success)
    gBtnSuccess = Some(btnSuccess)
    row1.addWidget(btnSuccess.getPtr())
    row1.addWidget(makeKindButton("警告", ToastType.Warning).getPtr())
    row1.addWidget(makeKindButton("错误", ToastType.Error).getPtr())
    row1.addWidget(makeKindButton("普通", ToastType.Info).getPtr())
    row1.addStretch()

    let row2 = QHBoxLayout()
    row2.setSpacing(8)
    row2.addWidget(makePosButton("左上", ToastPosition.TopLeft).getPtr())
    row2.addWidget(makePosButton("上中", ToastPosition.Top).getPtr())
    row2.addWidget(makePosButton("右上", ToastPosition.TopRight).getPtr())
    row2.addWidget(makePosButton("正中", ToastPosition.Center).getPtr())
    row2.addWidget(makePosButton("右下", ToastPosition.BottomRight).getPtr())
    row2.addStretch()

    let btnBurst = QPushButton()
    btnBurst.setText("连发 3 条")
    btnBurst.setFixedSize(118, 34)
    btnBurst.setOnClickCapture({=> startBurst()})

    let btnLong = QPushButton()
    btnLong.setText("长驻 20 秒")
    btnLong.setFixedSize(118, 34)
    btnLong.setOnClickCapture(
        {
            =>
                Toast.error("长驻提示：20 秒后自动消失", durationMs: 20000, position: ToastPosition.TopRight)
                println("[toast_demo] 点击「长驻 20 秒」 → ${statusText()}")
        }
    )

    let btnInline = QPushButton()
    btnInline.setText("窗口内浮层")
    btnInline.setFixedSize(118, 34)
    btnInline.setOnClickCapture(
        {
            =>
                InlineToast.success("窗口内轻提示（InlineToast）", durationMs: 4000)
                println("[toast_demo] 点击「窗口内浮层」 → ${statusText()}")
        }
    )

    let btnClear = QPushButton()
    btnClear.setText("清空提示")
    btnClear.setFixedSize(118, 34)
    btnClear.setOnClickCapture(
        {
            =>
                Toast.clear()
                InlineToast.clear()
                refreshStatus()
        }
    )

    let row3 = QHBoxLayout()
    row3.setSpacing(8)
    row3.addWidget(btnBurst.getPtr())
    row3.addWidget(btnLong.getPtr())
    row3.addWidget(btnInline.getPtr())
    row3.addWidget(btnClear.getPtr())
    row3.addStretch()

    let left = QVBoxLayout()
    left.setSpacing(10)
    left.addWidget(title.getPtr())
    left.addWidget(hint.getPtr())
    left.addLayout(row1.getPtr())
    left.addLayout(row2.getPtr())
    left.addLayout(row3.getPtr())
    left.addStretch()

    let right = QVBoxLayout()
    right.addWidget(status.getPtr())
    right.addStretch()

    let body = QHBoxLayout()
    body.setSpacing(14)
    body.addLayout(left.getPtr())
    body.addLayout(right.getPtr())

    let root = QVBoxLayout()
    root.setMargins(Margins(16, 16, 16, 16))
    root.addLayout(body.getPtr())
    window.setLayout(root.getPtr())

    // ---- 计时器 ----
    let refresh = QTimer()
    refresh.setInterval(300)
    refresh.setOnTimeout(onRefreshTick)
    refresh.start()
    gRefreshTimer = Some(refresh)

    let burst = QTimer()
    burst.setInterval(900)
    burst.setOnTimeout(onBurstTick)
    gBurstTimer = Some(burst)

    if (autoMode()) {
        let auto = QTimer()
        auto.setInterval(2000)
        auto.setOnTimeout(onAutoTick)
        auto.start()
        gAutoTimer = Some(auto)
        println("[toast_demo] 自动演示模式（TOASTDEMO_AUTO=1）：每 2 秒一拍，三拍循环")
    }

    window.show()
    println("[toast_demo] 主窗口 ${window.width()}x${window.height()} @ (${window.x()}, ${window.y()})")
    println("[toast_demo] 顶层卡片贴窗口右上角外侧；窗口内浮层贴窗口内部右上角")
    return app.exec()
}
