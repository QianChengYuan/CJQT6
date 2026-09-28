# CjDash —— 本地数据仪表盘

CJQT6 的**能力缺口验证示例**：用八个模块联动（`network` / `sql` / `charts` / `paint` / `print` / `qml` /
`multimedia` / `richwidgets`）做一个能跑的本地数据仪表盘，顺带把库里缺的 API 逼出来补齐。

> 方案与缺口清单见 [`CjDash_开发方案.md`](./CjDash_开发方案.md)（G1~G18 的逐项状态 + 校正后的接口用法）。

## 运行

在仓库根目录执行：

```powershell
.\examples\run-example.ps1 CjDash
```

脚本负责 Qt 版本对齐、bridge ABI 自检、陈旧缓存清理、运行时部署（详见 `examples/README.md`）。
首次启动会在 `cjdash.db` 里灌入一批样例采样，历史页随即有数据可看；数据源树里选"内置样例"或
"本地 HTTP 服务"（后者需自备服务端，打不通会在状态栏给出可读错误，可反复重试）。
菜单「文件 → 导出 PDF…」会在工作目录生成 `cjdash_report.pdf`（三页：摘要 / 趋势 / 明细）；
「设置」页签内嵌的是 QML 页面（`qml/Settings.qml`）；
菜单「文件 → 自动刷新（2 秒）」开启轮询：每 2 秒刷新当前数据源，指标越阈时弹 **Toast** 提示
并播一次提示音（`sounds/alert.wav`，首次使用现场生成）。

## 无头自测（CI / 无显示器环境）

```powershell
$env:CJDASH_SELFTEST = "1"        # 结构 / 资源 / 数据断言，不进事件循环
$env:CJDASH_SELFTEST = "run"      # 再走完整启动路径（show → exec → 探针完成即退出，6s 兜底）
$env:CJDASH_SELFTEST = "soak"     # 长跑：每 500ms 轮询，每 15s 打一行泄漏探针，到点自动退出
$env:CJDASH_SELFTEST = "quitcheck"# 关窗即收尾：宿主销毁后轮询停表 + 再 tick 不抛异常
$env:CJDASH_SELFTEST = "visual"   # 视觉自检：3s 切浅色主题 → 6s 切设置页 → 9s 回仪表盘弹提示 → 12s 退出
$env:CJDASH_SOAK_SECS = "600"     # 长跑秒数（默认 120）
.\examples\run-example.ps1 CjDash -SkipBuild
```

结果同时打印并落盘到 `cjdash_selftest.txt`（soak 落 `cjdash_soak_selftest.txt`、quitcheck 落
`cjdash_quit_selftest.txt`、visual 落 `cjdash_visual_selftest.txt`）—— 同 CjMonitor 的原因：
`cjpm run` 会分离启动子进程，控制台 stdout 未必回流，落盘才是可靠依据。断言数：`=1` 模式
**72 条**、`=run` 模式 **75 条**（多出"事件循环按预期退出"、"网络错误路径"与"自绘回调真实
执行"三条）、`quitcheck` **5 条**、`visual` **5 条**，当前全绿。覆盖：

| 组 | 覆盖 |
|---|---|
| M1 装配 | 窗口 / 菜单栏 / 状态栏 / 分栏 / 页签数 / 数据源节点数 / 页签切换 / 图标按路径加载 / 深浅色切换与回切 |
| M2 数据 | JSON 解析（正常 / 非法 / 结构不符）、SQLite 建表+视图+事务写入+`latest`+按源计数、代理过滤（命中/大小写/无匹配）、**过滤 2136 行 × 40 次 < 1s**、**2000 轮解析零堆残留**、**50 轮全链路轮询无增长** |
| M3 可视化 | 折线 3 条 / 采样点数、`QChartView` 抗锯齿已开、指标卡 3 张、阈值变色判定、**合成滚轮 → 迷你图窗口 12→10→12**（G11 端到端）、点击命中卡片、**自绘回调真实执行（paint 次数 > 0）** |
| M4 输出 | **PDF 落盘 + `%PDF` 文件头 + 页数 = 3（分页正确）**、QML 文件存在 / 根对象已实例化 / 引擎已建立、**QML 在位时 Widgets 侧仍可操作**、**关闭 QML 页后主窗仍可用** |
| M5 打磨 | **提示音现场生成（字节数 = 44+采样×2、`RIFF/WAVE` 头）**、**告警状态机五步**（跃迁触发 / 持续越阈去抖 / 回落不报 / 冷却去重 / 冷却后可再报）、告警文案含当前值与阈值、**轮询 tick 走完整取数链路**（采样数增长）+ 启停与间隔、**主题切换广播到 QChart**（applyCount 1→2）、深浅 QSS 内容不同 |
| 启动路径 | `show → exec → 自动退出`（`exitCode=0`）、**网络错误路径**（打本机未监听端口 → `Connection refused` 不崩、错误可读） |

## 用户反馈修复（2026-09-27 四个问题）

| 问题 | 真因 | 修复 |
|---|---|---|
| ① 折线图不显示折线 | **`QChart.createDefaultAxes()` 不按数据算范围**（Qt 6.9.1 实测恒 0..1；点都在 series 里，只是全在视野外）。此前自测只断言"本地计数 > 0"，Qt 侧为空也通过 | 手动建轴 + `series.attachAxis` + 按数据 `setRange`（每指标一条 y 轴）；自测新增"轴范围按数据设置"断言（**从 Qt 侧读回**）。库侧补 `attachAxis` 与 `QValueAxis.min()/max()` |
| ② 关深色主题后设置页仍黑 | 嵌入式 QML 收不到主题（G21/G22 无属性通道） | 新增浅色皮肤 `qml/SettingsLight.qml`，`SettingsPage.applyTheme()` 按主题**换文件重载**，接入主题广播 |
| ③ 轻提示出现在整屏右上角 | 定位基准原本是**主屏可用区** | 新增**锚点**：`Toast.setDefaultAnchor(Some(window))`（应用启动时设一次）→ 提示贴主窗口；未设/失效才退回主屏可用区 |
| ③′ 轻提示"看不见"（只有图标文字浮在空中） | **半透明顶层窗口里 Qt 不给纯 QWidget 画 QSS 背景**（`WA_StyledBackground` 也无效）—— 卡片底板根本没画出来 | `Toast` 卡片改 `QEventWidget` + `setOnPaintCapture` **自绘圆角底板**（库侧为此补了"可捕获版绘制回调"，多实例能各自配色）；新增 `visual` 自检与 Win32 `PrintWindow` 抓图取证 |
| ④ 关窗后进程不退、自动刷新继续跑 | 轻提示是独立顶层窗口，它还在屏幕上时 Qt 的"最后窗口关闭即退出"不触发；且仓颉 `close()` 是**直接 delete 不发 Close 事件**，定时器仍 tick 去刷已析构控件（实测抛 `QLabel 底层 Qt 对象已失效`） | 三层：① 卡片设 `WA_QuitOnClose=false`；② 主窗口关闭钩子 → 停轮询 + 清提示 + 退出；③ `PollingService` 绑定宿主，`tick()` 先查宿主是否失效（用包装 `isValid()`）→ 立即停表 |

## 里程碑进度

| 里程碑 | 内容 | 状态 |
|---|---|---|
| **M1** | 骨架与主题（`menu` / `widgets` / `views` / `gui`） | ✅ 已完成 |
| **M2** | 数据层（`network` / `sql` / `views`） | ✅ 已完成（自测 30/30） |
| **M3** | 可视化（`charts` + `paint` 自绘指标卡） | ✅ 已完成（自测 38/38） |
| **M4** | 输出（`print` 导出 PDF / `qml` 设置页） | ✅ 已完成（自测 47/47） |
| **M5** | 打磨（`multimedia` 提示音 / `richwidgets` Toast / 轮询 / 主题联动） | ✅ 已完成（自测 64/64 + soak 长跑） |

**M5 长跑证据**（`soak` 模式，实测）：

| 时长 | 全链路轮询 | 采样 | JSON 堆对象 | QObject 存活表 | 告警 | 进程 RSS |
|---|---|---|---|---|---|---|
| 60 秒 | 119 轮 | 369 条 | **恒 0** | **恒 46** | 23 次（抑制 0） | — |
| 600 秒 | **1199 轮** | **3966 条** | **恒 0**（40 次探针全 0） | **45 ~ 46**（偶见 45 = Toast 到点关闭后条目被注销） | 228 次（抑制 0） | 187 → 176 → 178 → **157 MB** |

完整逐 15 秒探针表见 `cjdash_soak_selftest.txt`。这张表正对验收点名的两类泄漏：
G8（JSON 堆对象）与 G12（重复加载带来的对象堆积）。

## 目录（M1 / M2 已落地部分）

```
examples/CjDash/
├── cjpm.toml                 # 照抄 examples/CjMusic 实测模板
├── README.md
├── icons/
│   └── refresh.svg           # 图标走文件系统路径（非 .qrc）
└── src/
    ├── main.cj               # 入口 + 无头自测（CJDASH_SELFTEST）
    ├── app/
    │   ├── palette.cj        # 深/浅两套调色板（QSS 与 M3 自绘的单一数据源）
    │   ├── theme.cj          # 深浅两套 QSS + 运行时切换
    │   ├── metric_spec.cj    # M5：指标规格（阈值）—— 卡片/折线/报告/告警共用，放 app 才不成环
    │   ├── alerts.cj         # M5：告警状态机（跃迁 + 冷却去重）+ 提示音生成/降级 + Toast
    │   └── app_state.cj      # 全局状态：存储 / HTTP 客户端 / 日志 / 时间戳
    ├── data/
    │   ├── model.cj          # Metric / DataSource / JSON 解析（G8 纪律）/ 离线样例
    │   ├── db.cj             # MetricStore：建表 + 索引 + 展示视图 + 事务写入 + 查询
    │   └── fetcher.cj        # HttpFetcher：异步 GET（G7 捕获闭包，失败不抛异常）
    ├── chart/
    │   └── trend_chart.cj    # TrendChart：QLineSeries/QChart/QChartView（折线复用 + 抗锯齿）
    ├── report/
    │   └── pdf_export.cj     # M4：QPrinter 三页 PDF（摘要 / 趋势 / 明细）
    ├── qml/
    │   └── settings_page.cj  # M4：QQuickWidget 内嵌 QML（加载/释放）
    └── ui/
        ├── main_window.cj    # 主窗口：菜单 / 左右分栏 / 页签 / 状态栏 / 数据源树
        ├── history_tab.cj    # 历史页：QSqlTableModel + QSortFilterProxyModel + QTableView
        ├── metric_board.cj   # ★ 自绘指标板：圆角卡 + 数值 + 迷你面积图（点击/滚轮）
        ├── polling.cj        # M5：自动刷新（QTimer + capture 回调 + 手动 tick）
        └── dashboard_tab.cj  # 仪表盘页：指标板 + 趋势图 + 汇总（含主题广播）
```

运行时资源放在**示例根目录**（与 `icons/` 一致，不放 `src/` 里）：`icons/refresh.svg`、
`qml/Settings.qml`、`sounds/alert.wav`（首次告警时现场生成，不入库）。

## 实现备忘（写代码时撞到的真实约束）

**仓颉语言层**

- **回调不能捕获局部变量**：`VoidCallback` 是 `CFunc<() -> Unit>`，所以控件引用放模块级变量，
  由顶层回调访问（与 `signal_smoke` / `CjMonitor` 同套路）。需要捕获时用库里的 `xxxCapture` 变体。
- **顶层声明按顺序可见（无提升）**：被类引用的回调与工具函数必须写在类**之前**。
- **命名实参要求形参是命名参数**：`Palette(bgBase: ...)` 只有在形参写成 `bgBase!: Rgb` 时才合法。
- **成员未全部初始化前不能调用成员函数**：`init` 里调 `refresh()` 之类的成员方法要放到最后。

**CJQT6 接口层（M1/M2 实测）**

- `QPushButton` 点击信号是 **`setOnClick`**（不是 `setOnClicked`），且只有无参构造（文本另调 `setText`）。
- `QMenu.addAction` 只收 `String`；带句柄的动作要 `QAction(String)` + **`addActionPtr(ptr.getPtr())`**。
- `QSplitter` 无无参构造 → `QSplitter.createHorizontal(0)`；`QTreeWidget.setHeaderLabel(0, "…")` 是两个参数。
- SQLite 驱动常量在 **`SqlDriver.sqlite()`**（不是 `QSqlDatabase.sqlite()`）。
- **`QSqlTableModel` 默认按 256 行懒加载**（G17）：`select()` 后必须循环 `canFetchMore()` / `fetchMore()`
  取全，否则 `rowCount()` 与过滤都只覆盖第一批。
- **`QTableView` 没有 `setColumnHidden`**（G16）：本示例用 DB 视图 `metric_view` 投影出"时间/指标/数值/单位"
  四列（连中文表头一起给），不必改库。
- **`QLineEdit.setOnTextChanged` 没有 Capture 版**（G18）：用 `CStringCallback` 直接拿新文本即可。
- JSON 遍历**必须**给每个派生对象 `close()`（或用 `JsonScope`）：`object()/value()/at()/toObject()/toArray()`
  每层都是一次堆分配；**读单层字段优先用扁平 getter**（`getString/getInt/getDouble/getBool`，零堆对象）。
  自测里用 `jsonHeapLiveCount()` / `aliveObjectCount()` 把这条纪律变成可断言数字。
- 图标不用 `.qrc`：走 `canonicalize(Path("icons"))` 绝对路径（G12 的 `ResourcePack` 本示例未启用）；
  自测用 `QIcon(...).isNull()` 断言"路径 + SVG 插件"都正常，避免静默降级。

**自绘与图表（M3 实测）**

- **`setOnPaint` 只有一个 painter 指针参数、且没有 capture 版**（G19）：想做"N 张卡各一个控件"就需要 N 个
  顶层回调 + N 份全局状态。本示例改用**一个宿主控件一次画完**（`MetricBoard`），顺带演示布局自算与
  命中测试；`QPainter.fromPtr(painterPtr)` 是**借用**，不要调 `close()`。
- 自绘常用件（都在 `cjqt6.paint`）：`drawRoundedRect(x,y,w,h,xr,yr)`（半径 `Float32`）、
  `drawPolygon(交错数组)` / `drawPolyline`、`drawTextRect(x,y,w,h, TextAlignment.Left.value, s)`、
  `QFont("Microsoft YaHei UI", 26)` + `setBold` + `font.delete()`、`QColor.rgba(...)` / `QColor(r,g,b)`、
  `RenderHint.Antialiasing.value`。**`TextAlignment` 的成员是 `Left/Right/HCenter/Center`**（不是 `AlignLeft`）。
- **`QChart` 的折线要复用**：每轮刷新 `removeAllSeries()` 重建会在 native 存活表留下陈旧条目
  （对象被 chart 删掉、仓颉侧只标记失效不删条目，见 G14 的取舍），50 轮刷新就能看到 alive 计数 43→189；
  改成"创建一次 + `clear()` 后重填"即恢复平稳（实测 43→43）。长跑应用尤其要注意。
- `QChartView` **不是** `QtResource`：放进布局要用 `layout.addWidget(view.getPtr(), 1)`，`setChart` 收对象。
- `QValueAxis` 没有轴标题接口（G20）→ 说明文字放 `QChart.setTitle`。
- 迷你面积图 = `drawPolygon(折线点 + 基线闭合点)` 填充 + `drawPolyline(折线点)` 描边；坐标是**交错数组**
  `[x0,y0,x1,y1,...]`（`Array<Int32>`，G9 不提供 `QPoint` 值类型）。

**PDF 与 QML（M4 实测）**

- `QPrinter` 的单位常量与格式都是**静态方法**：`OutputFormat.pdfFormat()` / `PageSize.a4()` /
  `PageOrientation.portrait()` / `PrinterUnit.point()`（不是 `A4.value` 那种枚举）；版心用
  `printer.pageRectF(unit: PrinterUnit.point()).adjusted(48.0, 48.0, -48.0, -48.0)` ——
  **`unit` 是命名参数，必须写 `unit:`**（漏了会报 `missing argument prefix`）。翻页用 `printer.newPage()`。
- **同一套 `QPainter` 代码既画屏幕也画 PDF**：本示例的折线工具（`app/draw_util.cj`）被指标卡与 PDF 共用，
  屏幕与纸张两条路径不会漂移。
- PDF 的页数可以**字节级断言**：Qt 写出的 PDF 结构未压缩，数 `/Page`（排除 `/Pages`）即可
  （本示例自测断言 `pages == 3`，实测 33 KB、内嵌 4 个字体）。
- **`QQuickWidget` 的真实接口比想象的窄**（G22）：只有 `setSource/setSourceUrl/rootObject/setResizeMode/engine`，
  **没有 `status()` / `hasErrors()` / `rootContext()` / `setContextProperty*`**（那些在 `QQmlApplicationEngine` 上）
  → 嵌入式 QML 既查不到加载状态、也无法从仓颉侧推值进去；`QQuickItem` 也没有 property getter/setter（G21）→
  双向绑定同样做不了。本示例因此把 QML 页做成**自包含展示页**，加载成功与否以"根对象可实例化 + 引擎已建立"判定。
- QML 仍**不走 `.qrc`**（G12）：传 `canonicalize(Path("qml"))` 得到的绝对路径；只用 `QtQuick` 基础模块、
  不引入 `Controls`，减少运行时 QML 模块依赖。
- `QQuickWidget <: QtWidget`，可直接 `tabs.addTab(settings.widget, "设置")`；退出时 `close()` 即可。

**告警、轮询与主题联动（M5 实测）**

- **`VoidCallback` 就是 `CFunc<() -> Unit>`，直接调用要写 `unsafe { cb() }`**：整库的风格是"把回调交给
  Qt"（`setOnClick(cb)`），一旦在仓颉侧自己调它，缺 `unsafe` 会报
  `unsafe function or native function should be invoked in unsafe context`。
- **`Int64.parse` 失败会抛异常**，安全解析要用 `Int64.tryParse(s): Option<Int64>`（`std.convert`）；
  本示例用它读 `CJDASH_SOAK_SECS`。
- **模块级变量必须先声明后使用**（函数可以后置定义）：soak 的状态与探针回调因此写在 `main()` **之前**，
  否则报 `variable 'xxx' is used before being defined`。
- 告警去抖的正确姿势是**记状态、认跃迁**：轮询每秒都在跑，"越阈即报"会刷屏；只在
  "正常 → 越阈"上报一次，再叠一层冷却窗口（5s）+ `Toast.showThrottled`（同文案窗口内不重复）兜底。
- **提示音不依赖外部资源**：`.wav` 在 `.gitignore` 里，故 `alerts.cj` 现场合成 150ms/880Hz 的 PCM
  （44 字节头 + 线性衰减防爆音）；合成失败或音频设备不可用就**静默降级**成纯 Toast。
  `QSoundEffect` 用 `setSourceFile(path)`（`setSource` 走 URL，不套 `fromLocalFile`）。
- **主题联动要广播**：`Theme.apply()` 只改 QSS，管不到自绘控件与 `QChart` —— 指标板在 paint 时实时读
  `Theme.palette()`（切主题后 `repaint()` 即可），折线图要 `QChart.setTheme(ChartTheme.dark/light)`，
  且 `setTheme` 会**重排系列配色**，必须再 `update(metrics)` 把显式折线色盖回去。
- **`QTimer` 没有 `isActive()`**（只有 `start/stop`），运行状态得自己记。
- **告警会与"零增长"断言打架**：告警惰性创建 Toast/提示音，而静态 Toast 在**没有事件循环**的自测
  环境里不会自行关闭 → M2 的 50 轮零增长断言会看到 +4 条目。解法是给告警加 `setEnabled(false)`
  在量数据链路时隔离掉（量完恢复），而不是放宽阈值。
- soak 长跑的三条探针：`jsonHeapLiveCount()`（G8 的 JSON 堆对象）、`aliveObjectCount()`（G14 的
  QObject 存活表）、采样/轮询计数；配合外部采样进程 `WorkingSet64` 就能覆盖"连续运行内存平稳"。

**图表 / 提示 / 退出（用户反馈修复批次实测）**

- **`QChart.createDefaultAxes()` 不按数据算范围**（Qt 6.9.1 实测：空数据/3 点/4 点都是 `[0..1]`）
  → 症状是"`series.count() > 0` 但图上一条线也没有"。必须手动 `chart.addAxis(axis, Alignment.Bottom.value)`
  + `series.attachAxis(axis)` + `axis.setRange(min, max)`；多量纲指标（℃ / % / hPa）各建一条 y 轴。
  自测要断言 **`QValueAxis.min()/max()` 读回值**，而不是自己记的点数。
- **轻提示的位置基准是锚点控件**：`Toast.setDefaultAnchor(Some(window))`；不设就落到整块屏幕上（离应用很远）。
- **浮层必须 `WA_QuitOnClose=false`**：否则提示还开着时关主窗口，"最后一个窗口关闭即退出"不触发 → 进程不退、后台定时器继续跑。
- **仓颉侧 `QMainWindow.close()` 是"直接 delete"、不发 Close 事件** → 关窗钩子只在真实点「×」时走。
  因此定时器/回调**必须自检宿主**：用包装的 `isValid()`（`close()` 会 `untrackObject`，裸指针 + `isObjectAlive`
  会误判"还活着"），宿主没了就停表——否则会去刷已析构的 QLabel 并抛「底层 Qt 对象已失效」中断应用。
- **半透明分层窗口抓不到截图**：卡片是 `WA_TranslucentBackground` 的无边框窗口，BitBlt 类截屏（`CopyFromScreen`）
  抓不到它；判断"是否显示"用 `Toast.isVisible()`（问窗口系统）而不是截图比对。
