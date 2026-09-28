---
name: cjqt6
description: "CJQT6 —— 仓颉(Cangjie)语言的 Qt6 封装库。当用户需要用仓颉开发 Qt6 GUI 应用、使用 cjqt6.* 包（控件/布局/信号槽/绘图/对话框/多媒体/网络/SQL）、构建 FFI 桥接库(cjqt6_bridge)、或处理 Qt 对象内存管理时，应使用此 Skill。"
---

# CJQT6 仓颉 Qt6 封装库 Skill

## 1. 库定位与何时使用

CJQT6 通过 FFI 桥接技术，把 Qt6 的 C++ API 封装成仓颉原生 API 风格（`cjqt6.*` 包），让仓颉开发者像 PyQt/PySide 一样写 GUI。

**触发场景**：
- 用仓颉写桌面 GUI（窗口、按钮、输入、布局、菜单、对话框）
- 使用 `cjqt6.core` / `cjqt6.widgets` / `cjqt6.gui` 等任一子包
- 连接 Qt 信号槽（按钮点击、文本变化、值变化等回调）
- 构建/部署 `cjqt6_bridge` 原生桥接库、解决 `cjpm build` 链接错误
- 排查 Qt 对象内存泄漏 / 悬垂指针 / 终结器崩溃

**当前版本**：1.9.0（2026-08-31）
**远程仓库（权威源）**：`https://gitcode.com/Cangjie-TPC/CJQT6.git`（主页 `https://gitcode.com/Cangjie-TPC/CJQT6`，Issue 反馈同页）
**本机克隆路径**（因机器而异，下文用 `<仓库根>` 指代）：`C:\CodeTools\cangjie_git\CJQT6`
**源码根**：`<仓库根>/src`
**API 文档**：`<仓库根>/docs/api/`（01_core.md ~ 20_charts.md + INDEX.md + README.md，已覆盖全部公开类 100%）

---

## 2. 模块地图（import 什么）

所有类型都在 `cjqt6` 根包下分模块。代码里用 `import cjqt6.<module>.*`：

| 模块 | 包名 | 主要内容 |
|------|------|---------|
| 核心 | `cjqt6.core` | `QApplication`/`QApp`（含全局 QSS `setStyleSheet`/`QLocale`）、`QWidget`、`QUiLoader`（加载 Qt Designer .ui）、`QTimer`、`QThread`/`QThreadPool`、`QSettings`、`QShortcut`、`QPropertyAnimation`、`QUndoStack`、`QJsonValue/Object/Array/Document`、`QItemSelectionModel`、`QFileSystemWatcher`、`QStandardPaths`、`QDesktopServices`、`QClipboard`、`QScreen`、`QProcess`、`QMimeData`/`QDrag`、`SignalEmitter`、`UiPoster`（UI 线程投递）、对象存活表 `trackObject`/`untrackObject`/`isObjectAlive`、`freeBridgeString`、信号常量与回调类型、`QtResource` 接口、异常类 |
| 控件 | `cjqt6.widgets` | `QLabel`、`QPushButton`、`QLineEdit`、`QTextEdit`、`QCheckBox`、`QRadioButton`、`QComboBox`、`QSlider`、`QSpinBox`、`QProgressBar`、`QGroupBox`/`QTabWidget`/`QScrollArea`/`QSplitter`、`QDockWidget`、`QMdiArea`、`QSystemTrayIcon`、`QGraphicsView`/`QGraphicsItem` 系列、日期/时间控件等（39 个文件） |
| 图形/布局 | `cjqt6.gui` | `QVBoxLayout`/`QHBoxLayout`/`QGridLayout`/`QFormLayout`、`Alignment`/`Orientation`/`Margins`、`QCursor`、`QPalette`、`QIcon`、`QFontMetrics`/`QFontInfo`、`QStyleHelper`、`QSyntaxHighlighter`、`QTextDocument`/`QTextCursor` |
| 对话框 | `cjqt6.dialogs` | `QMessageBox`、`QFileDialog`、`QInputDialog`、`QColorDialog`、`QFontDialog`、`QProgressDialog`、`QWizard`/`QWizardPage`、`QErrorMessage` |
| 菜单 | `cjqt6.menu` | `QMainWindow`、`QMenu`/`QMenuBar`、`QToolBar`、`QStatusBar`、`QAction` |
| 绘图 | `cjqt6.paint` | `QPainter`、`QPen`、`QBrush`、`QColor`、`QFont`、`QTransform`、`QPainterPath`、`QPixmap`/`QImage`、渐变、`QFontDatabase` |
| QML | `cjqt6.qml` | `QQmlApplicationEngine`、`QQuickView`/`QQuickWidget`/`QQuickItem` |
| 多媒体 | `cjqt6.multimedia` | `QMediaPlayer`、`QAudioOutput`、`QSoundEffect`、`QCamera`、`QImageCapture`、`QVideoWidget` |
| 网络 | `cjqt6.network` | `QTcpSocket`、`QTcpServer`、`QUdpSocket`、`QHostAddress`、`QNetworkAccessManager`/`QNetworkRequest`/`QNetworkReply`、`QSslSocket`、`QLocalServer`、`QNetworkProxy` |
| 数据库 | `cjqt6.sql` | `QSqlDatabase`、`QSqlQuery`、`QSqlTableModel` |
| 视图 | `cjqt6.views` | `QListView`/`QTableView`/`QTreeView`/`QTableWidget`/`QTreeWidget`/`QListWidget`、`QAbstractItemModel`、`QStandardItemModel`、`QSortFilterProxyModel`、`QFileSystemModel`、`QHeaderView` |
| 打印 | `cjqt6.print` | `QPrinter`、`QPrintDialog`/`QPrintPreviewDialog` |
| 资源 | `cjqt6.resource` | 资源容器、作用域管理器（RAII 辅助）、`ResourceUtils` |
| 图表 | `cjqt6.charts` | `QChart`/`QChartView`、折线/柱状/饼图/散点/面积/样条/百分比/堆叠/箱线/蜡烛图等系列、坐标轴（`QValueAxis`/`QBarCategoryAxis`/`QCategoryAxis`/`QDateTimeAxis`/`QLogValueAxis`）、`QLegend` |
| 富控件 | `cjqt6.richwidgets` | 现代化复合控件（20 个文件）：`Avatar`/`Badge`/`Cascader`/`Countdown`/`DateRangePicker`/`Descriptions`/`Empty`/`Form`/`GroupCard`/`Pagination`/`Rate`/`SearchBox`/`Skeleton`/`Statistic`/`Steps`/`Switch`/`Tag`/`Timeline`/`Toast`/`Transfer` |

> 最小示例里通常 import：`cjqt6.core.*`、`cjqt6.widgets.*`、`cjqt6.gui.*`。

---

## 3. 核心设计模式（必读）

### 3.1 封装结构
每个 Qt 对象封装成一个仓颉 class，**持有原生指针 `ptr: Int64`**，对外方法内部 `unsafe` 调用 `foreign func`：
```
public class QLabel <: QtResource {
    private var ptr: Int64 = 0
    private var closed: Bool = false
    public init() { unsafe { ptr = qLabelCreate(); if (ptr == 0) { throw CreateFailedException(...) } } }
    public func setText(text: String): Unit { checkValid(); unsafe { let c = LibC.mallocCString(text); qLabelSetText(ptr, c); LibC.free(c) } }
    public func getPtr(): Int64 { ptr }
}
```
- 取原生指针用 `getPtr(): Int64`（布局/父子关系需要传指针）。
- 构造失败会抛 `CreateFailedException`。

### 3.2 应用生命周期
```
import cjqt6.core.*
import cjqt6.widgets.*
import cjqt6.gui.*

main(): Int32 {
    let app = QApplication()          // 必须最先创建
    let window = QWidget()
    window.setTitle("Hello CJQT6")
    window.resize(400, 300)
    let label = QLabel()
    label.setText("欢迎使用 CJQT6!")
    label.setAlignment(Alignment.Center.value)   // 注意：传 Int32 值
    window.show()
    app.exec()                         // 进入事件循环，阻塞
    0
}
```
- `QApplication` 必须在任何 widget 之前创建。
- 关闭窗口后 `app.exec()` 返回；调用 `QApp.quit()` 可主动退出。

### 3.3 布局（关键约定）
布局类在 `cjqt6.gui`，**`addWidget` / `addLayout` 接收的是原生指针 `Int64`，不是对象本身**：
```
let vbox = QVBoxLayout()
vbox.setSpacing(8)
vbox.setMargin(15)
vbox.addWidget(label.getPtr())         // 传指针！
let hbox = QHBoxLayout()
hbox.addWidget(btn1.getPtr())
vbox.addLayout(hbox.getPtr())          // 嵌套布局也要传指针
window.setLayout(vbox.getPtr())        // QWidget.setLayout(layoutPtr: Int64)
```
- `QGridLayout`：`addWidget(ptr, row, col)` / `addWidget(ptr, row, col, rowSpan, colSpan)`。
- `addStretch()` 占位；`addWidget(ptr, stretch: Int32)` 可设伸缩因子。

### 3.4 对齐方式
对齐在 `cjqt6.gui` 定义为 `Alignment` 结构体（可组合位标志），`setAlignment` 参数类型是 `Int32`，因此要传 `.value`：
```
label.setAlignment(Alignment.Center.value)              // 居中
label.setAlignment((Alignment.Left | Alignment.VCenter).value)  // 组合，用 | 运算符
```
可用常量：`Alignment.Left/Right/HCenter/Top/Bottom/VCenter/Center/TopLeft/...`。

### 3.5 信号与槽（事件回调）
回调类型别名在 `cjqt6.core.signal` 定义为 `CFunc<...>`：
`VoidCallback`(`() -> Unit`)、`Int32Callback`(`(Int32) -> Unit`)、`Int64Callback`、`Float64Callback`、`CStringCallback`(`(CString) -> Unit`)、`Int32Int32Callback`、`Int64Int32Callback`、`BoolCallback`、`CStringInt32Callback`、`Int32BoolCallback`。

**连接模式**：把回调定义成顶层 `let` 绑定（CFunc 不适合捕获复杂环境，建议通过全局 `?T` 变量访问控件状态），再传给 `setOnXxx`：
```
import cjqt6.core.*

var infoLabel: ?QLabel = None

let onButtonClick: VoidCallback = { =>
    if (let Some(l) <- infoLabel) { l.setText("被点击了") }
}
let onTextChanged: CStringCallback = { text: CString =>
    if (let Some(l) <- infoLabel) { l.setText("输入: ${text.toString()}") }
}
let onSliderChanged: Int32Callback = { value: Int32 =>
    if (let Some(l) <- infoLabel) { l.setText("值: ${value}") }
}

main(): Int32 {
    ...
    let btn = QPushButton()
    btn.setText("点我")
    btn.setOnClick(onButtonClick)         // 连接 clicked
    let edit = QLineEdit()
    edit.setOnTextChanged(onTextChanged)  // 连接 textChanged
    let slider = QSlider()
    slider.setOnValueChanged(onSliderChanged)
    0
}
```
各控件常用连接方法（源文件已确认）：
- `QPushButton`：`setOnClick(VoidCallback)` / `disconnectClick()`；可勾选：`setOnClickedChecked(Int32Callback)`、`setOnClickChecked(Int32Callback)`
- `QLineEdit`：`setOnTextChanged(CStringCallback)`、`setOnEditingFinished(VoidCallback)`
- `QSpinBox`：`setOnValueChanged(Int32Callback)`；`QDoubleSpinBox` 用 `Float64Callback`
- `QSlider`：`setOnValueChanged(Int32Callback)`、`setOnSliderMoved(Int32Callback)`
- `QCheckBox`：`setOnStateChanged(Int32Callback)`（state：0=未选，1=半选，2=选中）
- `QRadioButton`：`setOnToggled(Int32Callback)`（checked=1）
- `QComboBox`：`setOnCurrentIndexChanged(Int32Callback)`、`setOnCurrentTextChanged(CStringCallback)`
- `QTimer`(core/timer.cj)：`setOnTimeout(VoidCallback)`
- `QThread`/`QProcess`：`setOnFinished(...)`；`QProcess` 还有 `setOnErrorOccurred(Int32Callback)`
- 视图类（views）：`QListWidget.setOnItemClicked(CFunc<(Int32) -> Unit>)`（传行号）；`QTableWidget`/`QTreeWidget` 的 `setOnItemClicked` 传 `CFunc<(Int64) -> Unit>`（传 item 指针）、`setOnCellChanged(CFunc<(Int32, Int32) -> Unit>)` 等
- 信号常量字符串：`SIGNAL_CLICKED`/`SIGNAL_TEXT_CHANGED`/`SIGNAL_VALUE_CHANGED`/`SIGNAL_TIMEOUT` 等（多数场景直接用上面的 `setOnXxx` 方法即可）

> **`SignalConnection`**（`core/signal.cj`）：部分 `setOnXxx` 方法返回 `SignalConnection` 对象，可调用 `.disconnect()` 手动断开（如 `setOnClickCapture`、`setOnClickedChecked`、`setOnDouble`、`setOnInt` 等带 capture/命名连接的场景）。

> 注意 `CString` 回调：Qt 返回的 CString 由桥接层管理，回调内用 `.toString()` 立即转为仓颉 `String`，不要长期持有 CString。

### 3.7 跨线程与 UI 更新（UiPoster）
工作线程不能直接碰 UI。用 `cjqt6.core` 的 `UiPoster`（桥接层单例）把回调投递到 UI 线程执行：
```
UiPoster.runOnUiThread({ => label.setText("后台完成") })
```
回调可以捕获局部变量（它不是 `CFunc`，由桥接层在 UI 线程代为执行）。

### 3.8 对象存活表（反向失效通知）
桥接层维护 native 存活表：Qt 对象在 C++ 侧被析构（如父对象级联析构）时会反向标记失效。仓颉侧可查询：
```
trackObject(ptr)      // 封装类内部注册
untrackObject(ptr)    // close 时注销
isObjectAlive(ptr)    // 查询指针是否仍有效，级联析构场景防悬垂/double-free
```
（均在 `src/core/cstring_utils.cj` 导出。）

> **铁律（G14，踩过坑）**：存活表按**原生地址**为键，`destroyed` 回调只把条目「标记为死」而不删条目，而 `qIsObjectAlive` 对**未注册**地址是「视为存活」。因此**凡是 QObject 包装，创建时一律 `trackObject(ptr)`** —— 包括静态工厂（`QSplitter.createHorizontal`）、借用构造（`QWidget.fromPtr`、`QMenuBar(ptr)`、`QNetworkReply.fromPtr`、`QQmlContext.fromPtr`）与 `init(ptr: Int64)`。漏注册的包装一旦拿到"已销毁对象用过的地址"（分配器复用地址很常见），就会被判成"底层 Qt 对象已失效"，表现为**随机、与执行顺序相关**的失败。借用包装的 `close()` **不要** `untrackObject`（释放责任留给拥有者）。

### 3.9 其他常用入口
- 全局 QSS：`QApp.setStyleSheet("QPushButton { color: red; }")` / `QApp.styleSheet()`。
- 加载 Qt Designer `.ui` 文件：`QUiLoader`（`src/core/widget.cj` 同目录，见 `src/test/uiloader_test.cj`）。
- 字符串返回释放：桥接字符串返回统一走 bridge 自持释放（修复 Windows CRT 堆不匹配崩溃），仓颉侧用完调 `freeBridgeString(c)`（见 `src/core/cstring_utils.cj`）。
- 信号连接稳定性：桥接层在对象 `delete` 时清理全部 86 个静态信号回调 map，避免控件复用指针时 connect 偶发失效——若回调"偶发不触发"，先确认桥接库是最新重编的。
- 挂载"外来模型"到视图：`QTableView` / `QTreeView` / `QListView` 都有 `setModel(modelPtr: Int64)` 重载。`QSqlTableModel`、`QSortFilterProxyModel` 不属于 `QStandardItemModel` / `QAbstractItemModel`，**只能走这个重载**；视图只引用不持有，模型由调用方 `close()`。
- 回调里把指针还原成对象：`QNetworkReply.fromPtr(replyPtr)`（借用语义，`close()` 只标记自身关闭、不删除底层对象，释放责任在 `QNetworkAccessManager.get()` 返回值的拥有者）；同类借用构造见 `QWidget.fromPtr` / `QPainter.fromPtr` / `QTableWidgetItem.fromPtr`。
- 自绘圆角矩形：`painter.drawRoundedRect(x, y, w, h, xRadius, yRadius)`（半径 `Float32`，传 0 即直角）。
- 自绘多边形/折线：`painter.drawPolygon([x0,y0,x1,y1,...])`（交错坐标 `Array<Int32>`，可传 `fillRule: FillRule.WindingFill.value`）、`painter.drawPolyline(...)`、`painter.drawConvexPolygon(...)`；点数不足时静默忽略。复杂曲线仍可用 `QPainterPath` + `drawPath`/`fillPath`。
- 网络回调带上下文：`reply.setOnFinishedCapture({ => ... })` 可直接**捕获局部变量**（`setOnFinished` 只能接顶层函数 / 全局状态）；闭包不带参数，`close()` 时自动注销。
- 几何值类型（G9，`cjqt6.gui`，纯值类型无 native 指针）：`Point/PointF/Size/Rect/RectF` + `pointsToIntArray(points)`。`Rect.adjusted(l,t,r,b)` **语义同 Qt**（参数加到四条边上，故"四周各收 48"= `adjusted(48,48,-48,-48)`）；painter 有 `Array<Point>` / `Rect` / `RectF` 便捷重载；打印排版用 `printer.pageRectF().adjusted(48.0, 48.0, -48.0, -48.0)` 取版心，别硬编码页边距。
- JSON 遍历必须用作用域（G8）：JSON 的 `object()/array()/value()/at()/toObject()/toArray()` **每层都 new 一个堆对象**，漏 `close()` 就泄漏。写法：`try (scope = JsonScope()) { let doc = scope.own(QJsonDocument(body)); let root = scope.own(doc.object()); ... }` —— **派生对象（含中间 `QJsonValue`）一律 `own()`**。
- `QSqlTableModel` 已实现 `QtResource`（G13）：可用 `try` / 进资源容器；释放顺序规矩 **`view → proxy → source model → db`**。
- `try (r = ...)` 要求实现 **`std.core.Resource`**；`QtResource` 已继承它（此前只实现 QtResource 的类**实际不能**用于 `try`，库内只有注释这么写过）。
- 图表抗锯齿：`QChartView.setRenderHint(RenderHint.Antialiasing.value)`（`RenderHint` 在 `cjqt6.paint`；同名方法在 `QGraphicsView` 上也有）；查询用 `renderHint(hint): Bool`。
- PDF/打印排版分页：用 `QPrinter.pageRect(PrinterUnit.point())`（返回 `(x, y, width, height)` 四元组）拿可打印区域，`paperRect` 为含页边距的纸张区域；**不要**用 `width()/height()` 的整页像素再硬编码页边距。单位常量类名是 `PrinterUnit`（不是 `Unit`，避免与内置 `Unit` 冲突）。
- 读 JSON 单层字段用扁平 getter（G8，**零堆对象**）：对象 `root.getInt("code")` / `getDouble(k)` / `getBool(k)` / `getString(k)`，数组 `arr.getIntAt(0)` / `getDoubleAt(0)` / `getStringAt(0)`；取值失败返回默认值，而默认值是**命名参数**（定义 `defaultVal!: Int64 = 0`，调用 `getInt("code", defaultVal: -1)`，省略即用默认）。只有多层遍历才需要 `JsonScope`。
- 泄漏定量自查（G8/G14 探针）：`jsonHeapLiveCount()`（JSON 堆对象"已 new 未 delete"数）、`aliveObjectCount()`（QObject 存活表条目数）——正常收发一轮后应回到基线，否则就是有对象没 `close()`。
- 滚轮事件（G11）：`QEventWidget.setOnWheel({ d: Int32, x: Int32, y: Int32 => ... })`，需要捕获局部变量用 `setOnWheelCapture(...)`，清空用 `clearWheelCallback()`；**装了回调即 `accept()`，事件不再冒泡到父级滚动区**（Ctrl+滚轮缩放自绘图表正合适）。测试/脚本可用 `sendWheel(delta, x, y)` 合成投递。
- 资源文件（QML / 图标 / QSS）随程序分发（G12）：先 `rcc --binary -o app.rcc app.qrc` 生成资源包，再用 `ResourcePack("./res/app.rcc").register()`（`cjqt6.resource`）；之后 `engine.loadUrl("qrc:/qml/Settings.qml")` / `quickWidget.setSourceUrl("qrc:/...")` 才可用。**只认二进制 `.rcc`**（把 XML `.qrc` 直接交给注册接口无效）；`resourceExists(":/...")` 可先探测、再决定降级为文件系统路径。
- **QML 嵌入 Widgets（M4 实测）**：`let w = QQuickWidget(); w.setSource("D:/app/qml/Page.qml")`（**文件系统绝对路径**，`qrc:/...` 需先注册 `.rcc`），`w` 是 `QtWidget` 可直接 `layout.addWidget(w.getPtr())` / `tabs.addTab(w, "设置")`。注意 `QQuickWidget` **没有** `status()`/`hasErrors()`/`rootContext()`/`setContextProperty*`（这些在 `QQmlApplicationEngine` 上），`QQuickItem` 也没有 property getter/setter（G21/G22）→ 嵌入式 QML 只能"自包含展示"，判加载成功看 `rootObject().isValid()` + `engine() != 0`。
- **PDF 导出（M4 实测）**：`QPrinter` 常量都是**静态方法**（`OutputFormat.pdfFormat()` / `PageSize.a4()` / `PageOrientation.portrait()` / `PrinterUnit.point()`）；版心 `printer.pageRectF(unit: PrinterUnit.point()).adjusted(...)`（`unit` 是**命名参数**）；`let p = QPainter(printer.getPtr())` → **同一套绘制代码屏幕/纸张通用**；翻页 `printer.newPage()`。页数可字节级自测（数 `/Page` 排除 `/Pages`）。
- **轻提示 Toast（无边框卡片 + 九宫格定位）**：`Toast.success("已保存")` / `Toast.warning(msg, durationMs: 3000)` / `Toast.error(msg)` / `Toast.info(msg)`，四种类型各有图标与配色；**位置**用 `position: ToastPosition.BottomRight`（`TopLeft/Top/TopRight/CenterLeft/Center/CenterRight/BottomLeft/Bottom/BottomRight`，默认顶部居中）或全局 `Toast.setDefaultPosition(...)`；**同文案去重**用 `Toast.showThrottled(msg, windowMs: 5000, position: ...)`；`Toast.clear()` 清理。**⚠️ 两条必知**：① 若"轻提示不显示、要先用鼠标点一下应用窗口才出现"，启动时调一次 **`Toast.setOpaqueCard(true)`**（半透明分层窗口在部分机器上只有应用处于前台时才被合成；`InlineToast` 是非分层窗口不受影响）；② 卡片是无父顶层窗口，**关主窗口要自己收尾**：`window.setOnCloseCapture({=> Toast.clear(); QApp.quit()})`，否则"关掉窗口进程还在"。实例版 `Toast(msg, durationMs, kind: ToastType.Success, position: ...)` + `show()/setPosition()/close()`，`isShown()/windowFlags()/x()/y()/closeButton()` 等可断言。定位基准是**主屏可用区**（`QScreen.primaryAvailableGeometry()`，已排除任务栏）。**若你的环境里 `Toast` 的卡片"窗口在、坐标对、屏幕上看不到"（远程桌面/多屏/合成差异），改用 `InlineToast`（`cjqt6.richwidgets`）**：卡片是**锚点窗口的子控件**（QLabel + QSS 圆角，不经窗口合成），只要窗口能显示就一定看得见 —— `InlineToast.setDefaultAnchor(Some(window))` + `InlineToast.success("已保存")` / `InlineToast.showOn(window, msg, kind: ToastType.Warning, position: ToastPosition.BottomRight)`，或实例 `InlineToast(window, msg, 3000)` + `show()/setPosition()/reposition()/close()`；位置/类型常量与 `Toast` 共用（`ToastPosition`/`ToastType`）。**代价**：卡片不越出窗口边界；锚点窗口移动/缩放后要自己调 `reposition()`。尺寸由 `QFontMetrics` 精确算（别用 `adjustSize()` —— QSS padding 要 show 后才生效，会算小导致卡片被窗口右边界裁掉）。
- **自建无边框浮层**（Toast 同款手法）：`w.setWindowFlags(WindowFlags.FramelessWindowHint | WindowFlags.Tool | WindowFlags.WindowStaysOnTopHint)` + `w.setAttribute(WidgetAttribute.TranslucentBackground)`（**圆角必需**，否则四角被底色填满）+ `setAttribute(WidgetAttribute.ShowWithoutActivating)`（不抢焦点）；尺寸先 `w.adjustSize()` 再 `w.move(x, y)`；`w.windowFlags()` 可读回自查。⚠️ `WindowStaysOnTopHint`/`WindowMinimizeButtonHint`/`WindowMaximizeButtonHint`/`WindowCloseButtonHint` 四个常量旧值是自造的（分别写成了 4096/8/16/32），**当时设了也不生效**，现已按 Qt 头文件修正（262144/16384/32768/134217728）。
- **提示音**：短音效用 `QSoundEffect` + `setSourceFile(path)` + `setVolume(0.6)` + `play()`（无需 `QAudioOutput`；`QMediaPlayer` 不配 `QAudioOutput` 会静默无声）；它**没有状态变化信号**（G23），只能轮询 `status()`（`SoundEffectStatus.Ready()`），首播可能丢音。
- **定时器（M5）**：`QTimer` 只有 `setInterval/start/stop/close`，**没有 `isActive()`**，运行态自己记；需要捕获局部变量用 `setOnTimeoutCapture({ => ... })`（`setOnTimeout` 的 `CFunc` 不能捕获）。
- **回调调用注意**：`VoidCallback` 等类型就是 `CFunc<...>`，仓颉侧**直接调用**必须写 `unsafe { cb() }`（通常把它们交给 Qt 的信号接口，不自己调）。
- **图表坐标轴（必读坑）**：`QChart.createDefaultAxes()` **不按数据算范围** —— Qt 6.9.1 实测空数据/3 点/4 点都是 `[0..1]`，症状是 `count() > 0` 但图上一条线都没有。正确姿势：`chart.addAxis(axis, Alignment.Bottom.value/Alignment.Left.value)` + `series.attachAxis(axis)` + `axis.setRange(min, max)`（`QValueAxis.min()/max()` 可读回断言）；多量纲指标（℃/%/hPa）**各建一条 y 轴**，别共用。
- **轻提示定位基准**：`Toast.setDefaultAnchor(Some(mainWindow))`（应用启动时设一次）→ 提示贴在主窗口边上；不设则退回主屏可用区（会跑到屏幕角落）。另：卡片已设 `WidgetAttribute.QuitOnClose=false`，浮层不会阻塞应用退出。
- **浮层与关窗收尾**：自建浮层记得 `setAttribute(WidgetAttribute.QuitOnClose, on: false)`，否则提示还在屏幕上时关主窗口，Qt 的"最后一个窗口关闭即退出"不会触发。`window.setOnCloseCapture({=> ...})` 可挂钩关窗（`QtWidgetCore` 已下沉，`QMainWindow` 可用）。
- **无边框半透明卡片的底板必须自绘（踩过，症状极迷惑）**：`WA_TranslucentBackground` 下 Qt **不会**为纯 `QWidget` 画 QSS 的 `background`（加 `WA_StyledBackground` 也没用，`grab()` 出来中心是 `0x00000000`）→ 表现为"窗口在、位置对、`isVisible()` 为真，但屏幕上只剩图标/文字浮在空中"。正解：卡片用 `QEventWidget` + `setOnPaintCapture({_, painterPtr => ...})`（**可捕获**、按 `widgetPtr` 分派 → 多实例各自配色）自绘 `drawRoundedRect` 底板。`repaint()` 是同步重绘（无事件循环的自测里唯一能立刻拿到"画过一帧"的方式），`update()` 是异步。分层窗口**截屏 API 抓不到**，要验内容用 Win32 `PrintWindow`。
- **`QtWidgetCore` 已含通用窗口能力**：`x/y/width/height`、`move/show/hide/adjustSize`、`setWindowFlags/windowFlags`、`testAttribute`、`setLayout`、`setOnCloseCapture` —— 所以 `QMainWindow`、`QEventWidget`（自绘控件）也能直接用；`setAttribute` 例外（带可选命名参数，接口放不下），由 `QWidget`/`QEventWidget` 各自提供。
- **`close()` 是"直接 delete"、不发 Close 事件**：因此关窗钩子只在真实点「×」时触发；程序内 `window.close()` 走的是销毁路径。**定时器/回调必须自检宿主**：用包装的 `isValid()`（`close()` 会 `untrackObject`，裸指针 + `isObjectAlive` 会误判为"还活着"），宿主没了就停表，否则会去刷已析构控件并抛「底层 Qt 对象已失效」中断应用。

### 3.6 对话框
`cjqt6.dialogs`：
```
let path = QFileDialog.getOpenFileName(parentPtr, "打开文件", "文本文件 (*.txt);;所有文件 (*)")
let ok = QMessageBox.question(parentPtr, "确认", "保存吗？")   // 返回 Bool
QMessageBox.critical(parentPtr, "错误", "出错了")
QMessageBox.information(parentPtr, "提示", "完成")
```
`parentPtr` 传父窗口 `getPtr()`，没有则传 `0`。

---

## 4. 内存管理（最重要，坑最多）

- 所有 Qt 封装类实现 `QtResource` 接口：`isClosed()`、`close()`、`getPtr()`、`isValid()`、`checkValid()`。
- **必须显式释放**：用完调用 `close()`（或兼容别名 `delete()`）释放底层 Qt 对象。**不要依赖 GC / 终结器**——源码中终结器（`~init`）已被刻意注释禁用，因为 GC 回收时机不确定，可能在 Qt 对象仍被使用时删除导致崩溃。
- 释放后再次调用方法会抛 `ResourceDisposedException`（`checkValid()` 守卫）。
- 可用 `cjqt6.resource` 下的作用域管理器做 RAII 风格自动释放（详见 `src/resource/`）。
- 跨函数传递 Qt 对象时用 `getPtr()` 拿原生指针；持有对象引用时保证其生命周期覆盖使用期。

---

## 5. 构建与运行（Windows 为主，用户本机环境）

仓颉编译器 1.1.0、Qt6(>=6.2)、CMake(>=3.16)。两步：**先构建 C++ 桥接库，再 `cjpm build`**。

> **Windows 锁定 Qt 6.9.1（与 GitHub CI 一致）**：项目此前默认 6.10.3，已为与 CI 保持同步而**降级至 6.9.1**（CI 因 aqtinstall 无法解压 6.10.3 先行降级，见 `docs/CHANGELOG.md`）。
> 本机同时装有多版本 Qt 时，`QTDIR` 必须指向 `6.9.1`——bridge 与运行时 Qt 小版本不一致会在**加载期**报 `0xC0000139`（找不到程序入口），且症状是「进程秒退、无任何输出」，极难定位。
> 换 Qt 小版本后必须删除 `native/build_windows_x64`（CMake 缓存锁住旧 `CMAKE_PREFIX_PATH`）再重编 bridge。

### 5.1 构建 FFI 桥接库（cjqt6_bridge）
```powershell
# 方式1（推荐）：一键脚本，自动探测 Qt 路径
.\scripts\update-bridge.ps1              # 自动用 $env:QTDIR 或常见路径
.\scripts\update-bridge.ps1 -QtDir "C:\Qt\6.9.1\msvc2022_64"   # 手动指定

# 方式2：手动步骤
# 设置 Qt6 路径（替换为实际路径）
$env:QTDIR = "C:\Qt\6.9.1\msvc2022_64"

# 构建（MSVC 2022 x64）
New-Item -ItemType Directory -Force -Path native\build_windows_x64
cd native\build_windows_x64
cmake ..\.. -G "Visual Studio 17 2022" -A x64 -DCMAKE_PREFIX_PATH="$env:QTDIR"
cmake --build . --config Release
cd ..\..

# 部署桥接库到 releases/（cjpm build 链接用）
Copy-Item native\build_windows_x64\bin\cjqt6_bridge.dll releases\windows-x64\ -Force
Copy-Item native\build_windows_x64\lib\cjqt6_bridge.lib releases\windows-x64\ -Force
```
> ⚠️ **增量构建陷阱**：`native\build_windows_x64` 有 CMake 缓存时，`cmake --build` 可能判定"已是最新"跳过实际链接（产物时间戳不变）。**需要确保重新编译时**用：
> ```powershell
> cmake --build native\build_windows_x64 --config Release --clean-first
> # 或删除缓存目录后重来：
> Remove-Item -Recurse -Force native\build_windows_x64
> ```
>
> **Linux（含 WSL）**：在仓库根目录执行
> ```bash
> bash scripts/build-linux-x64.sh        # 自动探测 /usr/lib/qt6 等，产物部署到 releases/linux-x64/
> # 手动方式：
> mkdir -p native/build-linux-x64 && cd native/build-linux-x64
> cmake ../.. -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=/usr/lib/qt6
> make -j$(nproc)
> cp lib/libcjqt6_bridge.so ../../releases/linux-x64/
> ```

### 5.2 构建仓颉项目
```powershell
cjpm build
```
- `cjpm.toml` 已配置各平台 `link-option`：Windows 用 `releases/windows-x64/cjqt6_bridge.lib`（MSVC）/ `.dll`（MinGW），Linux 用 `-Lreleases/linux-x64 -lcjqt6_bridge`。
- 常见链接错误 `cannot find -lcjqt6_bridge` → 桥接库没构建/没部署到 `releases/`，回到 5.1。
- 全量重建/门禁脚本：`.\scripts\verify_all.ps1`（先桥接库后 cjpm + 全量测试 + 覆盖率门禁 + 冒烟示例，`-Example dormitory_manager` 指定示例，`-SkipExample` 跳过）。原 `rebuild_all.ps1` 已废弃并删除（2026-09-19）。
- **工程治理门禁**（提交前建议跑）：
  - `.\scripts\verify_all.ps1` — 一键全量门禁（构建+测试，自动注入 `CJQT6_ROOT`）。
  - `.\scripts\run-test.ps1` / `run-test.sh` — 跑根包测试。
  - `.\scripts\check-coverage.ps1` — 覆盖率门禁（当前基线约 79%）。
  - `.\scripts\check-release.ps1` — 发布物检查；`.\scripts\gen-api-index.ps1` — 重新生成 `docs/api/INDEX.md`。
  - `.\scripts\build-native-tests.ps1/.sh` — 桥接层 C++ 单测（CI 也跑）。
- **配套工具**（`tools/` 下独立 cjpm 工程）：
  - `tools/ui2cj` — Qt Designer `.ui` 文件转仓颉代码（无工程时自动生成最小可运行工程）；入口脚本 `scripts/gen-ui.ps1`。
  - `tools/cjqt6-diagnose` — 环境诊断。

### 5.3 运行（需要 Qt6 运行时 DLL）
```powershell
# 方式1：配置 Qt 环境
.\scripts\setup-qt-env.ps1
cjpm run

# 方式2：手动把 Qt6 bin 加入 PATH
$env:PATH = "C:\Qt\6.9.1\msvc2022_64\bin;$env:PATH"
cjpm run

# 方式3：windeployqt 把 Qt DLL 复制到 exe 目录（发布用）
C:\Qt\6.9.1\msvc2022_64\bin\windeployqt.exe examples\notepad\target\release\bin\main.exe
```
- 运行示例：`cd examples/notepad && cjpm run`。
- 完整错误诊断见 `docs/guides/build-guide.md`。

---

## 6. 仓颉 1.1.0 与 FFI 相关约束（写 CJQT6 代码必须遵守）

- **`unsafe` 块**：所有 `foreign func` 调用必须包在 `unsafe { }` 内（库内方法已包好，用户自定义 FFI 时要自己包）。
- **字符串与 CString**：传给 FFI 的字符串用 `LibC.mallocCString(s)` 分配，用完 `LibC.free(c)`；用 `.toString()` 把 FFI 返回的 `CString` 转仓颉字符串。**不要让 CString 长期存活/逃逸**。
- **无三元运算符**：用 `if/else` 表达式替代。
- **默认参数仅支持命名参数**：`p!: T = 默认值` 才可带默认值；非命名参数无默认值——库中可选参数用重载实现（如 `addWidget(ptr)` 与 `addWidget(ptr, stretch)`）。
- **`match` 分支体不能使用 `{}` 包裹**：`case x =>` 后可直接跟 1~N 行 exprs（每行一个表达式，各占一行），分支值取最后一行表达式的值。
- **`Int64` 作哈希键**：若用 `Int64`(如 `ptr`) 当 Map key，需 `& 0x3FFFFFFF` 位掩码。
- **`ArrayList`**：用 `.add()` 添加、`.size` 取长度（不是 `push`/`length`）。
- **`open class` 构造器内不能用 `this`**。
- **无运行时反射**：不能用字符串动态调用方法，控件类型需静态已知。

---

## 7. 常见陷阱速查

| 现象 | 原因 / 解决 |
|------|------------|
| 程序崩溃 / 双击无反应 | 没部署 Qt6 DLL 到运行时 PATH，或没 `windeployqt`；先 `setup-qt-env.ps1` |
| `cannot find -lcjqt6_bridge` | 桥接库未构建或未拷到 `releases/` → 重做 5.1 |
| 桥接库改了代码但运行没变化 | 增量构建跳过链接 → 用 `cmake --build . --clean-first` 或删 `native\build_windows_x64` 重来 |
| 回调不触发 | 信号连接方法名写错（用 `setOnClick` 而非 `connect`）；`CFunc` 闭包捕获问题 → 改顶层 `let` + 全局 `?T` 变量；桥接库非最新（旧版 delete 不清回调 map，控件指针复用时偶发失效）→ `--clean-first` 重编 |
| 级联析构崩溃 / double-free | 父对象析构连带删除子对象，仓颉侧再 `close()`；用 `isObjectAlive(ptr)` 先检查，封装类已内置 track/untrack |
| 控件不显示 / 布局错乱 | `addWidget` 忘了 `.getPtr()`；窗口没 `setLayout`；没 `window.show()` |
| 文本对齐无效 | `setAlignment` 要传 `Alignment.Center.value`（Int32），不是 `Alignment.Center` 对象 |
| 悬垂指针崩溃 | 父控件 `close()` 后子控件指针失效；Qt 对象别依赖 GC，显式 `close()` 且保证使用期 |
| `ResourceDisposedException` | 对已 `close()` 的对象再调用方法 |

---

## 8. 深入查阅指引（按需 Read 这些源码/文档）

- 信号机制与回调类型：`src/core/signal.cj`（含 `SignalConnection`）、`src/core/emitter.cj`
- 资源管理接口与异常：`src/core/resource.cj`；对象存活表与桥接字符串释放：`src/core/cstring_utils.cj`
- UI 线程投递：`src/core/uiposter.cj`；Qt Designer 加载：`src/test/uiloader_test.cj`
- TCP 服务器（多客户端聊天范式）：`src/network/tcp_server.cj`、`examples/qq_chat_lan/`
- 控件实现范式（任选）：`src/widgets/label.cj`、`pushbutton.cj`、`lineedit.cj`、`slider.cj`
- 布局实现：`src/gui/layout.cj`、类型定义 `src/gui/types.cj`
- 图形/文本：`src/gui/textdoc.cj`（QTextDocument/QTextCursor）、`src/gui/syntaxhighlighter.cj`
- 线程：`src/core/thread.cj`（QThread/QThreadPool）、进程：`src/core/process.cj`、设置：`src/core/settings.cj`
- 网络：`src/network/`（tcp_socket/udp_socket/network_access/ssl_socket/localserver）
- 多媒体：`src/multimedia/`（mediaplayer/camera/imagecapture/videowidget）
- 完整示例：`examples/all_controls_demo/src/main.cj`（控件+信号全集）、`examples/notepad/src/main.cj`（菜单/对话框/打印完整 App）、`examples/dormitory_manager/src/main.cj`（宿舍管理完整业务 App）
- API 文档：`docs/api/01_core.md`、`02_widgets_basic.md`、`04_containers_layout.md`、`05_views.md`、`12_signal_slot.md`、`15_examples_faq.md`
- 资源管理指南：`docs/resource/scope-manager-guide.md`、`docs/resource/resource-utils-guide.md`
- 构建细节：`docs/guides/build-guide.md`、`README.md`、`cjpm.toml`

> 写新控件/排查问题时，先 Read 同模块已有 `.cj` 文件作为范式（foreign 声明 + 封装 class + `checkValid` 守卫 + `close` 释放），保持风格一致。
