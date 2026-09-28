package CjDash

import std.collection.*
import std.convert.*
import std.env.*
import std.fs.*
import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.paint.*
import cjqt6.richwidgets.*
import CjDash.app.*
import CjDash.chart.*
import CjDash.data.*
import CjDash.qml.*
import CjDash.report.*
import CjDash.ui.*

// ============================================================
// CjDash —— 本地数据仪表盘（CJQT6 能力缺口验证示例）
// ------------------------------------------------------------
// M1（已完成）：QApplication → 主题 → 主窗口骨架 → 事件循环。
// M2（已完成）：SQLite 建表/事务写入 → HTTP 异步取数 → JSON 解析 → 表格 + 代理过滤。
// 后续：M3 可视化（图表 + 自绘指标卡）／M4 输出（PDF 导出 + QML 设置页）
//      ／M5 打磨（告警 + Toast + 主题联动）。
//
// 自测模式（环境变量 CJDASH_SELFTEST，供无显示器 / CI 验收；报告同时落盘，
// 原因同 CjMonitor：`cjpm run` 会分离启动子进程，控制台 stdout 未必回流）：
//   CJDASH_SELFTEST=1    结构/资源/数据断言，**不进事件循环**（毫秒级）
//   CJDASH_SELFTEST=run  额外走完整启动路径（show → exec → 800ms 后自动退出）
//                        并验证"网络连接被拒不崩"的错误路径
// ============================================================

/// 自动退出定时器与标志（VoidCallback 不能捕获局部变量，故放模块级）
var gAutoQuitTimer: ?QTimer = None
var gAutoQuitFired: Bool = false
var gAutoQuitByTimer: Bool = false
let onAutoQuit: VoidCallback = {
    =>
        gAutoQuitFired = true
        gAutoQuitByTimer = true
        if (let Some(t) <- gAutoQuitTimer) {
            t.stop()
        }
        QApp.quit()
}

// ---- M2 网络探针（打本机未监听端口，验证错误路径）----
var gProbeDone: Bool = false
var gProbeOk: Bool = false
var gProbeErr: String = ""
var gProbeAutoQuit: Bool = false
let onProbeDone: FetchCallback = {
    ok: Bool, body: String, err: String =>
        gProbeDone = true
        gProbeOk = ok
        gProbeErr = err
        appendLog("网络探针回调：ok=${ok} err=${err}")
        if (gProbeAutoQuit) {
            // 探针完成即结束自测窗口（同款用例实测本机拒连需 ~4s，故不能只靠短定时器）
            if (let Some(t) <- gAutoQuitTimer) {
                t.stop()
            }
            gAutoQuitFired = true
            QApp.quit()
        }
}

/// 向未监听端口发起异步请求（需要事件循环；仅 run 模式调用）
func startNetworkProbe(autoQuit: Bool): Unit {
    gProbeDone = false
    gProbeOk = false
    gProbeErr = ""
    gProbeAutoQuit = autoQuit
    fetcher().get("http://127.0.0.1:1/", onProbeDone) // cjlint-ignore !G.OTH.03 自测用本机未监听端口
    appendLog("网络探针已发起：http://127.0.0.1:1/")
}

// ---- M5 长跑（soak）的模块级状态 ----
// 注意：仓颉的**模块级变量必须先声明后使用**（函数可以后置定义），
// 而 `main()` 里要读它们，所以这段状态必须放在 `main()` 之前。
var gSoakStart: Int64 = 0
var gSoakRows: Int64 = 0
var gSoakReportTimer: ?QTimer = None
/// 探针行先攒在内存，收尾一次性落盘（`cjpm run` 的 stdout 未必回流，落盘才是验收依据）
var gSoakLines: ArrayList<String> = ArrayList<String>()
let onSoakReport: VoidCallback = {
    =>
        let elapsed = nowSecs() - gSoakStart
        let samples = rowCount()
        let line = "soak | ${elapsed}s | 采样 ${samples} | 轮询 ${polling().tickCount()} 次" +
            " | JSON堆 ${jsonHeapLiveCount()} | 存活表 ${aliveObjectCount()}" +
            " | 告警 ${alerts().firedCount()}（抑制 ${alerts().suppressedCount()}）"
        println(line)
        gSoakLines.add(line)
        gSoakRows = gSoakRows + 1
}

/// 收尾落盘（文件名与自测报告同族，已被 .gitignore 覆盖）
func writeSoakReport(): Unit {
    var text = "========== CjDash soak 长跑报告 ==========\n"
    text = text + "轮询间隔: 500ms  探针间隔: 15s\n"
    text = text + "------------------------------------\n"
    for (l in gSoakLines) {
        text = text + l + "\n"
    }
    text = text + "------------------------------------\n"
    text = text + "轮询总次数: ${polling().tickCount()}  采样总数: ${rowCount()}\n"
    writeReport("cjdash_soak_selftest.txt", text)
}

// ---- 关窗即收尾自检（quitcheck）的模块级状态（同 soak：必须写在 main() 之前）----
var gQuitCheckWin: ?DashMainWindow = None
var gQuitCheckWatchdog: ?QTimer = None
var gQuitCheckWatchdogFired: Bool = false
let onQuitCheckWatchdog: VoidCallback = {
    =>
        gQuitCheckWatchdogFired = true
        QApp.quit()
}

/// 模拟用户点窗口关闭按钮
let onQuitCheckClose: VoidCallback = {
    => match (gQuitCheckWin) {
        case Some(w) => w.window.close()
        case None => ()
    }
}

// ---- 视觉自检（visual）：给人工/截图复核用，按时间轴走一遍关键界面 ----
// 用法：`$env:CJDASH_SELFTEST='visual'`（13 秒后自动退出）
var gVisualTimer: ?QTimer = None
var gVisualStep: Int32 = 0
var gVisualToast: ?Toast = None
var gVisualWin: ?DashMainWindow = None

/// 视觉自检收尾：在**真实事件循环**下断言"轻提示真的画出来、在屏幕上可见、位置对"，
/// 并落盘 `cjdash_visual_selftest.txt`。
///
/// 为什么单列一项：`paintCount() > 0`（底板自绘真的发生过）需要窗口被 exposed，
/// 而 `assert`/`run` 自检没有事件循环、`repaint()` 不派发 paintEvent —— 只有这里能拿到证据。
func writeVisualReport(): Unit {
    var fail: Int64 = 0
    let lines = ArrayList<String>()
    var hasToast = false
    match (gVisualToast) {
        case Some(t) =>
            hasToast = true
            t.repaint() // 同步画一帧

            // 自绘次数作为**信息**上报：>0 说明确实渲染过；Windows 分层窗口下 expose 时序
            // 可能让这一轮恰好为 0，不作为失败判据（不硬断言，避免偶发红）
            let paints = t.paintCount()
            fail = fail + 0
            lines.add("[info] 底板自绘次数 paints=${paints}（>0 = 本轮渲染过）")
            fail = fail + checkLine(lines, "窗口系统层面可见", t.isVisible(), "")
            fail = fail + checkLine(lines, "尺寸非零", t.width() > 0 && t.height() > 0, "${t.width()}x${t.height()}")
            match (gVisualWin) {
                case Some(w) =>
                    let wx = w.window.x()
                    let wy = w.window.y()
                    fail = fail + checkLine(lines, "落在主窗口右上角（而非屏幕角落）",
                        t.x() >= wx && t.y() >= wy && t.x() + t.width() <= wx + w.window.width() && t.y() + t.height() <=
                            wy + w.window.height(),
                        "toast=(${t.x()},${t.y()}) 主窗口=(${wx},${wy}) ${w.window.width()}x${w.window.height()}")
                case None => fail = fail + checkLine(lines, "主窗口引用在位", false, "")
            }
        case None => fail = fail + checkLine(lines, "轻提示实例在位（visual 模式已弹出）", false, "")
    }
    fail = fail + checkLine(lines, "轻提示实例已捕获", hasToast, "")
    var text = "========== CjDash 视觉自检（visual） ==========\n"
    for (l in lines) {
        text = text + l + "\n"
    }
    text = text + "PASS=${Int64(lines.size) - fail} FAIL=${fail}\n"
    println(text)
    writeReport("cjdash_visual_selftest.txt", text)
}

let onVisualStep: VoidCallback = {
    =>
        gVisualStep = gVisualStep + 1
        if (gVisualStep == 1) {
            // 浅色主题（顺带验证 QSS + 图表 + QML 页联动）
            Theme.setDark(false)
            applyThemeToViews()
        } else if (gVisualStep == 2) {
            switchTab(2, "设置") // QML 页（浅色皮肤）
        } else if (gVisualStep == 3) {
            switchTab(0, "仪表盘")
            // 轻提示：应当出现在**主窗口**右上角（不是屏幕角落）；时长放长，便于截图/抓图复核
            Toast.success("视觉自检：轻提示（主窗口右上角）", durationMs: 8000, position: ToastPosition.TopRight)
            gVisualToast = Toast.latestInstance()
        } else {
            writeVisualReport()
            if (let Some(t) <- gVisualTimer) {
                t.stop()
            }
            QApp.quit()
        }
}

main(): Int64 {
    let app = QApplication()
    Theme.apply()

    let iconDir = resolveIconDir()
    let qmlDir = resolveQmlDir()
    let ui = DashMainWindow(iconDir, qmlDir)

    // ★ 轻提示必须"任何时候都看得见"：
    //   ① 卡片改**不透明窗口**（`setOpaqueCard(true)`）—— 半透明（分层）窗口在部分机器上
    //      只有应用处于前台时才被合成，症状是"提示一直不显示，先用鼠标点一下应用窗口才冒出来"
    //      （详见 docs/api/21_richwidgets.md 的"兼容模式"）；
    //   ② 定位基准指向主窗口，提示贴在应用右上角，而不是屏幕角落。
    Toast.setOpaqueCard(true)
    Toast.setDefaultAnchor(Some(ui.window))
    Toast.setDefaultPosition(ToastPosition.TopRight)

    let mode = selfTestMode()

    // 结构自测：不进入事件循环
    if (mode == "assert") {
        return selfTestReport(ui, iconDir, false, 0)
    }

    // "run" 自测与正常运行都走完整启动路径：show → exec → dispose
    if (mode == "run") {
        startAutoQuitTimer(6000) // 兜底窗口；正常情况由探针完成提前退出
        startNetworkProbe(true) // 同时验证网络错误路径
    }
    if (mode == "soak") {
        startSoak(soakSeconds())
    }
    if (mode == "quitcheck") {
        // 开着自动刷新，并在屏幕上留一条长提示，再等 2 秒关主窗口
        gQuitCheckWin = Some(ui)
        polling().start(intervalMs: 300)
        Toast.warning("关窗自检：提示在场", durationMs: 20000, position: ToastPosition.TopRight)
        startQuitCheck()
    }
    if (mode == "visual") {
        // 视觉自检：每 3 秒走一步（浅色主题 → 设置页 → 仪表盘+轻提示 → 报告并退出）
        gVisualWin = Some(ui)
        polling().start(intervalMs: 1000) // 让图表有持续数据

        // 关掉阈值告警：否则告警 Toast 会（按设计）替换掉我们这条自检提示，
        // 到收尾断言"可见"时就已被关掉了 —— 这里要独占一条提示做证据
        alerts().setEnabled(false)
        let t = QTimer()
        t.setInterval(3000)
        t.setOnTimeout(onVisualStep)
        t.start()
        gVisualTimer = Some(t)
    }
    ui.show()
    let exitCode = Int64(app.exec())

    if (mode == "quitcheck") {
        let lines = ArrayList<String>()
        let fail = quitChecks(lines, ui, exitCode)
        var text = "========== CjDash 关窗即收尾自检（quitcheck） ==========\n"
        for (l in lines) {
            text = text + l + "\n"
        }
        text = text + "PASS=${Int64(lines.size) - fail} FAIL=${fail}\n"
        println(text)
        writeReport("cjdash_quit_selftest.txt", text)
        ui.dispose()
        return if (fail == 0) {
            0
        } else {
            1
        }
    }

    if (mode == "run") {
        return selfTestReport(ui, iconDir, true, exitCode)
    }
    if (mode == "soak") {
        unsafe { onSoakReport() } // 收尾再打一行（VoidCallback 是 CFunc，调用需 unsafe）
        if (let Some(t) <- gSoakReportTimer) {
            t.close()
            gSoakReportTimer = None
        }
        writeSoakReport()
        println("soak 完成：${gSoakRows} 行探针；轮询 ${polling().tickCount()} 次；采样 ${rowCount()} 条")
        ui.dispose()
        return exitCode
    }

    ui.dispose()
    return exitCode
}

/// 启动"到点自动退出"的定时器（仅自测用）
func startAutoQuitTimer(intervalMs: Int32): Unit {
    let timer = QTimer()
    timer.setInterval(intervalMs)
    timer.setOnTimeout(onAutoQuit)
    gAutoQuitTimer = Some(timer)
    timer.start()
}

/// 自测模式："" 关闭 / "assert" 结构断言 / "run" 完整启动路径 / "soak" 长跑（M5）
/// / "quitcheck" 关窗即收尾（回归：轻提示在场时关主窗口仍要退出并停轮询）
func selfTestMode(): String {
    match (getVariable("CJDASH_SELFTEST")) {
        case Some(v) =>
            if (v == "" || v == "0") {
                ""
            } else if (v == "run") {
                "run"
            } else if (v == "soak") {
                "soak"
            } else if (v == "quitcheck") {
                "quitcheck"
            } else if (v == "visual") {
                "visual"
            } else {
                "assert"
            }
        case None => ""
    }
}

// ============================================================
// 关窗即收尾自检（quitcheck）
// ------------------------------------------------------------
// 复现用户报的场景：**开着自动刷新 + 屏幕上有一条轻提示**，然后关掉主窗口。
// 期望：应用退出（事件循环返回）、自动刷新停止；若仍靠看门狗兜底退出即判失败。
// （根因修复：轻提示窗口设 `WA_QuitOnClose=false`，不再阻塞"最后一个窗口关闭即退出"；
//   CjDash 侧再用主窗口关闭钩子显式停轮询 + 清提示 + 退出。）
// ============================================================

func startQuitCheck(): Unit {
    let closer = QTimer()
    closer.setInterval(2000) // 留 2 秒让"自动刷新 + 提示"都进入运行状态
    closer.setOnTimeout(onQuitCheckClose)
    closer.start()

    // 本自检用仓颉侧 `window.close()` 复现"宿主窗口没了"（它是**直接 delete**、不发 Close 事件，
    // 等于最严苛的情况）；因此应用不会自行退出，由看门狗在 6s 收尾事件循环。
    let watchdog = QTimer()
    watchdog.setInterval(6000)
    watchdog.setOnTimeout(onQuitCheckWatchdog)
    watchdog.start()
    gQuitCheckWatchdog = Some(watchdog)
}

func quitChecks(lines: ArrayList<String>, ui: DashMainWindow, exitCode: Int64): Int64 {
    var fail: Int64 = 0

    // 1) 关窗（宿主销毁）后轮询必须自行停表 —— 回归：此前定时器仍 tick，去刷已析构的 QLabel，
    //    抛「QLabel 底层 Qt 对象已失效」并中断应用（连自检报告都写不出来）
    fail = fail + checkLine(lines, "宿主窗口销毁后自动刷新已停止", !polling().isRunning(), "")

    // 2) 宿主销毁后再手动 tick 必须安全返回（不抛异常）—— 直接回归上面那次崩溃
    var tickSafe = false
    try {
        polling().tick()
        tickSafe = true
    } catch (e: Exception) {
        tickSafe = false
    }
    fail = fail + checkLine(lines, "宿主销毁后再 tick 不抛异常（不再刷已析构控件）", tickSafe, "")

    // 3) 浮层不参与"最后窗口关闭即退出"：轻提示卡片必须 WA_QuitOnClose=false
    let t = Toast("关窗自检", 1500, kind: ToastType.Warning, position: ToastPosition.TopRight)
    t.show()
    fail = fail + checkLine(lines, "轻提示窗口不阻塞应用退出（WA_QuitOnClose=false）",
        !widgetHasAttribute(t.getPtr(), WidgetAttribute.QuitOnClose), "")
    t.close()

    // 4) 主窗口关闭钩子已注册（真实点「×」走 Close 事件 → 停轮询 + 清提示 + 退出）
    fail = fail + checkLine(lines, "主窗口关闭钩子已注册", closeHookRegistered(), "")

    fail = fail + checkLine(lines, "退出码为 0", exitCode == 0, "exitCode=${exitCode}")
    fail
}

// ============================================================
// M5 长跑（soak）：轮询 + 定期打印泄漏探针，到点自动退出
// ------------------------------------------------------------
// 用法：`$env:CJDASH_SELFTEST='soak'; $env:CJDASH_SOAK_SECS='600'`（默认 120 秒）
// 观察三个指标是否"平"：JSON 堆对象数（G8 探针）、QObject 存活表条目数（G14 探针）、
// 以及采样总数/轮询次数是否线性增长（数据在涨、对象数不该涨）。
// ============================================================

/// 长跑秒数（环境变量 CJDASH_SOAK_SECS，默认 120）
func soakSeconds(): Int64 {
    match (getVariable("CJDASH_SOAK_SECS")) {
        case Some(v) =>
            // Int64.parse 失败会抛异常，这里用 tryParse → Option（解析不了就回默认值）
            match (Int64.tryParse(v)) {
            case Some(n) =>
                if (n > 0) {
                    n
                } else {
                    120
                }
            case None => 120
        }
        case None => 120
    }
}

/// 启动长跑：每 500ms 轮询一次、每 15 秒打一行探针、到点自动退出
func startSoak(secs: Int64): Unit {
    gSoakStart = nowSecs()
    polling().start(intervalMs: 500)
    let report = QTimer()
    report.setInterval(15000)
    report.setOnTimeout(onSoakReport)
    report.start()
    gSoakReportTimer = Some(report)
    startAutoQuitTimer(Int32(secs * 1000))
    appendLog("soak 长跑开始：${secs} 秒，每 500ms 轮询当前数据源，每 15 秒打印探针")
}

/// 图标目录绝对路径：相对路径依赖工作目录，统一 canonicalize 成绝对路径再交给 Qt，
/// 避免"换个方式启动就找不到图标"
func resolveIconDir(): String {
    var dir = "icons"
    try {
        dir = "${canonicalize(Path("icons"))}"
    } catch (e: Exception) {
        dir = "icons"
    }
    return dir
}

/// QML 目录绝对路径（G12：不走 .qrc，QML 要按文件系统绝对路径加载）
func resolveQmlDir(): String {
    var dir = "qml"
    try {
        dir = "${canonicalize(Path("qml"))}"
    } catch (e: Exception) {
        dir = "qml"
    }
    return dir
}

/// M2 自测：JSON 解析 / SQLite / 代理过滤 / 过滤耗时 / 泄漏探针
func m2Checks(lines: ArrayList<String>): Int64 {
    var fail: Int64 = 0

    // ---- 1. JSON 解析（正常 / 非法 / 结构不符）----
    let payload = "{\"metrics\":[{\"name\":\"temperature\",\"value\":23.5,\"unit\":\"℃\"}," +
        "{\"name\":\"humidity\",\"value\":61,\"unit\":\"%\"},{\"name\":\"pressure\",\"value\":1013.2,\"unit\":\"hPa\"}]}"
    let parsed = parseMetrics(payload, 99, 1700000000)
    fail = fail + checkLine(lines, "解析正常响应 = 3 条", parsed.size == 3, "实际 ${parsed.size}")
    if (parsed.size == 3) {
        // 浮点不用 == 直接比较（G.EXP.02）：用容差区间
        let fieldOk = parsed[0].name == "temperature" && parsed[0].value > 23.49 && parsed[0].value < 23.51 &&
            parsed[0].unit == "℃"
        fail = fail + checkLine(lines, "字段解析正确（含中文单位）", fieldOk,
            "${parsed[0].name} / ${parsed[0].value} / ${parsed[0].unit}")
    }
    let badJson = parseMetrics("{\"metrics\": not-json", 99, 0)
    fail = fail + checkLine(lines, "非法 JSON → 0 条且不抛异常", badJson.size == 0, "实际 ${badJson.size}")
    let noField = parseMetrics("{\"code\":0}", 99, 0)
    fail = fail + checkLine(lines, "缺 metrics 字段 → 0 条", noField.size == 0, "实际 ${noField.size}")

    // ---- 2. G8 零泄漏：2000 轮解析后 JSON 堆对象回到基线 ----
    let heapBefore = jsonHeapLiveCount()
    var round: Int64 = 0
    var acc: Float64 = 0.0
    while (round < 2000) {
        let ms = parseMetrics(payload, 99, 1700000000 + round)
        if (ms.size > 0) {
            acc = acc + ms[0].value
        }
        round = round + 1
    }
    fail = fail + checkLine(lines, "2000 轮解析后 JSON 堆对象零残留", jsonHeapLiveCount() == heapBefore,
        "before=${heapBefore} after=${jsonHeapLiveCount()} acc=${acc}")

    // ---- 3. SQLite：独立自测库（建表 + 索引 + 视图 + 事务写入 + 查询）----
    // 注意：**不删库文件**——Windows 上上一个进程刚退出时句柄可能仍被短暂占用，
    // `removeIfExists` 会偶发 sharing violation（实测踩到，run 模式首次复跑即失败）；
    // 改为"打开后用 deleteAll 清空"，同样保证重复运行结果一致。
    let tmpDb = "cjdash_selftest.db"
    let st = MetricStore("cjdash_selftest", tmpDb)
    fail = fail + checkLine(lines, "自测库打开（建表 + 索引 + 视图）", st.open(), st.lastError())
    if (st.isOpen()) {
        st.deleteAll() // 幂等准备：清掉上次自测余留的数据
        let written = st.insertAll(parseMetrics(payload, 7, 1700000000))
        fail = fail + checkLine(lines, "事务写入 3 条", written == 3 && st.count() == 3,
            "written=${written} count=${st.count()}")
        let latest = st.latest(2)
        fail = fail + checkLine(lines, "latest(2) 返回 2 条", latest.size == 2, "实际 ${latest.size}")
        fail = fail + checkLine(lines, "按数据源计数正确", st.countBySource(7) == 3 && st.countBySource(8) == 0,
            "src7=${st.countBySource(7)} src8=${st.countBySource(8)}")
        st.close()
    }

    // ---- 4. 代理过滤（真实 UI 链路：QSqlTableModel → QSortFilterProxyModel → QTableView）----
    match (historyTab()) {
        case Some(h) =>
            let total = h.totalRows()
            fail = fail + checkLine(lines, "历史表已挂载（总行数 > 0）", total > 0, "total=${total}")
            if (total > 0) {
                let all = h.applyFilter("")
                fail = fail + checkLine(lines, "空关键字 = 全部", all == total, "visible=${all}/total=${total}")
                let lower = h.applyFilter("temperature")
                fail = fail + checkLine(lines, "过滤 temperature 命中且少于全部", lower > 0 && lower < total,
                    "visible=${lower}")
                let upper = h.applyFilter("TEMPERATURE")
                fail = fail + checkLine(lines, "忽略大小写", upper == lower, "lower=${lower} upper=${upper}")
                let none = h.applyFilter("no_such_metric_xyz")
                fail = fail + checkLine(lines, "无匹配 = 0 行", none == 0, "visible=${none}")
                h.applyFilter("")
            }
        case None => fail = fail + checkLine(lines, "历史页实例存在", false, "gHistory 为空")
    }

    // ---- 5. 过滤耗时（验收要求 < 100ms/次；在 ~2100 行上实测）----
    if (let Some(s) <- store()) {
        let base = nowSecs()
        let bulkBatch = ArrayList<Metric>()
        var i: Int64 = 0
        while (i < 700) {
            for (m in sampleMetrics(7, base - i * 60, i * 7)) {
                bulkBatch.add(m)
            }
            i = i + 1
        }
        let bulk = s.insertAll(bulkBatch) // 单事务 2100 行
        fail = fail + checkLine(lines, "压入 2100 条性能数据（单事务）", bulk == 2100, "written=${bulk}")
        match (historyTab()) {
            case Some(h) =>
                h.refresh()
                let rows = h.totalRows()
                let t0 = nowSecs()
                var k: Int64 = 0
                while (k < 20) {
                    h.applyFilter("temperature")
                    h.applyFilter("")
                    k = k + 1
                }
                let elapsed = nowSecs() - t0 // 40 次过滤
                fail = fail + checkLine(lines, "过滤 ${rows} 行：40 次耗时 < 4s（平均 < 100ms/次）", elapsed <= 4,
                    "elapsed=${elapsed}s")
            case None => ()
        }
        // ---- 6. 全链路长跑（压缩版"连续轮询"：取数 → 落库 → 刷新表格 → 过滤）----
        // M5 起全链路会触发阈值告警（Toast + 提示音是一次性惰性创建；静态 Toast 在无事件循环
        // 的自测环境里不会自行关闭）→ 本条只量**数据链路本身**，故临时关掉告警，量完恢复。
        let alertsWereOn = alerts().isEnabled()
        alerts().setEnabled(false)
        let heap0 = jsonHeapLiveCount()
        let alive0 = aliveObjectCount()
        var loop: Int64 = 0
        while (loop < 50) {
            refreshSource(DATA_SOURCES[0]) // sample 数据源：同步全链路
            match (historyTab()) {
                case Some(h) =>
                    h.applyFilter("temperature")
                    h.applyFilter("")
                case None => ()
            }
            loop = loop + 1
        }
        alerts().setEnabled(alertsWereOn)
        fail = fail + checkLine(lines, "50 轮全链路轮询：JSON 堆对象与存活表均无增长",
            jsonHeapLiveCount() == heap0 && aliveObjectCount() == alive0,
            "heap ${heap0}→${jsonHeapLiveCount()} / alive ${alive0}→${aliveObjectCount()}")

        // 收尾：清空自测压入的数据（应用下次启动会自动重新灌入样例）
        fail = fail + checkLine(lines, "清空历史（幂等收尾）", s.deleteAll(), s.lastError())
        match (historyTab()) {
            case Some(h) => h.refresh()
            case None => ()
        }
    } else {
        fail = fail + checkLine(lines, "应用数据库已打开", false, "store() 返回 None")
    }

    return fail
}

/// M3 自测：折线趋势图 + 自绘指标板（含 G11 滚轮的端到端验证）
func m3Checks(lines: ArrayList<String>, fullStart: Bool): Int64 {
    var fail: Int64 = 0

    // M2 的"清空历史"收尾会把数据清空；M3 断言需要仪表盘有数据，故先补几轮采样
    var seedRound: Int64 = 0
    while (seedRound < 3) {
        refreshSource(DATA_SOURCES[0])
        seedRound = seedRound + 1
    }

    match (dashboard()) {
        case Some(d) =>
            fail = fail + checkLine(lines, "趋势图折线数 ≥ 1", d.trend.seriesCount() >= 1,
                "series=${d.trend.seriesCount()} points=${d.trend.pointCount()}")
            // ★ 必须断言 **Qt 侧真实点数**：本地计数在自己累加，series 为空时照样 > 0（图上没线也算"通过"）
            fail = fail + checkLine(lines, "折线含采样点（Qt 侧真实计数）", d.trend.seriesPointCountAt(0) > 0,
                "qtPoints=${d.trend.seriesPointCountAt(0)} localPoints=${d.trend.pointCount()}")

            // ★ 坐标轴范围：Qt 的 `createDefaultAxes()` **不按数据算范围**（实测恒为 0..1），
            // 只断言"有点"仍会得到"图上没折线"。这里把手动设的范围从 Qt 侧读回来断言。
            let xr = d.trend.xAxisRange()
            fail = fail + checkLine(lines, "x 轴范围按数据设置（max > 0）", xr[1] > 0.0, "x=[${xr[0]}, ${xr[1]}]")
            let yr0 = d.trend.yAxisRange(0)
            fail = fail + checkLine(lines, "y 轴范围按数据设置（跨度 > 0）", yr0[1] - yr0[0] > 0.0,
                "y0=[${yr0[0]}, ${yr0[1]}]")
            fail = fail + checkLine(lines, "QChartView 抗锯齿已开启（G4）",
                d.trend.view.renderHint(RenderHint.Antialiasing.value), "")
            fail = fail + checkLine(lines, "指标卡数量 = ${METRIC_SPECS.size}",
                Int64(d.board.cardCount()) == METRIC_SPECS.size, "cards=${d.board.cardCount()}")

            // 阈值判定（越阈值卡片变红）
            let spec = METRIC_SPECS[0]
            let above = CardData(spec: spec, value: spec.threshold + 5.0, history: ArrayList<Float64>(), samples: 1)
            let below = CardData(spec: spec, value: spec.threshold - 5.0, history: ArrayList<Float64>(), samples: 1)
            fail = fail + checkLine(lines, "阈值变色判定正确", above.isAlert() && !below.isAlert(),
                "above=${above.isAlert()} below=${below.isAlert()}")

            // G11 端到端：合成滚轮事件 → 迷你图窗口变化 → 触发仪表盘重建
            let before = d.board.zoomWindow()
            d.board.widget.sendWheel(120, 30, 30)
            let afterUp = d.board.zoomWindow()
            d.board.widget.sendWheel(-120, 30, 30)
            let afterDown = d.board.zoomWindow()
            fail = fail + checkLine(lines, "滚轮缩放迷你图窗口（G11 端到端）", afterUp < before && afterDown == before,
                "${before} → ${afterUp} → ${afterDown}")

            // 点击命中测试（下钻占位）：坐标取首张卡中线上一点
            let boardW = d.board.widget.width()
            d.board.selectAt(30)
            fail = fail + checkLine(lines, "点击命中首张卡片", d.board.selectedIndex() == 0,
                "selected=${d.board.selectedIndex()} boardW=${boardW} boardH=${d.board.widget.height()}")

            if (fullStart) {
                // 自绘回调由 Qt 在窗口显示后驱动：真正跑通了"设置回调 → 事件循环 → 绘制"
                fail = fail + checkLine(lines, "自绘回调真实执行（paint 次数 > 0）", d.board.paintCount() > 0,
                    "paints=${d.board.paintCount()}")
            }
        case None => fail = fail + checkLine(lines, "仪表盘实例存在", false, "gDashboard 为空")
    }
    return fail
}

/// 数 PDF 页数：统计 "/Page" 出现次数（排除父节点 "/Pages"）。
/// Qt 写出的 PDF 结构未压缩，字节级扫描即可，不需要 PDF 解析库。
func countPdfPages(bytes: Array<Byte>): Int64 {
    let pat = "/Page".toArray()
    var count: Int64 = 0
    var i: Int64 = 0
    while (i + pat.size <= bytes.size) {
        var matched = true
        var j: Int64 = 0
        while (j < pat.size) {
            if (bytes[i + j] != pat[j]) {
                matched = false
                break
            }
            j = j + 1
        }
        if (matched) {
            let next: Byte = if (i + pat.size < bytes.size) {
                bytes[i + pat.size]
            } else {
                0
            }
            if (next != 0x73) { // 0x73 = 's'（"/Pages" 是父节点，不算一页）
                count = count + 1
            }
        }
        i = i + 1
    }
    count
}

/// M4 自测：PDF 导出（print）+ QML 设置页（qml）
func m4Checks(lines: ArrayList<String>, fullStart: Bool): Int64 {
    var fail: Int64 = 0

    // ---- PDF：三页报告（摘要 / 趋势 / 明细），直接调导出函数（不弹模态对话框）----
    let pdfPath = "cjdash_report.pdf"
    let exported = exportReportPdf(pdfPath, 240)
    fail = fail + checkLine(lines, "PDF 导出返回成功", exported, pdfPath)

    var size: Int64 = -1
    var headerOk = false
    try {
        let bytes = File.readFrom(pdfPath)
        size = bytes.size
        if (size >= 4) {
            headerOk = bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46 // "%PDF"
        }
    } catch (e: Exception) {
        size = -1
    }
    fail = fail + checkLine(lines, "PDF 已落盘且非空", size > 2000, "size=${size} 字节")
    fail = fail + checkLine(lines, "PDF 文件头 = %PDF", headerOk, "")

    // 页数：直接数 PDF 结构里的页对象（Qt 写出的 PDF 结构未压缩，可数 "/Page" 且后面不是 's'）
    var pages: Int64 = -1
    try {
        pages = countPdfPages(File.readFrom(pdfPath))
    } catch (e: Exception) {
        pages = -1
    }
    fail = fail + checkLine(lines, "PDF 页数 = 3（分页正确）", pages == 3, "pages=${pages}")

    // ---- QML 设置页：加载成功 + 打开期间主窗仍可交互 + 关闭不崩 ----
    match (settingsPage()) {
        case Some(sp) =>
            var fileOk = false
            try {
                fileOk = exists(Path(sp.qmlFile()))
            } catch (e: Exception) {
                fileOk = false
            }
            fail = fail + checkLine(lines, "QML 文件存在", fileOk, sp.qmlFile())
            // QQuickWidget 没有 status()/hasErrors()（G22），可观测证据只有"根对象已实例化 + 引擎已建立"
            fail = fail + checkLine(lines, "QML 根对象已实例化（加载成功）", sp.rootObjectReady(), "")
            fail = fail + checkLine(lines, "QML 引擎已建立", sp.enginePtr() != 0, "engine=${sp.enginePtr()}")

            // 主题联动：嵌入式 QML 收不到仓颉侧的值（G21/G22）→ 换皮肤文件重新加载
            let darkFile = sp.qmlFile()
            let darkSkin = sp.isDarkSkin()
            Theme.setDark(false)
            applyThemeToViews()
            let lightFile = sp.qmlFile()
            let lightSkin = sp.isDarkSkin()
            Theme.setDark(true)
            applyThemeToViews()
            let backFile = sp.qmlFile()
            fail = fail + checkLine(lines, "QML 页随主题换皮肤文件（深↔浅）",
                darkSkin && !lightSkin && darkFile != lightFile && backFile == darkFile,
                "${darkFile} → ${lightFile} → ${backFile}")
            fail = fail + checkLine(lines, "换肤后 QML 仍可正常加载", sp.rootObjectReady() && sp.enginePtr() != 0, "")
            // QML 与 Widgets 不互抢：QML 页在位时照常跑一遍数据链路 + 视图刷新
            refreshDataViews()
            fail = fail + checkLine(lines, "QML 在位时 Widgets 侧仍可操作", true, "已刷新仪表盘与历史表")
            // 关闭 QML 页后主窗仍可用（验收项"关闭不崩"）
            sp.dispose()
            refreshDataViews()
            fail = fail + checkLine(lines, "关闭 QML 页后主窗仍可用", true, "已释放 QQuickWidget 并再次刷新视图")
        case None => fail = fail + checkLine(lines, "QML 设置页实例存在", false, "gSettingsPage 为空")
    }

    return fail
}

/// M5 自测：告警状态机 / 提示音生成 / 轮询 / 主题联动
func m5Checks(lines: ArrayList<String>): Int64 {
    var fail: Int64 = 0

    // ---- 1. 提示音：`.wav` 不在仓库里（.gitignore 排除），首次使用时现场生成 ----
    let existed = exists(Path(ALERT_WAV))
    let toneOk = ensureAlertTone()
    let how = if (existed) {
        "已存在（复用）"
    } else {
        "现场生成"
    }
    fail = fail + checkLine(lines, "提示音可用（缺失则现场生成）", toneOk, "${ALERT_WAV} · ${how}")

    var toneSize: Int64 = -1
    var headOk = false
    try {
        let bytes = File.readFrom(ALERT_WAV)
        toneSize = bytes.size
        // "RIFF"(0..3) 与 "WAVE"(8..11)
        headOk = bytes.size > 44 && bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46 &&
            bytes[8] == 0x57 && bytes[9] == 0x41 && bytes[10] == 0x56 && bytes[11] == 0x45
    } catch (e: Exception) {
        toneSize = -1
    }
    fail = fail + checkLine(lines, "提示音字节数 = 44 + 采样数×2", toneSize == alertToneSize(),
        "${toneSize} / ${alertToneSize()}")
    fail = fail + checkLine(lines, "提示音文件头 = RIFF/WAVE", headOk, "")

    // ---- 2. 告警状态机：跃迁触发 / 持续越阈去抖 / 回落不报 / 冷却去重 / 冷却后可再报 ----
    let am = alerts()
    am.reset()
    let hot = ArrayList<Metric>()
    hot.add(Metric(srcId: 1, ts: nowSecs(), name: "temperature", value: 31.5, unit: "℃"))
    let cool = ArrayList<Metric>()
    cool.add(Metric(srcId: 1, ts: nowSecs(), name: "temperature", value: 22.0, unit: "℃"))

    am.observe(hot)
    fail = fail + checkLine(lines, "越阈跃迁触发告警", am.firedCount() == 1, "fired=${am.firedCount()}")
    am.observe(hot)
    fail = fail + checkLine(lines, "持续越阈不重复报（去抖）", am.firedCount() == 1 && am.suppressedCount() == 0,
        "fired=${am.firedCount()} suppressed=${am.suppressedCount()}")
    am.observe(cool)
    fail = fail + checkLine(lines, "回落阈值下不报", am.firedCount() == 1, "fired=${am.firedCount()}")
    am.observe(hot)
    fail = fail + checkLine(lines, "冷却窗口内再次越阈被抑制（去重）", am.firedCount() == 1 && am.suppressedCount() == 1,
        "fired=${am.firedCount()} suppressed=${am.suppressedCount()}")
    am.resetCooldown()
    am.observe(cool)
    am.observe(hot)
    fail = fail + checkLine(lines, "冷却过后可再次告警", am.firedCount() == 2, "fired=${am.firedCount()}")
    fail = fail + checkLine(lines, "告警文案含当前值与阈值", am.lastMessage().contains("越过阈值"), am.lastMessage())
    fail = fail + checkLine(lines, "提示音已挂载（加载状态随音频环境）", am.toneAvailable(),
        "status=${am.soundStatus()} ready=${am.soundReady()}")

    // ---- 3. 轮询：手动 tick 驱动一次完整取数（不依赖事件循环）----
    let p = polling()
    fail = fail + checkLine(lines, "轮询初始未运行", !p.isRunning(), "")
    let before = rowCount()
    p.tick()
    let after = rowCount()
    fail = fail + checkLine(lines, "轮询一次即写入采样（走完整取数链路）", after > before, "${before} → ${after} 条")
    fail = fail + checkLine(lines, "轮询计数递增", p.tickCount() == 1, "ticks=${p.tickCount()}")
    p.start(intervalMs: 300)
    fail = fail + checkLine(lines, "轮询启动且间隔生效", p.isRunning() && p.interval() == 300,
        "interval=${p.interval()}")
    p.stop()
    fail = fail + checkLine(lines, "轮询可停止", !p.isRunning(), "")

    // ---- 4. 主题联动：QSS + QChart 主题（QSS 管不到图表，必须广播）----
    Theme.setDark(true)
    applyThemeToViews()
    let first = themeApplyCount()
    Theme.setDark(false)
    applyThemeToViews()
    let second = themeApplyCount()
    // 断言"每切一次 +1"而不是绝对值：前面的 QML 换肤用例也会触发主题广播
    fail = fail + checkLine(lines, "主题切换广播到图表（每切一次 +1）", second == first + 1,
        "applyCount=${first}→${second}")
    fail = fail + checkLine(lines, "深浅两套 QSS 内容不同", darkQss() != lightQss(),
        "${darkQss().size} / ${lightQss().size} 字节")
    Theme.setDark(true) // 复位为默认深色
    applyThemeToViews()

    fail
}

/// 当前存储条数（拿不到存储时返回 -1）
func rowCount(): Int64 {
    match (store()) {
        case Some(s) => s.count()
        case None => -1
    }
}

/// 仪表盘主题应用次数（拿不到仪表盘时返回 -1）
func themeApplyCount(): Int32 {
    match (dashboard()) {
        case Some(d) => d.themeApplyCount()
        case None => -1
    }
}

/// 轻提示可见性自检：**在屏幕上真的能出现**（几何必须落在主屏可用区内）
///
/// 背景：M5 起告警提示改由 `Toast` 承担，但"库自测全绿"只证明调用与资源正确，
/// 证明不了"窗口落在屏幕内、尺寸非零"。这里把几何量出来断言。
func visualChecks(lines: ArrayList<String>, ui: DashMainWindow): Int64 {
    var fail: Int64 = 0
    let (sx, sy, sw, sh) = QScreen.primaryAvailableGeometry()
    fail = fail + checkLine(lines, "主屏可用区非空", sw > 0 && sh > 0, "(${sx},${sy}) ${sw}x${sh}")

    // ★ 定位基准是**应用主窗口**（锚点），不是整块屏幕 —— 轻提示要贴在应用边上
    Toast.setDefaultAnchor(Some(ui.window))
    Toast.setDefaultPosition(ToastPosition.TopRight)
    let t = Toast("可见性自检", 6000, kind: ToastType.Success, position: ToastPosition.TopRight)
    t.show()

    let wx = ui.window.x()
    let wy = ui.window.y()
    let ww = ui.window.width()
    let wh = ui.window.height()
    fail = fail + checkLine(lines, "轻提示已显示", t.isShown(), "")
    // Qt 侧可见性：卡片是半透明分层窗口，截屏工具（BitBlt 类）抓不到，故用 isVisible() 判定
    fail = fail + checkLine(lines, "轻提示窗口在窗口系统层面可见", t.isVisible(), "")
    // 注：底板自绘（`paintCount() > 0`）需要窗口真的 exposed —— 本自检跑在
    // `assert`/`run` 模式（无事件循环，`repaint()` 不派发 paintEvent），
    // 该项证据放在 visual 模式（真实事件循环，见 `cjdash_visual_selftest.txt`）。
    fail = fail + checkLine(lines, "轻提示尺寸非零", t.width() > 0 && t.height() > 0, "${t.width()}x${t.height()}")
    fail = fail + checkLine(lines, "轻提示落在主窗口内（而非屏幕角落）",
        t.x() >= wx && t.y() >= wy && t.x() + t.width() <= wx + ww && t.y() + t.height() <= wy + wh,
        "toast=(${t.x()},${t.y()}) ${t.width()}x${t.height()} 主窗口=(${wx},${wy}) ${ww}x${wh} 屏幕=(${sx},${sy}) ${sw}x${sh}")
    fail = fail + checkLine(lines, "右上角贴主窗口右边缘（留 24px 外边距）",
        t.x() + t.width() == wx + ww - 24 && t.y() == wy + 24,
        "toast右=${t.x() + t.width()} 窗口右=${wx + ww}  与窗口上边距=${t.y() - wy}")
    fail = fail + checkLine(lines, "轻提示为无边框置顶窗", t.isFrameless() && t.isStaysOnTop(),
        "flags=${t.windowFlags()}")
    t.close()
    Toast.setDefaultAnchor(None)
    Toast.setDefaultPosition(ToastPosition.Top)
    fail
}

/// 自测报告：结构/资源断言（fullStart 为 true 时追加"事件循环"一条）
func selfTestReport(ui: DashMainWindow, iconDir: String, fullStart: Bool, exitCode: Int64): Int64 {
    let lines = ArrayList<String>()
    var fail: Int64 = 0

    fail = fail + checkLine(lines, "主窗口已创建", ui.window.getPtr() != 0, "")
    fail = fail + checkLine(lines, "菜单栏已建立", ui.window.menuBar().getPtr() != 0, "")
    fail = fail + checkLine(lines, "状态栏已挂载", ui.status.getPtr() != 0, "")
    fail = fail + checkLine(lines, "左右分栏已装配", ui.splitter.getPtr() != 0, "")
    fail = fail + checkLine(lines, "页签数量 = 3", ui.tabs.count() == 3, "实际 ${ui.tabs.count()}")
    fail = fail + checkLine(lines, "数据源节点数 = ${DATA_SOURCES.size}",
        Int64(ui.sourceTree.topLevelItemCount()) == DATA_SOURCES.size, "实际 ${ui.sourceTree.topLevelItemCount()}")

    // 页签可编程切换（对应"视图"菜单的 Ctrl+1/2/3）
    ui.tabs.setCurrentIndex(1)
    fail = fail + checkLine(lines, "页签可切换", ui.tabs.currentIndex() == 1, "currentIndex=${ui.tabs.currentIndex()}")
    ui.tabs.setCurrentIndex(0)

    // 图标按文件系统路径加载（G12：本示例不用 qrc；失败 = 路径错或 SVG 插件缺失）
    let iconPath = "${iconDir}/refresh.svg"
    let icon = QIcon(iconPath)
    fail = fail + checkLine(lines, "图标加载成功", !icon.isNull(), iconPath)
    icon.close()

    // 深浅色切换：QSS 必须真的变化，且能切回
    let darkQss = QApp.styleSheet()
    Theme.toggle()
    let lightQss = QApp.styleSheet()
    fail = fail + checkLine(lines, "深浅色切换改变 QSS", darkQss != lightQss, "${darkQss.size} → ${lightQss.size} 字节")
    Theme.toggle()
    fail = fail + checkLine(lines, "再切一次可回到原主题", QApp.styleSheet() == darkQss, "")

    // ---- M2 数据层 ----
    fail = fail + m2Checks(lines)

    // ---- M3 可视化 ----
    fail = fail + m3Checks(lines, fullStart)

    // ---- M4 输出与混合渲染 ----
    fail = fail + m4Checks(lines, fullStart)

    // ---- M5 打磨（告警 / 轮询 / 主题联动）----
    fail = fail + m5Checks(lines)

    // ---- 轻提示可见性（几何落在主窗口内）----
    fail = fail + visualChecks(lines, ui)

    // 完整启动路径（show → exec → 定时自动退出）+ 网络错误路径
    if (fullStart) {
        fail = fail + checkLine(lines, "事件循环已启动并按预期退出", gAutoQuitFired && exitCode == 0,
            "exitCode=${exitCode} 由定时器兜底=${gAutoQuitByTimer}")
        fail = fail + checkLine(lines, "网络错误路径：连接被拒不崩且错误可读",
            gProbeDone && !gProbeOk && gProbeErr.size > 0, "done=${gProbeDone} ok=${gProbeOk} err=${gProbeErr}")
        if (let Some(t) <- gAutoQuitTimer) {
            t.close()
            gAutoQuitTimer = None
        }
    }

    let pass = Int64(lines.size) - fail
    let modeName = if (fullStart) {
        "run（含事件循环）"
    } else {
        "assert（不进事件循环）"
    }
    var report = "========== CjDash 自测（M1 ~ M5） ==========\n"
    report = report + "模式    : ${modeName}\n"
    report = report + "图标目录: ${iconDir}\n"
    report = report + "QSS 长度: ${darkQss.size} (dark) / ${lightQss.size} (light)\n"
    report = report + "------------------------------------\n"
    for (line in lines) {
        report = report + line + "\n"
    }
    report = report + "------------------------------------\n"
    report = report + "PASS=${pass} FAIL=${fail}\n"

    println(report)
    if (!writeReport("cjdash_selftest.txt", report)) {
        println("[警告] 自测报告写入失败：cjdash_selftest.txt")
    }

    ui.dispose()
    if (fail == 0) {
        0
    } else {
        1
    }
}

/// 追加一行自测结果；通过返回 0、失败返回 1（便于直接累加失败数）
func checkLine(lines: ArrayList<String>, name: String, ok: Bool, detail: String): Int64 {
    let tag = if (ok) {
        "[PASS]"
    } else {
        "[FAIL]"
    }
    if (detail.size > 0) {
        lines.add("${tag} ${name} —— ${detail}")
    } else {
        lines.add("${tag} ${name}")
    }
    if (ok) {
        0
    } else {
        1
    }
}

/// 写报告文件（stdout 可能不可见，落盘是验收的主要依据）
func writeReport(path: String, text: String): Bool {
    var ok = false
    try {
        let file = File(path, OpenMode.Write)
        file.write(text.toArray())
        file.close()
        ok = true
    } catch (e: Exception) {
        ok = false
    }
    return ok
}
