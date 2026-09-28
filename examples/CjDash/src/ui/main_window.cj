package CjDash.ui

import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.menu.*
import cjqt6.richwidgets.*
import cjqt6.views.*
import cjqt6.widgets.*
import CjDash.app.*
import CjDash.data.*
import CjDash.qml.*
import CjDash.report.*

// ============================================================
// M1/M2：主窗口装配（菜单 + 左右分栏 + 页签 + 状态栏 + 数据源面板）
// ------------------------------------------------------------
// 两条仓颉约束决定了本文件的组织方式：
//   1) 菜单/按钮回调是 VoidCallback（CFunc **不能捕获局部变量**），所以控件引用放在
//      模块级变量里、由顶层回调函数访问（与库内示例 signal_smoke / CjMonitor 一致）；
//   2) 顶层声明**按顺序可见（无提升）**，被类引用的回调与工具函数必须写在类之前。
//
// 数据源清单在 `CjDash.data`（`DATA_SOURCES`），M2 起由它驱动取数。
// ============================================================

// ---- 模块级状态（供 CFunc 回调访问）----
var gTabs: ?QTabWidget = None
var gTree: ?QTreeWidget = None
var gStatus: ?QStatusBar = None
var gThemeAction: ?QAction = None
var gPollingAction: ?QAction = None
/// 主窗口关闭钩子的注册 id（退出时断开，清理闭包注册）
var gCloseHookId: Int64 = 0

/// 主窗口关闭钩子是否已注册（自测断言用）
public func closeHookRegistered(): Bool {
    gCloseHookId != 0
}

/// 主窗口被关闭时收尾：停轮询 → 清提示 → 退出事件循环。
///
/// 必要性：轻提示是独立的顶层窗口，若它此刻还在屏幕上，Qt 的"最后一个窗口关闭即退出"
/// 不会触发，于是**关掉主窗口后进程仍活着、自动刷新继续在后台跑**（表现为要关控制台才结束）。
/// 轻提示侧已用 `WA_QuitOnClose=false` 从根上解决，这里再加一道显式收尾兜底。
let onWindowClose: () -> Unit = {
    =>
        polling().stop()
        Toast.clear()
        QApp.quit()
}
/// 当前选中的数据源 id（树节点把 id 存在 item data 里）
var gSelectedSourceId: Int64 = 1

// ============================================================
// 工具函数（回调与主窗口共用）
// ============================================================

/// 更新状态栏
public func setStatusMessage(text: String): Unit {
    if (let Some(sb) <- gStatus) {
        sb.showMessage(text)
    }
}

/// 切换页签并回报状态
public func switchTab(index: Int32, name: String): Unit {
    if (let Some(t) <- gTabs) {
        t.setCurrentIndex(index)
    }
    setStatusMessage("当前页面：${name}")
}

/// 占位页：标题 + 说明（M2~M4 各自替换为真实内容）
func buildPlaceholderPage(title: String, hint: String): QWidget {
    let page = QWidget()
    let titleLabel = QLabel()
    titleLabel.setText(title)
    titleLabel.setAlignment(Alignment.Center.value)
    let hintLabel = QLabel()
    hintLabel.setText(hint)
    hintLabel.setAlignment(Alignment.Center.value)

    let layout = QVBoxLayout()
    layout.addWidget(titleLabel.getPtr())
    layout.addWidget(hintLabel.getPtr())
    page.setLayout(layout.getPtr())
    page
}

// ============================================================
// 数据源与取数（M2）
// ============================================================

/// 按 id 找数据源；找不到回退第一个
func findSource(id: Int64): DataSource {
    for (s in DATA_SOURCES) {
        if (s.id == id) {
            return s
        }
    }
    DATA_SOURCES[0]
}

/// 刷新历史表（模型重新 select）
public func refreshHistoryTable(): Unit {
    if (let Some(h) <- historyTab()) {
        h.refresh()
    }
}

/// 刷新全部数据视图（历史表 + 仪表盘）——数据变更后统一走这个入口
public func refreshDataViews(): Unit {
    refreshHistoryTable()
    refreshDashboard()
}

/// 首次运行（库为空）时灌入若干历史样例，避免冷启动一片空白；返回灌入条数
public func seedIfEmpty(): Int64 {
    if (let Some(s) <- store()) {
        if (s.count() > 0) {
            return 0
        }
        let base = nowSecs()
        var i: Int64 = 0
        var written: Int64 = 0
        while (i < 12) {
            written = written + s.insertAll(sampleMetrics(1, base - i * 60, i * 7 + 3))
            i = i + 1
        }
        appendLog("首次运行：灌入 ${written} 条样例采样")
        return written
    }
    0
}

/// 取数：`sample` 数据源本地合成；`http` 数据源异步拉取；结果一律落库并刷新表格
public func refreshSource(src: DataSource): Unit {
    if (src.kind == "sample") {
        // 先取种子再传参：避免依赖实参求值顺序（G.EXP.04：带副作用的参数不应与其它实参混排）
        let seed = nextSampleSeed()
        let metrics = sampleMetrics(src.id, nowSecs(), seed)
        let written = persistMetrics(metrics)
        refreshDataViews()
        let fired = alerts().observe(metrics) // M5：阈值跃迁告警（去抖 + 冷却去重）
        appendLog("样例数据：解析 ${metrics.size} 条，写入 ${written} 条（${src.name}）")
        if (fired > 0) {
            setStatusMessage("已写入 ${written} 条采样（${src.name}）· 触发 ${fired} 条告警")
        } else {
            setStatusMessage("已写入 ${written} 条样例采样（${src.name}）")
        }
        return
    }
    setStatusMessage("正在拉取 ${src.url} …")
    fetcher().get(src.url) {
        ok: Bool, body: String, err: String => if (!ok) {
            appendLog("请求失败：${err}")
            setStatusMessage("拉取失败：${err}（可再次点刷新重试）")
        } else {
            let metrics = parseMetrics(body, src.id, nowSecs())
            let written = persistMetrics(metrics)
            refreshDataViews()
            let fired = alerts().observe(metrics) // M5：http 路径同样过告警
            appendLog("拉取成功：解析 ${metrics.size} 条，写入 ${written} 条")
            if (fired > 0) {
                setStatusMessage("拉取成功：写入 ${written} 条 · 触发 ${fired} 条告警")
            } else {
                setStatusMessage("拉取成功：解析 ${metrics.size} 条，写入 ${written} 条")
            }
        }
    }
}

// ============================================================
// 回调（顶层 CFunc：不能捕获局部变量，故只经模块级变量访问控件）
// ============================================================

let onQuit: VoidCallback = {
    =>
        setStatusMessage("正在退出…")
        QApp.quit()
}
let onRefresh: VoidCallback = {
    => refreshSource(findSource(gSelectedSourceId))
}
/// 导出 PDF（M4）：三页报告 —— 摘要 / 趋势 / 明细
/// 说明：为便于自动化验收，导出到工作目录下的固定文件名，而不是弹 QFileDialog（模态框会阻塞自测）
let onExportPdf: VoidCallback = {
    =>
        let path = "cjdash_report.pdf"
        if (exportReportPdf(path, 240)) {
            appendLog("已导出 PDF 报告：${path}")
            setStatusMessage("已导出 PDF 报告：${path}")
        } else {
            setStatusMessage("导出 PDF 失败：${path}（详见运行日志）")
        }
}
let onClearHistory: VoidCallback = {
    => if (let Some(s) <- store()) {
        if (s.deleteAll()) {
            refreshDataViews()
            appendLog("已清空历史采样")
            setStatusMessage("已清空历史采样")
        } else {
            setStatusMessage("清空失败：${s.lastError()}")
        }
    } else {
        setStatusMessage("清空失败：数据库未打开")
    }
}
let onAbout: VoidCallback = {
    => setStatusMessage("CjDash 0.1.0 —— CJQT6 能力缺口验证示例（M1 骨架与主题 + M2 数据层）")
}
let onToggleTheme: VoidCallback = {
    =>
        let dark = Theme.toggle()
        if (let Some(a) <- gThemeAction) {
            a.setChecked(dark)
        }
        // M5 主题联动：QSS 已生效（Theme.apply），再广播给自绘与图表（QSS 管不到它们）
        applyThemeToViews()
        let name = if (dark) {
            "深色"
        } else {
            "浅色"
        }
        setStatusMessage("已切换到${name}主题（指标卡 / 折线 / 表格 / 状态栏同步）")
}

/// 自动刷新开关（M5）：每 2 秒刷新当前选中的数据源
let onTogglePolling: VoidCallback = {
    =>
        let p = polling()
        if (p.isRunning()) {
            p.stop()
            if (let Some(a) <- gPollingAction) {
                a.setChecked(false)
            }
            setStatusMessage("已停止自动刷新（累计 ${p.tickCount()} 次）")
        } else {
            p.start(intervalMs: 2000)
            if (let Some(a) <- gPollingAction) {
                a.setChecked(true)
            }
            setStatusMessage("已开启自动刷新（每 2 秒刷新当前数据源）")
        }
}
let onShowDashboard: VoidCallback = {
    =>
        switchTab(0, "仪表盘")
        refreshDataViews()
}
let onShowHistory: VoidCallback = {
    =>
        switchTab(1, "历史")
        refreshHistoryTable()
}
let onShowSettings: VoidCallback = {
    => switchTab(2, "设置")
}

/// 树节点点击：切换当前数据源（id 存在 item data 里）
let onSourceClicked: CFunc<(Int64) -> Unit> = {
    itemPtr: Int64 => if (let Some(tree) <- gTree) {
        if (let Some(item) <- tree.currentItem()) {
            gSelectedSourceId = item.getData(0)
            setStatusMessage("当前数据源：${item.text(0)}（点“刷新”取数）")
        }
    }
}

// ============================================================
// 主窗口
// ============================================================

/// 主窗口装配结果：持有 M1 的全部 Qt 对象，退出时统一释放
public class DashMainWindow {
    public let window: QMainWindow
    public let splitter: QSplitter
    public let sourceTree: QTreeWidget
    public let tabs: QTabWidget
    public let status: QStatusBar
    /// 图标目录（绝对路径；G12：本例不用 .qrc，图标走文件系统路径）
    public let iconDir: String

    private let refreshBtn: QPushButton
    private var disposed: Bool = false

    /// iconDir / qmlDir 都是**绝对路径**（运行时资源不走 .qrc，见 G12）
    public init(iconDir: String, qmlDir: String) {
        this.iconDir = iconDir

        // ---- 主窗口 ----
        this.window = QMainWindow()
        window.setWindowTitle("CjDash —— 本地数据仪表盘（M2 数据层）")
        window.resize(1200, 760)

        // ---- 左侧：数据源面板（刷新按钮 + 树）----
        this.sourceTree = QTreeWidget()
        sourceTree.setColumnCount(1)
        sourceTree.setHeaderLabel(0, "数据源") // ★ 两个参数

        // 数据源 id 存进节点 data（QTreeWidgetItem 没有 indexOf 之类的接口）
        for (src in DATA_SOURCES) {
            let item = sourceTree.addTopLevelItem(src.name)
            item.setData(0, src.id)
        }
        sourceTree.setOnItemClicked(onSourceClicked)

        this.refreshBtn = QPushButton()
        refreshBtn.setText("刷新")
        refreshBtn.setIcon("${iconDir}/refresh.svg") // 图标按文件系统路径加载
        refreshBtn.setOnClick(onRefresh)

        let leftPanel = QWidget()
        let leftLayout = QVBoxLayout()
        leftLayout.addWidget(refreshBtn.getPtr())
        leftLayout.addWidget(sourceTree.getPtr())
        leftPanel.setLayout(leftLayout.getPtr())

        // ---- 右侧：页签（M2：历史页为真实实现；仪表盘 / 设置待 M3 / M4）----
        // 先确保数据库已打开并建表（模型要挂在同一连接上）
        let seeded = seedIfEmpty()
        this.tabs = QTabWidget()
        let dash = DashboardTab()
        tabs.addTab(dash.page, "仪表盘")
        let history = HistoryTab(DB_CONN)
        tabs.addTab(history.page, "历史")
        let settings = SettingsPage(qmlDir) // M4：QML 页面嵌进 Widgets 页签
        tabs.addTab(settings.widget, "设置")

        // ---- 左右分栏 ----
        this.splitter = QSplitter.createHorizontal(0) // 无无参构造，只能走静态工厂
        splitter.addWidget(leftPanel.getPtr())
        splitter.addWidget(tabs.getPtr())
        splitter.setStretchFactor(0, 1)
        splitter.setStretchFactor(1, 4)
        splitter.setSizes([260, 940])
        window.setCentralWidget(splitter)

        // ---- 状态栏 ----
        this.status = QStatusBar()
        window.setStatusBar(status)
        let seedNote = if (seeded > 0) {
            "，首次灌入 ${seeded} 条样例"
        } else {
            ""
        }
        status.showMessage("就绪 · M2 数据层（${history.totalRows()} 条采样${seedNote}）")

        // ---- 菜单 ----
        buildMenus()

        // ---- 轻提示：位置基准 = 主窗口（不是整块屏幕）；关窗即收尾 ----
        Toast.setDefaultAnchor(Some(window))
        gCloseHookId = window.setOnCloseCapture(onWindowClose)
        polling().attachWindow(window) // 宿主销毁后轮询自行停表（见 PollingService.tick）

        // 发布到模块级引用，供 CFunc 回调使用
        gTabs = tabs
        gTree = sourceTree
        gStatus = status
    }

    public func show(): Unit {
        window.show()
    }

    /// 释放全部 M1 对象（页签页与布局由 Qt 父子关系带走，这里只释放有句柄的部分）
    public func dispose(): Unit {
        if (disposed) {
            return
        }
        gTabs = None
        gTree = None
        gStatus = None
        gThemeAction = None
        gPollingAction = None
        // 轻提示：断开锚点与关闭钩子，避免悬垂回调；并清掉可能还开着的提示窗
        Toast.setDefaultAnchor(None)
        if (gCloseHookId != 0) {
            window.disconnectClose(gCloseHookId)
            gCloseHookId = 0
        }
        Toast.clear()
        // M5：先停轮询（否则定时器会在控件释放后仍触发）、再释放告警（提示音 + Toast 状态）
        polling().dispose()
        alerts().dispose()
        // 释放顺序（G13）：view → proxy → source model → db
        if (let Some(d) <- dashboard()) {
            d.dispose() // 趋势图 view + 自绘宿主
        }
        if (let Some(sp) <- settingsPage()) {
            sp.dispose() // QML 页面（QQuickWidget）
        }
        if (let Some(h) <- historyTab()) {
            h.dispose()
        }
        tabs.close()
        sourceTree.close()
        refreshBtn.close()
        status.close()
        splitter.close()
        window.close()
        disposeAppState() // 网络 → 数据库
        disposed = true
    }

    // ============================================================
    // 菜单：文件 / 视图 / 帮助
    // ============================================================

    private func buildMenus(): Unit {
        let menuBar = window.menuBar()

        // ---- 文件 ----
        let mFile = menuBar.addMenu("文件(&F)")
        let actRefresh = QAction("刷新数据源")
        actRefresh.setShortcut("Ctrl+R")
        actRefresh.setOnTriggered(onRefresh)
        mFile.addActionPtr(actRefresh.getPtr()) // ★ 收指针用 addActionPtr

        let actPoll = QAction("自动刷新（2 秒）")
        actPoll.setCheckable(true)
        actPoll.setChecked(polling().isRunning())
        actPoll.setOnTriggered(onTogglePolling)
        mFile.addActionPtr(actPoll.getPtr())
        gPollingAction = actPoll

        mFile.addSeparator()
        let actExport = QAction("导出 PDF…")
        actExport.setShortcut("Ctrl+P")
        actExport.setOnTriggered(onExportPdf)
        mFile.addActionPtr(actExport.getPtr())

        let actClear = QAction("清空历史")
        actClear.setOnTriggered(onClearHistory)
        mFile.addActionPtr(actClear.getPtr())

        mFile.addSeparator()
        let actQuit = QAction("退出")
        actQuit.setShortcut("Ctrl+Q")
        actQuit.setOnTriggered(onQuit)
        mFile.addActionPtr(actQuit.getPtr())

        // ---- 视图 ----
        let mView = menuBar.addMenu("视图(&V)")
        let actTheme = QAction("深色主题")
        actTheme.setCheckable(true)
        actTheme.setChecked(Theme.isDark())
        actTheme.setOnTriggered(onToggleTheme)
        mView.addActionPtr(actTheme.getPtr())
        gThemeAction = actTheme

        mView.addSeparator()
        let actDash = QAction("仪表盘")
        actDash.setShortcut("Ctrl+1")
        actDash.setOnTriggered(onShowDashboard)
        mView.addActionPtr(actDash.getPtr())

        let actHistory = QAction("历史")
        actHistory.setShortcut("Ctrl+2")
        actHistory.setOnTriggered(onShowHistory)
        mView.addActionPtr(actHistory.getPtr())

        let actSettings = QAction("设置")
        actSettings.setShortcut("Ctrl+3")
        actSettings.setOnTriggered(onShowSettings)
        mView.addActionPtr(actSettings.getPtr())

        // ---- 帮助 ----
        let mHelp = menuBar.addMenu("帮助(&H)")
        let actAbout = QAction("关于 CjDash")
        actAbout.setOnTriggered(onAbout)
        mHelp.addActionPtr(actAbout.getPtr())
    }
}
