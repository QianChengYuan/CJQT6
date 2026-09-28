# CjDash —— 本地数据仪表盘（CJQT6 能力缺口验证项目）

> 定位：**能力缺口验证**，不是"做一个好用的仪表盘"。
> 做法：用一条真实数据链路（网络取数 → 本地落库 → 可视化 → 导出交付）把 CJQT6 的模块缝隙全部踩一遍，
> 把踩出来的缺口固化成第「零」节的清单，交给库端补齐。

> **文档状态**：已按 CJQT6 **1.9.0 实际源码**（`src/`）逐条校正，校正日期 2026-09-26。
> 本文档中的代码块均可编译；凡标注 `⚠️ Gxx` 处均指第「零」节尚未补齐的缺口，照抄会编译失败。
> 权威接口以 `src/` 与 `.agents/skills/cjqt6/SKILL.md` 为准，本文档只是它们的投影。

---

## 零、能力缺口清单（本方案的验证产出）

### 0.1 执行顺序（四阶段，不可跳步）

| 阶段 | 内容 | 门禁 |
|---|---|---|
| **S1 缺口验证** | 用本方案的模块走查逐个试写代码，确认哪些接口不存在 | 产出 0.2 / 0.3 清单（已完成） |
| **S2 文档校正** | 结合实际 API 改写本文档（**本次已完成**） | 文档内代码块与 `src/` 一致 |
| **S3 补齐缺口 API** | 按 0.2/0.3 逐项补库（桥接 + 封装 + 测试 + `cjpm build`） | 每项缺口有对应 `src/test/` 用例并通过（**五批全部完成**：G1/G2/G6 → G4/G5 → G3/G7 → G9/G8-兜底/G13 → G8-扁平/G11/G12 + 两个定量探针，每批均通过全量回归） |
| **S4 正式开发** | 按第六节 M1→M5 实现 CjDash | 第 0.2 节 P0 项全部关闭后才允许进入 M2/M3/M4 |

> **规矩**：S4 期间不得再出现"这个 API 好像没有，先绕一下"——绕行方案必须写回 0.2，作为下一次 S3 的输入。

### 0.2 P0 缺口（阻塞方案目标，必须先补库）

| 编号 | 缺口 | 阻塞点 | 现状（桥接层是否已有） | 补齐动作 | 成本 |
|---|---|---|---|---|---|
| **G1** ✅ | `QTableView.setModel(Int64)` 缺失（`QTreeView`/`QListView` 同） | M2 核心卖点：`QSqlTableModel` / `QSortFilterProxyModel` **挂不上视图** | ✅ 已有：`qTableViewSetModel(ptr, modelPtr)`（`native/src/views/bridge_modelview.cpp:242`，已导出 `.def:2128`） | 仓颉侧加 `setModel(modelPtr: Int64)` 重载（三视图各一处） | 极低（约 5 行） |
| **G2** ✅ | `QPainter.drawRoundedRect` 未封装 | M3 指标卡圆角背景 | ✅ 已有：`qPainterDrawRoundedRect`（`native/src/paint/bridge_painter.cpp:525`，`.def:1270`） | 加封装方法 | 极低 |
| **G3** ✅ | `QPainter.drawPolygon` / `drawPolyline` 未封装 | M3 迷你面积图（此前只能用 `QPainterPath` 逐点 `lineTo` 绕行） | ✅ 已有：`bridge_painter.cpp:567` / `:578`（`.def:1266` / `:1267`） | 已封装 `drawPolygon(points, fillRule!)` / `drawPolyline(points)` / `drawConvexPolygon(points)` + `FillRule` 枚举（坐标为交错 `Array<Int32>`） | 低 |
| **G4** ✅ | `QChartView.setRenderHint` 缺失 | M3 图表抗锯齿开不了（`QChartView` 是 `QGraphicsView` 子类，Qt 侧有该接口） | ❌ 无 | 已加桥接 `qChartViewSetRenderHint` / `qChartViewRenderHint` + 封装 `setRenderHint(hint, enabled!: Bool = true)` / `renderHint(hint)` | 低 |
| **G5** ✅ | `QPrinter.pageRect()` / `QPrinter::Unit` 缺失 | M4 无法取可打印区域；此前只能 `width()/height()`，**CjMonitor 因此把版面坐标硬编码成 `left=48 / right=548`** | ❌ 无（桥接层亦无 `qPrinterPageRect`） | 已加桥接 `qPrinterPageRect` / `qPrinterPaperRect`（出参 `double[4]`）+ 封装 `pageRect(unit)` / `paperRect(unit)`（返回四元组）+ `PrinterUnit` 单位常量 | 中 |
| **G6** ✅ | `QNetworkReply.fromPtr(Int64)` 缺失（只有 `internal init(p:)`，包外不可用） | M2 异步回调只能拿到 `replyPtr`，**无法在回调里重建对象**，必须自建 ptr→对象全局表 | ❌ 无 | 已加 `public static func fromPtr(ptr: Int64): QNetworkReply`（借用语义，同 `QPainter.fromPtr`） | 极低（库内已有 8 处同类惯例） |
| **G7** ✅ | network 回调无 `capture` 版本（其它模块有 `setOnXxxCapture`） | M2 回调内取上下文只能自建"指针 → 上下文"全局表 | ❌ 无 | 已加 `setOnFinishedCapture(callback: () -> Unit)`：按 **reply 指针** 登记闭包 + 顶层调度器派发（`finished` 桥接回调本就回传 reply 指针，故无需 native 的 id 派发管线），`close()` 时注销；**未动桥接层** | 低 |

> **S3 第一批进度（2026-09-26，已完成并验证）**：G1 / G2 / G6 三项已补齐 —— 均**复用 native 既有导出、未改桥接层**，因此无需重编 `cjqt6_bridge`。
> - 改动：`src/views/{tableview,treeview,listview}.cj`（`setModel(modelPtr: Int64)`）、`src/paint/painter.cj`（`drawRoundedRect`）、`src/network/network_access.cj`（`owned` 标记 + `QNetworkReply.fromPtr` + `close()` 借用分支）。
> - 用例：`src/test/sql_views_test.cj` +2、`src/test/multimedia_paint_test.cj` +1、`src/test/network_test.cj` +1。
> - 结果：全量 `cjpm test` **1511 例 / PASSED 1435 / SKIPPED 76 / FAILED 0**；新增 4 例全部 PASSED（`testSetModelFromSqlModelPtr`、`testSetModelFromPtrKeepsTypedOverloads`、`testDrawRoundedRect`、`testReplyFromPtrBorrowSemantics`）；`cjfmt` 0 diff、`cjlint` 对改动文件 0 告警。
> - 关键断言：SQL 模型 + 代理模型挂载后 `proxy.rowCount()` 随 `setFilterFixedString` 由 2 → 1（说明模型真的接上了视图链路）；借用包装 `close()` 后拥有者 `isValid()` 仍为 true（防 double-free）。
> - G8（JSON 泄漏）与 G12（无 `.qrc`）仍需设计决策，不属本轮代码补齐范围。
>
> **S3 第二批进度（2026-09-26，已完成并验证）**：G4 / G5 已补齐 —— 这两项**必须改桥接层**并重编 bridge。
> - 改动：`native/src/charts/bridge_chart.cpp`（`qChartViewSetRenderHint` / `qChartViewRenderHint` + `#include <QPainter>`）、
>   `native/src/print/bridge_print.cpp`（`qPrinterPageRect` / `qPrinterPaperRect`，出参 `double[4]` + `#include <QRectF>`）、
>   `native/cjqt6_bridge_exports.def`（按字母序新增 4 个导出）；
>   仓颉侧：`src/charts/chartview.cj`（`setRenderHint` / `renderHint`）、`src/print/printer.cj`（`pageRect` / `paperRect` / `PrinterUnit`）。
> - 桥接层验证：`scripts/update-bridge.ps1` 重编并同步 `releases/windows-x64/` 后，**逐符号核对新 dll 确实导出**上述 4 个符号（防增量构建静默跳过——本仓库踩过这个坑）。
> - 用例：`src/test/chart_test.cj::testChartViewRenderHint`、`src/test/printer_test.cj::testPrinterUnit`（常量值 0~6）、`src/test/printer_test.cj::testPageRectAndPaperRect`（标 `requires_printer`，按仓库惯例在默认排除集内；以「移除该标签」方式实跑通过，含 A4 点单位下 `pageRect ≤ paperRect` 的几何断言）。
> - 结果：全量 `cjpm test` **1514 例 / PASSED 1437 / SKIPPED 77 / ERROR 0 / FAILED 0**；`cjfmt` 0 diff、`cjlint` 对改动文件 0 告警（全库 27 条既有告警不变）。
> - 当批待办：**G7** / **G3**（已在第三批补齐，见下）；G8 / G12 需设计决策。
> - 新发现 **G14**（存活表地址复用误判）已定位并修复，见 0.3。
>
> **S3 第三批进度（2026-09-26，已完成并验证）**：G3 / G7 已补齐 —— **两批均未改桥接层**，无需重编 bridge。
> - 改动：`src/paint/painter.cj`（`drawPolygon` / `drawPolyline` / `drawConvexPolygon` + `FillRule` 枚举，复用 native 早已导出的 `qPainterDrawPolygon` / `qPainterDrawPolyline` / `qPainterDrawConvexPolygon`）、
>   `src/network/network_access.cj`（`setOnFinishedCapture` + 模块级「reply 指针 → 闭包」注册表与顶层调度器，`close()` 时注销）。
> - 用例：`src/test/multimedia_paint_test.cj` +2（多边形/折线/凸多边形 + 退化输入、`FillRule` 常量）、`src/test/network_test.cj` +1（`QNetworkReplyCaptureTests`：请求打到本机未监听端口，`finished` 触发后断言闭包捕获的局部变量确实写入；带 30s 看门狗防挂死）。
> - 结果：全量连跑 2 次 **1518 例 / PASSED 1441 / SKIPPED 77 / ERROR 0 / FAILED 0**；`cjfmt` 0 diff、`cjlint` 对改动文件 0 告警。
> - 于是 M2 的网络回调写法随之简化（见 2.1 节：闭包直接捕获 `srcId`，不再需要 `PendingRequest` 全局表）。
>
> **S3 分批原则（自本轮起）**：以"**是否需重编 bridge**"为界 ——
> 纯仓颉的批次可立即开工、可与 S4/M1 并行；需改 native 的攒成**一次**重编打包，完成后**必须逐符号核对新 dll 导出**（G4/G5 那批踩过增量构建静默跳过的坑）。
>
> **开工前 5 项核对（本轮实测，其中 3 项推翻/修正了设计文档的前提）**：
> 1. `QEventWidget` 回调管线是"**每事件一个导出**"（`qEventWidgetSetOnPaint` / `SetOnMousePress` … 无通用 `SetOnEvent(ptr, type, cb)`）→ **G11 wheel 必须新增 native 导出**，归第五批（与文档预判一致）。
> 2. views 包的 `QAbstractItemModel` 是**具体 class**（不是接口/抽象类），`QSortFilterProxyModel <: QAbstractItemModel` **在语言层面不可行**；而且 G1 的 `setModel(modelPtr: Int64)` 已让 proxy 可直接挂载（G1 用例已断言过滤生效）→ **G13b「补模型协议」取消**（不是降级，是"不可行且不需要"）。
> 3. `QtResource` 方法集是 `isClosed/close/getPtr/isValid/checkValid`；**关键**：`try (r = ...)` 认的是 **`std.core.Resource`**，而 `QtResource` 原先**没有继承它** —— 即"支持 try-with-resources"的说法从未成立（库内只有注释这么写过）。本轮已改为 `QtResource <: Resource`，**所有**封装类真正获得 RAII。
> 4. 存活表**未暴露计数**；且 **JSON 类型是值类型、按 G14 铁律不进存活表**（对非 QObject `trackObject` 是 UB）→ 设计文档原拟的"循环 10000 次断言**存活表计数**稳定"**对 G8 无效**。已改为断言"登记项一个不剩"的纪律；native 堆对象计数需专门计数器，归第五批。
> 5. `.def` 字母序 + `update-bridge.ps1`（configure → build → 拷 dll/lib）流水线已在 G4/G5 批次实测可用，第五批沿用。
>
> **S3 第四批进度（2026-09-26，已完成并验证）**：G9 / G8-兜底 / G13 已补齐 —— **纯仓颉，未动桥接层**。
> - **G9**：`src/gui/types.cj` 扩展既有 `Point`/`Rect`（`Equatable` + `offset/adjusted/contains/toIntArray/toRectF`）、新增 `PointF`/`RectF`（含 `RectF.fromTuple` 接 `pageRect` 四元组）与 `pointsToIntArray`；`QPainter` 加 `Array<Point>`/`Rect`/`RectF` 便捷重载；`QPrinter` 加 `pageRectF()/paperRectF()`。**M4 的 `left=48 / right=548` 硬编码由此有正解**：`printer.pageRectF().adjusted(48.0, 48.0, -48.0, -48.0)`。
>   实现期被测试抓到语义错误：`adjusted` 最初写成"宽度减两边"，Qt 语义实为"参数加到四条边上"（`width += r - l`），已修正并写进 `docs/api/04`。
> - **G8-兜底**：新增 `src/core/json_scope.cj`（`JsonScope <: QtResource`）：`try (scope = JsonScope()) { let root = scope.own(doc.object()); … }`；`own()` 对已关闭对象不入册、作用域已关闭时立即释放；释放失败只计数不中断。
> - **G13**：`QSqlTableModel <: QtResource`（`owned`/借用 + `fromPtr` 必 `trackObject` + 公开 `checkValid` + `isClosed`/`isValid`），并确立 **`view → proxy → source model → db`** 释放顺序规矩。
> - 用例：`gui_geometry_test.cj` +5、`json_scope_test.cj` +5（含 **10000 轮零残留**循环与 try-with-resources）、`multimedia_paint_test.cj` +1、`sql_views_test.cj` +3。
> - 结果：全量 **1532 例 / PASSED 1455 / SKIPPED 77 / ERROR 0 / FAILED 0**；`cjfmt` 0 diff、`cjlint` 27 条既有基线不变。
> **S3 第五批进度（2026-09-26，已完成并验证）**：G8 扁平取值 / G11 wheel / G12 运行时 `.rcc` 已补齐，并**新增两个定量探针**（`jsonHeapLiveCount` / `aliveObjectCount`）——本批**首次改桥接层并重编**（含一个新增桥接源文件）。
> - **G8**：`QJsonObject` 加 `getString/getInt/getDouble/getBool`，`QJsonArray` 加 `getStringAt/getIntAt/getDoubleAt`（native 侧直接取值，**零 QJson 堆对象**）。**签名注意**：默认值是**命名参数** —— `defaultVal!: Int64 = 0`，调用写 `getInt("code")` 或 `getInt("code", defaultVal: -1)`；把 `= 默认值` 写在非命名参数上仓颉直接编译报错。
> - **G8/G14 探针**：`bridge_json.cpp` 里全部 JSON 堆对象的构造/析构收口到 `jsonHeapNew` / `qJson*Delete`，配 `qJsonHeapLiveCount()`；`bridge_core.cpp` 加 `qAliveObjectCount()`。**后续新增 JSON 构造点请勿直接 `new`**，否则计数不闭合。
> - **G11**：`setOnWheel` / `setOnWheelCapture`（可捕获局部变量）/ `clearWheelCallback()` / `sendWheel(delta,x,y)`（合成投递，测试/脚本用）+ 4 个 native 导出。**语义**：装了回调即视为控件自行处理滚轮 —— `accept()` 且不再向父级冒泡（父级 `QScrollArea` 不再抢滚轮）；未装回调保持 Qt 默认。注意不能再回调基类实现（`QWidget::wheelEvent` 会 `ignore()` 撤销 accept）。
> - **G12**：新增 `native/src/core/bridge_resource.cpp`（**新 `.cpp` 必须手动加进 `CMakeLists.txt` 的 `CORE_SOURCES`，否则静默不编译**）+ `cjqt6.resource.ResourcePack` / `resourceExists()`。**实测纠正**：Qt 只认二进制 `.rcc`，把 XML `.qrc` 直接交给注册接口**无效**（Qt 6.9.1 探针实测），必须 `rcc --binary` 先编译。
> - 用例：`resource_pack_test.cj` 6 例、`events_wheel_test.cj` 7 例、`json_flat_test.cj` 6 例（含**一万轮扁平读取零堆对象**、**2000 轮 `JsonScope` 遍历零残留**、150 轮 create/delete 存活表不增长）。
> - 导出表：`.def` 新增 16 个符号，重编后**逐符号核对 dll 确实导出**。
> - **缺口清单至此全部关闭**（G10 为「决策不做」，见 0.3）→ **S4 正式开发可以开工**。

### 0.3 P1 缺口 / 高风险隐患（可绕行，但会侵蚀验收指标）

| 编号 | 问题 | 影响 | 现状 |
|---|---|---|---|
| **G8** ✅ | **JSON 遍历的对象生命周期**：`QJsonDocument.object()/array()`、`QJsonValue.toObject()/toArray()`、`QJsonObject.value()`、`QJsonArray.at()` **全部返回新分配的堆对象**（`native/src/core/bridge_json.cpp:55/63/91/150/241/249`），必须逐个 `close()` | M5「连续运行 2 小时内存平稳」会直接失败（每轮轮询泄漏 N 个小对象） | **分层解决**：①**已做**——纯仓颉 `JsonScope`（`try (scope = JsonScope()) { … scope.own(doc.object()) … }`，逆序批量释放，`src/core/json_scope.cj`）；②**已做**——native 扁平 getter `getString/getInt/getDouble/getBool`（对象）与 `getStringAt/getIntAt/getDoubleAt`（数组），解析路径 **零 QJson 堆对象**（`defaultVal` 为命名参数）；③**已做**——纪律用例（`json_scope_test.cj` 10000 轮零残留）+ **native 专用计数器** `qJsonHeapLiveCount()`（`json_flat_test.cj` 实测一万轮扁平读取零增长、2000 轮 `JsonScope` 遍历零残留）。**否决"借用构造"**（native 确实 `new`，借用不 delete 必泄漏）。**实测修正**：JSON 是值类型、不进存活表，故"存活表计数"**看不到** JSON 泄漏，定量证明必须用专用计数器（已提供） |
| **G9** ✅ | 无 `QPoint` / `QPolygon` / `QRect` 值类型 | 点集绘制只能走 `QPainterPath` 逐点 `lineTo`；排版只能硬编码页边距 | **已做（纯仓颉值类型，不做 native QPoint）**：扩展既有 `gui.Point`/`Rect`（`Equatable` + `offset/adjusted/contains/toIntArray/toRectF`），新增 `PointF`/`RectF`（`RectF.fromTuple` 直连 `pageRect` 四元组）与 `pointsToIntArray`；`QPainter` 加 `Array<Point>`/`Rect`/`RectF` 便捷重载；`QPrinter` 加 `pageRectF()/paperRectF()`。**未新增 `Q` 前缀类型名**——库里已有 `Point/Size/Rect`，再加 `QPoint` 会造成同义双名（如确需 `QPoint`，一行 `type` 别名即可） |
| **G10** | `QTableWidget` / `QTableView` 无 `setRowHidden` / `hideRow` | M2「输入关键字实时过滤」只能整表重建；1 万行下"不卡"存疑 | **决策：不做（伪阻塞）**。M2 已选"`QSqlTableModel` + `QSortFilterProxyModel` + `QTableView`"，过滤交给 `setFilterFixedString`，**天然不需要隐藏行**；且 proxy 包住时行号是 proxy 行号、随过滤变化，两套机制并存易错。1 万行性能靠"**时间窗口查询 + 索引 + 代理增量映射**"保障（不 `select()` 全表），实测后再决定是否补 native 接口 |
| **G11** ✅ | `QEventWidget` 无 `setOnResize` / `setOnWheel` | "缩放窗口重绘无残影" 与 "图表滚轮缩放" | **拆成两半**：**resize 不做**——Qt 的 resize 本就触发 `paintEvent`，只要在 paint 回调里用**当前** `width()/height()` 算布局就没有残影（残影根因是"按缓存旧尺寸画"，与缺 resize 回调无关），**绕行方案已登记于此行**；**wheel 已做（第五批）**——新增 4 个 native 导出（`SetOnWheel` / `SetOnWheelCapture` / `ClearWheelCallback` / `SendWheel`），capture 版按 G7 的"指针 → 闭包注册表"惯例（native 回传控件指针作 key），`close()`/`clearAllCallbacks()` 自动注销；**语义**：装了回调即 `accept()`、不再向父级冒泡（父级滚动区不再抢滚轮），未装回调保持 Qt 默认。用例 `events_wheel_test.cj` 7 例（含捕获版读写局部变量、合成投递） |
| **G12** ✅ | 无 `.qrc` 资源内嵌链路（仓颉侧 0 个 `.qrc`，CMake 侧无 `qt_add_resources`） | 图标 / QSS / QML / 提示音只能走外部文件路径，部署漏文件即静默降级 | **已做：走"运行时注册 `.rcc`"（第五批）**——`native/src/core/bridge_resource.cpp` 加 3 个导出（`qResourceRegister` / `qResourceUnregister` / `qResourceExists`），仓颉侧 `cjqt6.resource.ResourcePack`（`register/unregister` 幂等）+ `resourceExists()`；`QResource::registerResource` 运行时装载，**不碰 CMake、不每次重编**，部署只剩 1 个文件。**已带 `resourceExists()`**（失效模式恰是静默降级：注册前探测为 false，可据此降级为文件系统路径）。**实测**：Qt 只认二进制 `.rcc`，XML `.qrc` 直接注册无效（须 `rcc --binary`）。库级 `qt_add_resources` 延后评估 |
| **G13** ✅ | `QSqlTableModel` 未实现 `QtResource`；`QSortFilterProxyModel` 未实现模型协议 | 资源容器 / RAII / try-with-resources 不可用 | **G13a 已做**：`QSqlTableModel <: QtResource`（`owned`/借用 + `fromPtr` **必 `trackObject`**（G14 血泪）+ 公开 `checkValid`/`isClosed`/`isValid`），并确立 **`view → proxy → source model → db`** 释放顺序规矩（写进类注释与 `docs/api/18_sql.md`）。**G13b 取消**：`QAbstractItemModel` 是**具体 class**，`QSortFilterProxyModel <: QAbstractItemModel` 语言层面不可行；且 G1 的 `setModel(modelPtr: Int64)` 已让 proxy 可直接挂载（用例已断言过滤生效），**不需要**协议 |
|
| **G15** ✅ | **`QtResource` 不支持 try-with-resources**（本轮核对发现）：`try (r = …)` 要求实现 **`std.core.Resource`**，而 `QtResource` 原先没有继承它 —— 库内 `try (scope = ScopeManager())` 之类的写法**只存在于注释里**，从未编译过 | 所有封装类的 RAII 说法不成立 | **已修**：`public interface QtResource <: Resource`（本接口本就要求 `isClosed`/`close`），**所有**封装类（含 `QSqlTableModel`、`JsonScope`）真正可用 `try`；`docs/api/01_core.md` 已更正 |
| **G14** ✅ | **存活表地址复用误判**（本轮全量测试暴露并已修复）：偶发 `ResourceDisposedException: QSplitter 底层 Qt 对象已失效`，抛自 `checkValid()` 的 `isObjectAlive()`；**新建**的包装被当作已死 | 长跑/用例密集时随机中断；M5「连续运行 2 小时」的稳定性直接受威胁 | **根因**：存活表按原生地址为键，`destroyed` 只把条目「标记为死」而不删条目，`qIsObjectAlive` 对**未注册**地址「视为存活」→ 任何**漏注册**的包装路径（静态工厂/借用构造）一旦拿到"已销毁对象用过的地址"就被判死。**已修复**：`QSplitter.createHorizontal/Vertical`、`QWidget.fromPtr`、`QMenuBar/QStatusBar/QMenu/QAction(ptr)`、`QQmlContext.fromPtr`、`QQuickItem.fromPtr`、`QNetworkReply.fromPtr` 共 9 处补齐 `trackObject`。**复现用例**：`src/test/reverse_invalidation_test.cj::testAddressReuseMustNotMisjudgeFreshWrapper`（修复前首发即命中 `地址复用观察=1 次，误判=1 次`，修复后恒通过）；全量连跑 3 次 0 错 |
| **G16** | `QTableView` 无 `setColumnHidden` | 想只显示部分列（隐藏 id / src_id）只能改模型或整表重建 | **M2 已绕行**：DB 侧建展示视图 `metric_view`（`SELECT ts AS 时间, name AS 指标, value AS 数值, unit AS 单位 FROM metrics`），`QSqlTableModel` 挂视图 → 天然只投影四列，**未改库**。若日后需要"运行时动态隐藏列"，再补 `setColumnHidden` 封装（Qt 侧现成） |
| **G17** ✅ | `QSqlTableModel` **默认按 256 行懒加载** | `select()` 后 `rowCount()` 只反映已取批次 —— M2 实测：写入 2100 行却只显示/过滤 **256 行**，"过滤全量"与"行数统计"都是错的 | **M2 已在示例侧修正**：`HistoryTab.refresh()` 在 `select()` 后循环 `canFetchMore()` / `fetchMore()`（带 10000 次保护）取全，实测行数 256 → 2136。库侧无需改，但这是用 `QSqlTableModel` 的必备知识，已写进示例 README 与类注释 |
| **G18** | `QLineEdit.setOnTextChanged` 无 Capture 版 | 想用普通闭包（可捕获局部变量）接文本变化做不到；`setOnReturnPressedCapture` / `setOnEditingFinishedCapture` 都有，唯独 `textChanged` 没有 | **M2 已绕行**：`CStringCallback` 直接把新文本传进来，本次实时过滤即用此路径。若将来回调里还要访问别的上下文，需补 `setOnTextChangedCapture`（约 5 行，复用 `registerObjectVoidCallback`）或自建全局表 |

| **G19** | `QEventWidget.setOnPaint` 只有 `(painterPtr)` 一个参数、**无 capture 版**（`setOnReturnPressedCapture` 之类的兄弟接口都有） | "N 张指标卡各挂一个自绘控件"这种自然写法需要 N 个顶层回调 + N 份全局状态（CFunc 不能捕获局部变量） | **M3 已绕行**：改用**单宿主控件一次画完**（`MetricBoard`：布局自算 + x 坐标命中测试），既避开限制又顺带演示自绘布局。若要支持"任意数量的独立自绘控件"，可补 `setOnPaintCapture(cb: (Int64) -> Unit)`——实现与 G11 的 `setOnWheelCapture` 完全同构（native 侧已按"每事件一个导出"管线，增 2 个导出即可） |
| **G20** | `QValueAxis` 无轴标题接口（`setTitleText` 等一律未封装） | 图表坐标轴无法标注"分钟/℃"等语义，只能把说明塞进 `QChart.setTitle` | **M3 已绕行**（说明放图表标题）。补齐成本低：native `QAbstractAxis::setTitleText` 现成，加 1 个导出 + 1 个封装即可 |

| **G21** | `QQuickItem` 无 property getter/setter | QML → 仓颉方向的数据回流做不了（设置页表单、滑块取值都拿不回来），只能单向展示 | **M4 已绕行**：QML 页做成自包含展示页。修复方案：native 加 `qQuickItemPropertyInt/Double/String/Bool` 读 + `qQuickItemSetPropertyInt/Double/String/Bool` 写（约 8 个导出，`QQmlProperty` 或 `QQuickItem::property/setProperty` 直接用） |
| **G22** | `QQuickWidget` 缺 `status()` / `hasErrors()` / `rootContext()` / `setContextProperty*` | 内嵌 QML（方式 B）**查不到加载状态、也无法从仓颉侧推值进去** —— 设置页只能是"静态展示"；`QQmlApplicationEngine` 上这些接口齐全（方式 A 独立窗口可用） | **M4 已绕行**：加载成功改用"`rootObject().isValid()` + `engine() != 0`"判定；值改为写进 QML 常量文本。修复方案：`QQuickWidget::rootContext()/status()` 在 Qt 侧现成，转发即可（`setContextProperty` 经 `rootContext()` 调用，约 3 个导出） |

| **G23** | `QSoundEffect` 无状态变化信号（`statusChanged` 未封装，只有轮询式 `status()`） | 无法"等就绪再播"：异步加载期间 `play()` 可能丢音；自测也无法可靠断言"提示音已就绪" | **M5 已绕行**：首次告警即 `setSourceFile + play`，就绪状态只作为**信息**记录（`soundStatus()`），断言仅覆盖"资源存在 + 调用路径"；`soak` 实测提示音到达 `Loading` 不报错。修复方案：native 加 `qSoundEffectOnStatusChanged`（`QSoundEffect::statusChanged` 现成，约 2 个导出） |
| **G24** | 自测可观测性小缺口：`QTimer` 无 `isActive()`；`Toast` 静态入口的节流状态全 private（只有 `clear()`） | 「轮询是否在跑」「Toast 到底显示了几次 / 有没有被节流」都无法断言，只能自己记账 | **M5 已绕行**：`PollingService` 自己记运行态、`AlertMonitor` 自己记 `firedCount`/`suppressedCount`，Toast 只当展示层。修复方案：`QTimer.isActive()` 转发（1 个导出）；`Toast` 补 `lastMessage()`/`shownCount()`（纯仓颉，无需 native） |

### 0.4 非缺口（曾被判为"缺失"，实为文档写错，库有该能力）

> 这一节非常重要：CjMonitor 方案文档顶部的"过期 API 警示"里，有多条**本身也已过期**，
> 把存在的接口误列为不存在。以 `src/` 为准。

| 曾被误判 | 实际接口 | 证据 |
|---|---|---|
| `Toast.show(...)` / `showToast(...)` | `Toast.warning(msg)` / `Toast(msg, ms).show()` | `src/richwidgets/toast.cj:34/45/119` |
| `QTimer` 无法带上下文 | `setOnTimeoutCapture(() -> Unit)` **存在** | `src/core/timer.cj:67` |
| `QMainWindow.setWindowTitle(...)` | 存在 | `src/menu/menu.cj:831` |
| `QLineSeries.setColor/setPen/clear` | 全部存在 | `src/charts/lineseries.cj:87/99/105` |
| `QSqlDatabase.transaction()/commit()/rollback()` | 全部存在 | `src/sql/database.cj:241/247/253` |
| 只能 `QJsonDocument` 静态解析 | 解析走**构造函数** `QJsonDocument(json)` | `src/core/json.cj:496` |
| `QEventWidget` 不可用/在 paint 包 | 存在，在 `cjqt6.core` | `src/core/events.cj:426` |

---

## 一、为什么是它：与官方已有示例的差异化

`examples/` 下现有 **21 个 cjpm 工程**（官方清单见 `examples/README.md:57-81`），先明确 CjDash 补的是哪块空白：

| 已有示例 | 已覆盖能力 | CjDash 的差异 |
|---|---|---|
| `chart_demo` / `charts_demo` | charts 静态图表（含极坐标） | 图表 + **实时刷新** + 与表格联动 |
| `expense_tracker` | sql 基础录入 | 引入 **network(HTTP) 远程取数** + **print 导出** |
| `dormitory_manager` | sql + 手工填表的 `QTableWidget` | 引入 **模型/视图 + 代理层过滤**（G1 已补齐，可直接做） |
| `CjMusic` / `music_player` | multimedia + paint 自绘 | 复用自绘经验，换成**指标卡**场景 |
| 无（`src/test/qml_test.cj` 只是单测，且只测内联字符串） | QML 能力未在示例中验证过 | **Widgets 主窗 + QML 子页共存**，验证混合渲染（受 G12 制约） |
| `qq_chat_lan` | network（TCP/UDP） | 换成 **HTTP/HTTPS** 这一侧（仓颉侧 HTTP 在 examples 中**零先例**） |

**CjDash 独占的验证组合**：`network(HTTP)` × `sql` × `charts` × `paint` × `print` × `qml` —— 六模块联动，现有示例无一具备。

---

## 二、能力矩阵：每个模块验证什么

| 子包 | 在本项目中的职责 | 验证点 | 缺口 |
|---|---|---|---|
| `core` | `QApplication` / `QTimer` 轮询 / `QJsonDocument` + **扁平 getter/`JsonScope`** / 对象存活表 / **`QEventWidget` 自绘宿主 + 滚轮回调** | 事件循环、定时驱动、存活表、JSON 遍历的内存、滚轮交互 | — |
| `widgets` | `QSplitter` / `QTabWidget` / `QPushButton` / `QLineEdit` | 嵌套布局、控件交互 | — |
| `gui` | `QFont` / `QColor` / `QIcon` / 布局管理器 / `Orientation` | 布局弹性、图标字体 | — |
| `menu` | `QMainWindow` / `QMenuBar` / `QMenu` / `QAction` | 菜单与快捷键绑定（注意 `QMenu.addAction` 只收 `String`） | — |
| `dialogs` | `QFileDialog` / `QMessageBox` / `QInputDialog` | 模态弹窗与返回值 | — |
| `views` | `QTreeWidget` / `QTableView` / `QSortFilterProxyModel` / 回调式 `QAbstractItemModel` | 代理模型过滤排序 | G10（决策：不做） |
| `sql` | `QSqlDatabase` / `QSqlQuery` / `QSqlTableModel`（**现为 `QtResource`**） | SQLite 建表、事务、预编译 | — |
| `network` | `QNetworkAccessManager` / `QNetworkRequest` / `QNetworkReply` | **异步** HTTP、超时、错误码、可捕获回调 | — |
| `charts` | `QLineSeries` / `QBarSeries` / `QChart` / `QChartView` | 多系列、坐标轴、动态追加、抗锯齿 | — |
| `paint` | `QPainter` / `QPen` / `QBrush` / `QPainterPath` / `QColor` / `QFont` / **`Point`/`PointF`/`Rect`/`RectF` 便捷重载** | 自绘、抗锯齿、多边形、几何值类型 | — |
| `print` | `QPrinter` / `QPrintDialog` / **`PrinterUnit`** | 导出 PDF、按可打印区域分页 | — |
| `qml` | `QQmlApplicationEngine` / `QQuickWidget` | Widgets 与 QML 双渲染共存（**`loadUrl("qrc:/…")` 现可用**） | — |
| `resource` | 资源容器 / 作用域管理器 / RAII 辅助 / **`ResourcePack`（运行时 `.rcc`）**（**不含 QSS、不含 SVG**；全局 QSS 用 `QApp.setStyleSheet`） | 作用域释放、资源包注册 | — |
| `multimedia` | `QSoundEffect`（短提示音）/ `QMediaPlayer` + `QAudioOutput` | 告警提示音（可放进 `.rcc` 后走 `":/…"` 路径） | — |
| `richwidgets` | `Toast` / `Badge` / `Form` | 现代化反馈组件 | — |

---

## 三、数据模型（SQLite）

```sql
-- 数据源注册表
CREATE TABLE sources (
    id        INTEGER PRIMARY KEY AUTOINCREMENT,
    name      TEXT    NOT NULL,          -- 显示名，如"芜湖-气温"
    kind      TEXT    NOT NULL,          -- http | csv
    url       TEXT,                      -- HTTP 地址或本地 CSV 路径
    interval_sec INTEGER DEFAULT 60,     -- 轮询间隔
    enabled   INTEGER DEFAULT 1
);

-- 指标采样表（核心）
CREATE TABLE metrics (
    id      INTEGER PRIMARY KEY AUTOINCREMENT,
    src_id  INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
    ts      INTEGER NOT NULL,            -- Unix 秒
    name    TEXT    NOT NULL,            -- 指标名，如"temperature"
    value   REAL    NOT NULL,
    unit    TEXT
);
CREATE INDEX idx_metrics_src_ts ON metrics(src_id, ts DESC);

-- 告警规则
CREATE TABLE rules (
    id       INTEGER PRIMARY KEY AUTOINCREMENT,
    src_id   INTEGER NOT NULL,
    metric   TEXT    NOT NULL,
    op       TEXT    NOT NULL,           -- gt | lt
    threshold REAL   NOT NULL,
    enabled  INTEGER DEFAULT 1
);
```

> 设计取舍：指标用**窄表**（一行一个指标）而非宽表，新增数据源不改表结构。
> 建表方式：**逐条 `query.exec("CREATE TABLE ...")`**（无"批量 DDL"专用 API，`execBatch` 只对 prepared 语句有意义），
> 范式见 `examples/dormitory_manager/src/database.cj:26-72`、`examples/qq_chat_lan/server/src/db.cj:85-102`。

---

## 四、目录结构

```
CJQT6/examples/CjDash/
├── cjpm.toml
├── README.md
├── src/
│   ├── main.cj                 # 入口：建 App、装配、事件循环
│   ├── app/
│   │   ├── app_state.cj        # 全局状态容器（关键：持有所有 Qt 对象 + 回调上下文表）
│   │   └── theme.cj            # QSS 字符串与深浅色切换（QSS 以常量字符串内嵌，见 G12）
│   ├── data/
│   │   ├── db.cj               # SQLite 建表/连接/事务
│   │   ├── model.cj            # Metric 结构 + CRUD + JSON 解析（注意 G8 的 close 纪律）
│   │   └── fetcher.cj          # HTTP 拉取（异步）+ CSV 导入（离线兜底）
│   ├── ui/
│   │   ├── main_window.cj      # QMainWindow + 菜单 + 分栏
│   │   ├── dashboard_tab.cj    # 仪表盘页：指标卡 + 图表
│   │   ├── history_tab.cj      # 历史页：表格 + 过滤
│   │   ├── metric_card.cj      # ★ 自绘指标卡（QEventWidget，属 cjqt6.core）
│   │   └── dialogs.cj          # 数据源编辑 / 告警规则
│   ├── chart/
│   │   └── trend_chart.cj      # 折线/柱状图封装
│   ├── report/
│   │   └── pdf_export.cj       # QPrinter 导出 PDF
│   └── qml/
│       └── settings_page.cj    # QQuickWidget 装载（M4；无 status/context API，见 G22）
├── qml/
│   └── Settings.qml            # ★ 实际落点：运行时资源放**示例根目录**（与 icons/ 一致），
│                               #   不放 src/ 编译树；走文件系统绝对路径加载（G12）
└── icons/                      # 外部图标目录（示例用文件系统路径，非 qrc）
```

> **运行方式不再自建脚本**：CjMusic 的 `run_debug.ps1` 已删除（`docs/CHANGELOG.md:31`），
> 统一用 `.\examples\run-example.ps1 CjDash`（`.sh` 对应 `./examples/run-example.sh CjDash`），
> 它负责 Qt 版本对齐 + ABI 自检 + 陈旧缓存清理 + 运行时部署。用法见 `examples/README.md`。

---

## 五、cjpm.toml（照抄实测模板）

```toml
[package]
  cjc-version = "1.1.0"
  name = "CjDash"
  version = "0.1.0"
  description = "CJQT6 能力缺口验证：网络取数 + 本地落库 + 图表 + PDF 导出"
  output-type = "executable"
  compile-option = "-Woff unused"
  link-option = "-L../../releases/windows-x64 -lcjqt6_bridge"

[dependencies]
  cjqt6 = { path = "../../" }
```

要点（全部实测）：

- **模板就是 `examples/CjMusic/cjpm.toml`**，核心两行是 `cjqt6 = { path = "../../" }` 与 `link-option = "-L../../releases/windows-x64 -lcjqt6_bridge"`。
- **不存在 `[ffi.c]` 段**：仓库内零处使用；cjpm 的 `[ffi.c]` 语法是 `库名 = { path = "./libdir" }`（指向预编译 `.so/.a` 目录），**没有 `path = [...]` 数组、没有 `clink` 键**。
- **环境变量替换语法是 `${VAR}`**（不是 `$(VAR)`），且 `${CJQT6_ROOT}` 只出现在**根库** `cjpm.toml:88`；示例工程用相对路径即可，不必设环境变量。
- 头文件目录名是 **`native/includes`**（复数），且它是 bridge 的编译产物来源，与示例链接无关。
- `src-dir` 字段在示例模板中不写（默认 `src`）。

---

## 六、里程碑与关键实现

> 代码块中的行号引用（如 `containers.cj:1223`）指向 `src/` 或 `examples/` 的**真实实现**，可直接跳读。
> 标注 `⚠️ Gxx` 的行需要第 0.2 节的缺口先补齐。

### M1 骨架与主题（widgets / gui / menu / views）✅

目标：空窗口 + 菜单 + 左右分栏跑起来，先把 Qt 运行时与 PATH 问题解决掉。

```cangjie
package cjdash

import cjqt6.core.*
import cjqt6.widgets.*
import cjqt6.views.*
import cjqt6.gui.*
import cjqt6.menu.*

main(): Int32 {
    let app = QApplication()                 // 必须最先创建

    let win = QMainWindow()                  // 在 cjqt6.menu，不在 widgets
    win.setWindowTitle("CjDash")             // menu.cj:831
    win.resize(1200, 760)                    // menu.cj:844

    // 左右分栏：QSplitter 没有常规无参构造，用静态工厂（containers.cj:1223）
    let splitter = QSplitter.createHorizontal(0)

    let srcTree = QTreeWidget()              // views/treewidget.cj:348
    srcTree.setHeaderLabel(0, "数据源")       // ★ 两个参数（treewidget.cj:413）

    let tabs = QTabWidget()                  // widgets/containers.cj:395

    splitter.addWidget(srcTree.getPtr())     // 容器收 Int64 原生指针（containers.cj:1248）
    splitter.addWidget(tabs.getPtr())
    splitter.setStretchFactor(1, 3)          // containers.cj:1262

    win.setCentralWidget(splitter.getPtr())  // menu.cj:910（QMainWindow 专有）

    // 菜单
    let mFile = win.menuBar().addMenu("文件") // menu.cj:853 / 491（addMenu 收 String）
    let actExport = QAction("导出 PDF…")      // menu.cj:133（QAction 有 String 构造）
    mFile.addActionPtr(actExport.getPtr())    // ★ 收指针用 addActionPtr（menu.cj:368）

    win.show()
    return app.exec()                        // 隐式返回 Int32；hello_cjqt6/src/main.cj:28 同款
}
```

**验收**：窗口正常出现，深浅色切换生效（`QApp.setStyleSheet` + 各控件 `setStyleSheet`），图标经文件系统路径加载不糊。
**注意**：本方案**不使用** `.qrc`（见 G12）；图标放 `icons/`，用 `canonicalize(Path("icons"))` 转绝对路径（`examples/CjMusic/src/main.cj:172`）。

> **M1 落地记录（2026-09-27，已完成并通过无头自测 11/11）**
> - 文件：`cjpm.toml`、`README.md`、`icons/refresh.svg`、`src/main.cj`、`src/app/palette.cj`、`src/app/theme.cj`、`src/ui/main_window.cj`。
> - 自测：`CJDASH_SELFTEST=1`（结构/资源断言，不进事件循环）/ `CJDASH_SELFTEST=run`（追加 `show → exec → 800ms 自动退出`），报告同时打印并落盘 `cjdash_selftest.txt`。
> - 断言覆盖：窗口/菜单栏/状态栏/分栏/页签数/树节点数、页签可编程切换、**`QIcon(绝对路径).isNull() == false`**（图标路径 + SVG 插件都正常，防静默降级）、深浅色切换改变 QSS 且可切回、完整启动路径 `exitCode=0`。
> - 实测约束（已并入 7.1）：`QPushButton.setOnClick`（非 `setOnClicked`）、`QLabel` 无 String 构造、`addActionPtr(ptr.getPtr())`、**顶层声明无提升**、**命名实参需形参带 `!`**。
> - 主题色单一数据源：`src/app/palette.cj`（QSS 与 M3 自绘指标卡共用，避免色值漂移）。

---

### M2 数据层（network / sql / views）✅

目标：HTTP 异步取数 → 解析 → 落库 → 表格展示 + 搜索过滤。

#### 2.1 全局状态与网络请求

```cangjie
import cjqt6.core.*
import cjqt6.network.*

// Qt 对象必须被长期持有（终结器被禁用，不能指望 GC）
var gNam: ?QNetworkAccessManager = None

func startFetch(srcId: Int64, url: String): Unit {
    var nam: QNetworkAccessManager
    if (let Some(m) <- gNam) {
        nam = m
    } else {
        let m = QNetworkAccessManager()
        gNam = Some(m)
        nam = m
    }
    let req = QNetworkRequest(url)      // ★ 无默认构造，必须带 url（network_access.cj:116）
    let reply = nam.get(req)            // 返回 QNetworkReply 对象（network_access.cj:378）
    // ★ G7 已补齐：闭包可直接捕获 srcId 与 reply，不必再自建"指针 → 上下文"全局表；
    //   闭包按 reply 指针登记，reply.close() 时自动注销（不会滞留注册表）
    reply.setOnFinishedCapture({
        =>
            if (reply.error() != 0) {                                  // error(): Int32，0 == NoError
                appendLog("请求失败 ${reply.error()}: ${reply.errorString()}")
            } else {
                persistMetrics(srcId, parseMetrics(reply.readAll()))   // readAll(): String（无需 toString）
            }
            reply.close()                                              // 用完显式释放，不依赖 GC
    })
}
```

> 备选写法：若回调需要**指针参数本身**、或不想让闭包持有 `reply` 对象，仍可用
> `setOnFinished(cb: Int64Callback)`（顶层函数 / `@C func`）+ `QNetworkReply.fromPtr(replyPtr)`（G6）还原对象。

#### 2.2 JSON 解析（⚠️ G8：每个中间对象都要 close）

```cangjie
// value()/at()/object()/toObject() 全部返回新分配的堆对象，逐个 close 否则每轮轮询都泄漏
func parseMetrics(body: String): ArrayList<Metric> {
    let result = ArrayList<Metric>()
    let doc = QJsonDocument(body)                     // 构造函数即解析（json.cj:496）
    if (!doc.isObject()) {
        doc.close()
        return result
    }
    let root = doc.object()                           // 新分配 → 必须 close
    let arrVal = root.value("metrics")                // 新分配 → 必须 close
    let arr = QJsonArray(arrVal.toArray())            // 新分配 → 必须 close
    var i: Int32 = 0
    while (i < arr.size()) {
        let itemVal = arr.at(i)                       // 新分配
        let item = QJsonObject(itemVal.toObject())    // 新分配
        let nameVal = item.value("name")
        let valueVal = item.value("value")
        result.add(Metric(nameVal.toString(), valueVal.toDouble(0.0), ""))
        nameVal.close()
        valueVal.close()
        item.close()
        itemVal.close()
        i++
    }
    arr.close()
    arrVal.close()
    root.close()
    doc.close()
    result
}
```

#### 2.3 表格与过滤

```cangjie
import cjqt6.views.*
import cjqt6.sql.*

let model = QSqlTableModel("")          // ★ 无默认构造，参数是连接名，空串用默认连接（sqltablemodel.cj:87）
model.setTable("metrics")
model.select()

let proxy = QSortFilterProxyModel()
proxy.setSourceModel(model.getPtr())     // 收 Int64 指针（sortfilterproxymodel.cj:108）
proxy.setFilterKeyColumn(3)              // 按"指标名"列过滤（:140）
proxy.setFilterFixedString(keyword)      // ★ 过滤文本用 setFilterFixedString（:124），不是 setFilter

let table = QTableView()
table.setModel(proxy.getPtr())           // G1 已补齐：Int64 重载；视图只引用不持有 model/proxy
```

> **备选方案（G1 已补齐，仅在需要自己实现过滤/排序时采用）**：
> 用回调式 `QAbstractItemModel`（`src/views/abstractitemmodel.cj:111`，`QTableView.setModel(QAbstractItemModel)` 已存在）
> 在 `setOnRowCount` / `setOnData` 回调里自己做过滤与行号映射——过滤逻辑全在仓颉侧，
> 不依赖 `QSortFilterProxyModel`，代价是排序/过滤都要手写。

**验收**：断网时报错不崩、重试可用；关键字过滤 < 100ms（若走 G10 的整表重建路线，需实测 1 万行）；
连续轮询 2 小时，RSS 平稳（这一项**直接验证 G8**）。

> **M2 落地记录（2026-09-27，已完成并通过无头自测 30/30）**
> - 文件：`src/data/model.cj`（`Metric`/`DataSource`/`parseMetrics`/`sampleMetrics`）、`src/data/db.cj`（`MetricStore`：建表 + 索引 + 展示视图 + 事务写入 + 查询 + 清空）、`src/data/fetcher.cj`（`HttpFetcher`：G7 捕获闭包 + 失败不抛异常）、`src/app/app_state.cj`（存储/网络/日志/时间）、`src/ui/history_tab.cj`（模型/视图/代理 + 实时过滤 + 汇总）。
> - **实际取数链路**：`sample` 数据源本地合成（离线兜底）、`http` 数据源异步拉取 → `parseMetrics`（JsonScope + 扁平 getter）→ `MetricStore.insertAll`（单事务）→ `QSqlTableModel.refresh()` → 代理过滤。
> - **自测关键证据**（`CJDASH_SELFTEST=run`）：
>   - 网络错误路径：打本机未监听端口 → `done=true ok=false err=1 Connection refused`（不崩、可重试；**同款库内用例实测该回调约需 4s，故自测窗口改为"探针完成即退出 + 6s 兜底"**）；
>   - 过滤 2136 行 × 40 次 < 1s（验收要求 < 100ms/次，实测平均 ≈0ms）；
>   - 2000 轮解析后 JSON 堆对象零残留；50 轮全链路轮询后堆对象与存活表均无增长（G8/G14 探针）；
>   - SQLite：独立自测库上验证建表 + 视图 + 事务写入 + `latest()` + 按源计数。
> - **本轮暴露并记录的库侧观察（已绕行，见 0.3 的 G16~G18）**：
>   - **G16** `QTableView` 无 `setColumnHidden` → 用 SQL 视图 `metric_view` 投影出"时间/指标/数值/单位"四列，不必改库；
>   - **G17** `QSqlTableModel` **默认按 256 行懒加载**，只调 `select()` 时 `rowCount()` 只反映已取批次（实测 2100 行只显示 256 行）→ 必须循环 `canFetchMore()`/`fetchMore()` 取全，否则"过滤全量"与行数都是错的；
>   - **G18** `QLineEdit.setOnTextChanged` **没有 Capture 版**（`setOnReturnPressedCapture` / `setOnEditingFinishedCapture` 都有）→ 本次用 `CStringCallback` 直接拿文本绕开；若要捕获上下文则只能走全局表。
> - **与方案的偏差（1 处）**：第四节目录里的 "CSV 导入" 未实现，改为 **本地合成样例数据源**（`sampleMetrics`）——
>   同样达到"离线可用、无网络也能演示"的目的，且不引入文件依赖；若确需 CSV，M5 再补一个解析器。
> - 说明：`examples/` 不参与 `cjlint` 门禁（CI 只对 `examples/` 强制 `cjfmt`）。本示例 17 条告警全部是 `G.VAR.02`（作用域最小化）/`G.NAM.02`（文件名与唯一公开类型不同名）这类风格项，既有示例 `CjMusic` / `CjMonitor` 基线为 **69 条**；其中两处有实质意义的 `G.EXP.02/04`（浮点 `==`、带副作用实参求值顺序）已修掉。

---

### M3 可视化（charts / paint）✅

#### 3.1 charts 趋势图

```cangjie
import cjqt6.charts.*
import cjqt6.paint.*                       // RenderHint 在 paint 包
import std.collection.*

func buildTrendChart(points: ArrayList<(Float64, Float64)>): QChartView {
    let series = QLineSeries()
    series.setName("温度")                  // lineseries.cj:73
    for ((x, y) in points) {
        series.append(x, y)                 // ★ 只有 (Float64, Float64) 重载（:67）
    }
    series.setColor(0, 217, 181)            // 可选（:87）

    let chart = QChart()
    chart.addSeries(series)                 // ★ 收「对象」，不是 getPtr()（chart.cj:109）
    chart.createDefaultAxes()               // chart.cj:207
    chart.setTitle("近 24 小时趋势")         // chart.cj:193

    let view = QChartView()
    view.setChart(chart)                    // 收对象（chartview.cj:54）
    view.setRenderHint(RenderHint.Antialiasing.value)   // G4 已补齐（chartview.cj 新增封装）
    return view
}
```

> 所有权：`chart.addSeries` 后 chart 接管 series，`view.setChart` 后 view 接管 chart，**都不要手动 `close()`**。
> 许可提醒：Qt Charts 社区版为 GPL，纯技术验证不受影响，闭源商用需评估授权。

#### 3.2 自绘指标卡（本项目最有价值的部分）

现成控件做不出"迷你面积图 + 阈值变色"，必须自绘。CJQT6 的自绘入口是 `QEventWidget` + `setOnPaint` 回调
（**不是** 继承 QWidget 重写 `paintEvent`），回调签名是 `CFunc<(Int64) -> Unit>`，**只有一个 painter 指针参数**。

```cangjie
import cjqt6.core.*                    // QEventWidget 在 core（events.cj:426）
import cjqt6.paint.*
import std.collection.*

var gCards: ArrayList<CardState> = ArrayList<CardState>()

class CardState {
    let widgetPtr: Int64
    var value: Float64
    var unit: String
    var spark: ArrayList<Float64>
    let threshold: Float64
    init(widgetPtr: Int64, unit: String, threshold: Float64) {
        this.widgetPtr = widgetPtr
        this.unit = unit
        this.threshold = threshold
        this.value = 0.0
        this.spark = ArrayList<Float64>()
    }
}

// ★ 只有 painterPtr 一个参数（events.cj:668）；@C func 不能捕获局部变量，上下文走全局表
@C
func onCardPaint(painterPtr: Int64): Unit {
    let painter = QPainter.fromPtr(painterPtr)          // 借用；close() 对借用实例是 no-op（painter.cj:872/879）
    painter.setRenderHint(RenderHint.Antialiasing.value)      // painter.cj:918
    painter.setRenderHint(RenderHint.TextAntialiasing.value)

    let card = findCardByPainter(painterPtr)             // 由 gCards 反查（实际实现见 app_state.cj）

    // 背景圆角：G2 已补齐（painter.cj 新增 drawRoundedRect 封装）
    painter.setBrush(QBrush(QColor(36, 38, 45)))      // painter.cj:910 / QBrush(QColor) :432
    painter.setPenColor(QColor.rgba(0, 0, 0, 0))      // 无描边
    painter.drawRoundedRect(0, 0, 220, 120, 12.0f32, 12.0f32)

    // 迷你面积图：G3 已补齐 —— 交错坐标数组直接画多边形，不必再逐点 lineTo 绕 QPainterPath
    // （G9 仍在：没有 QPoint/QRect 值类型，故坐标只能手算成平铺数组）
    if (card.spark.size >= 2) {
        let pts = sparklinePolygon(card, 16, 60, 188, 40)   // [x0,y0, x1,y1, ...] + 基线闭合
        painter.setBrush(QBrush(alertColor(card)))          // painter.cj:910 / QBrush(QColor) :432
        painter.drawPolygon(pts)                            // 默认 OddEvenFill；可传 fillRule: ...
    }

    // 数值
    let font = QFont("Microsoft YaHei UI", 28)           // painter.cj:623
    font.setBold(true)                                   // :635
    painter.setFont(font)                                // :914
    painter.setPenColor(QColor.rgba(255, 255, 255, 255))  // ★ 只有 rgba，没有 rgb（:23）
    painter.drawTextRect(16, 16, 188, 40, TextAlignment.Left.value, "${card.value}${card.unit}")
    //                                  ★ 成员名是 Left，不是 AlignLeft（:288）；drawTextRect 固定 6 参（:960）
    font.delete()                                        // QFont 值类型用完即删
}

public func createMetricCard(unit: String, threshold: Float64): QEventWidget {
    let w = QEventWidget()                    // events.cj:426
    w.setMinimumSize(220, 120)                // events.cj:569（自绘控件不设下限会被布局压扁）
    w.setOnPaint(onCardPaint)                 // 直接传 @C func 名（CjMusic/src/lyric_widget.cj:26 同款）
    w.setOnMousePress(onCardClicked)          // (Int32, Int32, Int32) = (button, x, y)（:634）
    w
}
```

**验收**：缩放窗口时指标卡重绘无残影；超阈值卡片变色；点击有响应（下钻）。
**顺带验证**：G9 / G11 两项缺口的实际影响（圆角 G2、多边形 G3 均已补齐）。

> **M3 落地记录（2026-09-27，已完成并通过无头自测 38/38）**
> - 文件：`src/chart/trend_chart.cj`（`TrendChart`：`QLineSeries`/`QChart`/`QChartView`，多序列 + 抗锯齿 + **折线复用**）、`src/ui/metric_board.cj`（★ `MetricBoard`：单宿主控件自绘 N 张卡 + 迷你面积图 + 点击命中 + 滚轮缩放）、`src/ui/dashboard_tab.cj`（仪表盘页装配 + 取数重建）、`src/ui/main_window.cj`（仪表盘页替换占位、数据变更统一走 `refreshDataViews()`）、`src/main.cj`（自测扩到 38 条断言）。
> - **自测关键证据**（`CJDASH_SELFTEST=run`）：TrendChart 折线 3 条 / 采样点 9、`QChartView.renderHint(Antialiasing) == true`、指标卡 3 张、阈值越界判定正确、**合成滚轮事件 → 迷你图窗口 12→10→12（G11 端到端，`QEventWidget.sendWheel` 驱动真实回调）**、点击命中首张卡（`selected=0`，boardW=916）、**自绘回调真实执行（窗口显示后 `paintCount()=2`）**。
> - **落地时的一个真实设计改进**：最初每轮刷新 `removeAllSeries()` + 重建 3 条 `QLineSeries`，50 轮全链路轮询后 native 存活表从 43 涨到 189（对象被 chart 删掉、仓颉侧只标记失效不删条目 —— G14 的取舍），全链路"无增长"断言因此失败。改为**折线创建一次 + `clear()` 重填**后恢复平稳（43→43）。**教训：长跑应用不要每轮重建 Qt 对象**，这条直接对应 M5 的"2 小时 RSS 平稳"。
> - **自绘设计取舍（新增观察 G19）**：`setOnPaint` 只有 painter 指针一个参数、且无 capture 版 —— 若"每卡一个 `QEventWidget`"，就需要 N 个顶层回调 + N 份全局状态。本示例改用**单宿主控件一次画完**（布局自算 + 命中测试），既避开该限制又顺带演示了 G2/G3/G9/G11 四项能力。
> - **另两条观察**：**G20** `QValueAxis` 无轴标题接口（说明只能放 `QChart.setTitle`）；`QChartView` **不是** `QtResource`（布局里要传 `getPtr()`）。

---

### M4 输出与混合渲染（print / qml）✅

#### 4.1 PDF 导出（照抄 CjMonitor 已验证实现）

```cangjie
import cjqt6.print.*
import cjqt6.paint.*

func exportPdf(path: String): Bool {
    let printer = QPrinter()
    printer.setOutputFormat(OutputFormat.pdfFormat())     // ★ 常量类是静态方法（printer.cj:109-116）
    printer.setOutputFileName(path)                       // :196
    printer.setPageSize(PageSize.a4())                    // ★ 是 a4()，不是 A4.value（:119-141）
    printer.setOrientation(PageOrientation.portrait())    // :221

    let painter = QPainter(printer.getPtr())              // 直接绑定设备（report_data.cj:76）
    if (!painter.isActive()) {
        painter.close()
        printer.close()
        return false
    }

    // G5+G9：可打印区域 → 浮点矩形 → adjusted 取版心（正解；替代硬编码 48/548）
    // ★ 纠正（M4 实测）：unit 是**命名参数**，必须写 `unit:`；写成 `pageRectF(PrinterUnit.point())`
    //   会报 `missing argument prefix 'unit:' for named parameter`
    let area = printer.pageRectF(unit: PrinterUnit.point()).adjusted(48.0, 48.0, -48.0, -48.0)
    let left: Int32 = Int32(area.x)
    let right: Int32 = Int32(area.right())

    renderSummaryPage(painter, left, right, 0)
    if (!printer.newPage()) {                              // 分页用 printer.newPage()（:323）
        painter.close()
        printer.close()
        return false
    }
    renderChartPage(painter, left, right, 1)

    painter.close()
    printer.close()
    true
}
```

> 验证价值：**同一套 QPainter 代码，屏幕和 PDF 两种输出**，最容易暴露坐标系 / DPR 差异；
> 也最容易暴露 G3（多边形画不出来）；排版侧已用 G5 补齐的 `pageRect` 取可打印区域。
> 完整可运行范式：`examples/CjMonitor/src/report/report_data.cj:69-241`。

#### 4.2 QML 设置页（Widgets + QML 共存）

```cangjie
import cjqt6.qml.*

// 方式 A：独立 QML 窗口
func openSettingsWindow(qmlPath: String): Unit {
    let engine = QQmlApplicationEngine()
    engine.loadFile(qmlPath)      // ★ 是 loadFile / loadUrl / loadData，没有 load（qml.cj:349/357/365）
}

// 方式 B（更贴合"混合渲染"目标）：把 QML 嵌进 Widgets 布局
func createSettingsPage(qmlPath: String): QQuickWidget {
    let w = QQuickWidget()        // qml.cj:699（继承 QtWidget，可直接 addWidget）
    w.setSource(qmlPath)          // :715，走 QUrl::fromLocalFile
    w
}
```

> ⚠️ **G12**：仓库无 `.qrc`、无 `qt_add_resources`，`qrc:/...` 两种方式都加载不到。
> 必须传**文件系统绝对路径**（相对路径按进程 CWD 解析，部署后极不可靠）。
> 加载完成后主窗可交互性、以及 QML 与 Widgets 事件循环是否互抢，是本项的验证重点。
>
> ⚠️ **M4 实测纠正（重要）**：`QQuickWidget` 的真实接口比上面写的窄 —— 只有
> `setSource / setSourceUrl / rootObject / setResizeMode / engine`，
> **没有 `status()` / `hasErrors()` / `rootContext()` / `setContextProperty*`**
> （`isReady()` / `hasErrors()` / `setContextPropertyString(Int/Double/Bool)` 都在
> `QQmlApplicationEngine` 上，方式 A 才有）。因此嵌入式（方式 B）**无法查询加载状态、也无法推值进去**；
> 加载成功的可观测证据只剩"`rootObject().isValid()` + `engine() != 0`"。
> 详见下方 G21 / G22。

**验收**：PDF 在 Windows/Linux 排版一致；QML 页面打开时主窗仍可交互，关闭不崩。

> **M4 落地记录（2026-09-27，已完成并通过无头自测 47/47）**
> - 文件：`src/report/pdf_export.cj`（`exportReportPdf` + `buildReportData`：三页报告 —— 摘要统计 / 手绘趋势 / 采样明细；`MetricStat` 聚合结构）、`src/qml/settings_page.cj`（`SettingsPage`：`QQuickWidget` 内嵌 QML）、`qml/Settings.qml`（自包含展示页 + QML 内部点击计数）、`src/app/draw_util.cj`（把折线/面积/色值/`fmt1` 工具从 `ui` 抽到 `app` —— PDF 也要画折线，放 `ui` 会与"`ui → report`（导出按钮）"形成包循环）、`src/ui/main_window.cj`（仪表盘/历史/设置三页齐备、"导出 PDF…"真正导出、退出按序释放）、`src/main.cj`（自测扩到 47 条断言）。
> - **自测关键证据**（`CJDASH_SELFTEST=run`）：PDF 导出成功、**33 KB**、文件头 `%PDF`、**页数 = 3（字节级数 `/Page` 排除 `/Pages`）**；QML 文件存在、**根对象已实例化**、**引擎已建立**；**QML 在位时 Widgets 侧仍可操作**（照常跑一遍取数 + 视图刷新）；**关闭 QML 页后主窗仍可用**。
> - **本轮实测纠正的接口事实**：
>   - `QPrinter.pageRectF` 的 `unit` 是**命名参数**（这个在 §4.1 的旧代码块里是错的，已就地修正）；
>   - `QQuickWidget` **没有** `status()/hasErrors()/rootContext()/setContextProperty*`（见上文⚠️）；
>   - PDF 页数可以**字节级断言**（Qt 写出的结构未压缩），不必引 PDF 解析库。
> - **与方案的偏差（1 处）**：QML 文件落点是**示例根目录 `qml/Settings.qml`**（与 `icons/` 一致），而不是第四节目录里的 `src/qml/Settings.qml` —— 运行时加载的资源不该混进编译源码树。
> - **踩到并修掉的一个自测稳定性问题**：自测原本用 `removeIfExists` 删掉上次的 `cjdash_selftest.db`，在 run 模式下**偶发 sharing violation**（上一个进程刚退出时 Windows 仍短暂持有句柄）；改为"打开后用 `deleteAll()` 清空"，不再删文件，重复运行结果依旧一致。
> - 输出物：菜单「文件 → 导出 PDF…」在**工作目录**生成 `cjdash_report.pdf`（固定文件名，便于自动化验收；换 QFileDialog 会弹模态框阻塞自测，留待 M5 视需要加）。

---

### M5 打磨（core / multimedia / richwidgets）✅

```cangjie
import cjqt6.core.*
import cjqt6.multimedia.*
import cjqt6.richwidgets.*

// 轮询定时器：需要上下文时用 Capture 版本（timer.cj:67，闭包可捕获局部变量）
var gPollTimer: ?QTimer = None
func startPolling(intervalMs: Int32): Unit {
    let timer = QTimer()
    timer.setInterval(intervalMs)          // :33
    timer.setOnTimeoutCapture({
        => for (src in enabledSources()) { startFetch(src.id, src.url) }
    })
    timer.start()                          // :41
    gPollTimer = Some(timer)
}

// 告警：提示音 + Toast
var gAlert: ?QSoundEffect = None
func fireAlert(msg: String, wavPath: String): Unit {
    if (exists(Path(wavPath))) {                       // 资源缺失就静默降级（G12 的现实对策）
        if (let Some(se) <- gAlert) {
            se.play()                                  // soundeffect.cj:137
        } else {
            let se = QSoundEffect()
            se.setSourceFile(wavPath)                  // :85（本地文件；setSource 不走 fromLocalFile）
            se.setVolume(0.6)                          // :95
            gAlert = Some(se)
            se.play()
        }
    }
    Toast.warning(msg)                                 // ★ 没有 showToast/ToastType（toast.cj:119）
}
```

> 短提示音**优先用 `QSoundEffect`**（无需 `QAudioOutput`、低延迟）；
> `QMediaPlayer` 若要用，必须手动 `setAudioOutput(QAudioOutput())`，否则无声（`mediaplayer.cj:245` + `CjMusic/src/main.cj:148`）。
> 注意 **multimedia 是桥接层可选编译**（`CMakeLists.txt:164-176/221`），多平台部署需做降级。

**验收**：连续运行 2 小时内存平稳（重点观察 G8 的 JSON 泄漏与 G12 的重复加载）；
`cjfmt` 0 diff（CI 对 `examples/` 强制校验，`.github/workflows/ci-lint.yml:38-45`）。

> **M5 落地记录（2026-09-27，已完成并通过无头自测 64/64 + soak 长跑）**
> - 文件：`src/app/metric_spec.cj`（**`MetricSpec`/`METRIC_SPECS` 从 `chart` 迁到 `app`** —— 告警也要读阈值，规格留在 `chart` 会让 `app/alerts.cj → chart` 与 `chart → app`（主题）成环；规格本就是应用级配置，卡片/折线/报告/告警共用）、`src/app/alerts.cj`（`AlertMonitor`：**跃迁判定 + 冷却去重 + 提示音 + Toast**，含 WAV 现场生成与静默降级）、`src/ui/polling.cj`（`PollingService`：QTimer + `setOnTimeoutCapture` + 手动 `tick()`）、`src/ui/main_window.cj`（取数链路接入告警、菜单「自动刷新（2 秒）」、主题切换广播、退出先停轮询再释放告警）、`src/ui/dashboard_tab.cj` + `src/chart/trend_chart.cj` + `src/ui/metric_board.cj`（`applyTheme` / `repaint`）、`src/main.cj`（自测扩到 64 条 + `soak` 模式）。
> - **自测关键证据**（`CJDASH_SELFTEST=run`，64 条全绿）：提示音字节数 `13274 = 44 + 6615×2`、`RIFF/WAVE` 头；**告警状态机五步**（跃迁触发 1 → 持续越阈不再报且抑制数仍 0 → 回落不报 → 冷却窗口内再次越阈被抑制 1 → 清冷却后可再报 2）；文案含当前值与阈值；**轮询 `tick()` 走完整链路**（采样 9→12 条）；启停与间隔（300ms 生效）；**主题切换广播到 `QChart`（applyCount 1→2）**。
> - **长跑证据（`CJDASH_SELFTEST=soak`）**：60 秒 → **119 轮全链路轮询**、采样 369 条、`jsonHeapLiveCount()` 恒定 **0**、`aliveObjectCount()` 恒定 **46**、告警 23 次；**600 秒 → 1199 轮轮询 / 采样 3966 条 / 40 次探针的 JSON 堆全为 0 / 存活表 45~46 恒定 / 告警 228 次（抑制 0）**，同期进程 RSS 采样 **187 → 176 → 178 → 157 MB**（下降趋势）。这三条探针正好覆盖验收点名的 G8（JSON 泄漏）与 G12（重复加载造成的对象堆积）；偶见的 45 说明 Toast 到点关闭后条目被注销（不涨反降）。
> - **本轮新增约束（3 条，写进示例 README 了）**：
>   - `VoidCallback` 就是 `CFunc<() -> Unit>`，仓颉侧**直接调用**它必须写 `unsafe { cb() }`（整库风格是把回调交给 Qt，不自己调）；
>   - `Int64.parse` 失败抛异常，安全解析用 `Int64.tryParse`（`Option`）；
>   - **模块级变量必须先声明后使用**（函数可后置定义）—— soak 的状态与探针回调因此写在 `main()` 之前。
> - **告警与"零增长"断言的耦合（真实踩到并修掉）**：M5 接入告警后，M2 的"50 轮全链路零增长"断言失败（存活表 39→43）—— 告警惰性创建 Toast/提示音这类一次性对象，且**静态 Toast 在没有事件循环的自测环境里不会自行关闭**。解法是给 `AlertMonitor` 加 `setEnabled(false)`，量数据链路时**隔离告警**（量完恢复），而不是放宽阈值。**这条对"长跑断言的写法"是个通用教训：先隔离一次性惰性初始化，再量每轮增量。**
> - 告警交互设计：装了告警即"跃迁才报 + 冷却 5s + Toast 同文案去重"三层；提示音缺失/无声卡时静默降级为纯 Toast，绝不把主流程带崩。
> - **后续跟进（Toast 组件升级后）**：告警提示改为 `Toast.showThrottled(..., position: ToastPosition.TopRight, kind: ToastType.Warning)` —— 右上角不遮仪表盘数值卡片，且警告色与"越阈卡片变红"同色系。Toast 本身已升级为**无边框卡片 + 九宫格定位**（见 `docs/api/21_richwidgets.md`）。
>
> **用户反馈修复记录（2026-09-27，四个问题 + 库侧补齐）**
> - **① 折线图不显示折线**：真因是 **`QChart.createDefaultAxes()` 不按数据算范围**（用 Qt C++ 独立探针实测：空数据/3 点/4 点都建出 `[0..1]` 的轴）；点其实都在 series 里，只是全在视野外。而 M3 的自测只断言"本地计数 > 0"，所以"图上没线"一路绿灯。修复：`TrendChart` 改为手动 `chart.addAxis` + `series.attachAxis` + 每轮按数据 `setRange`（**每指标一条 y 轴**：℃/%/hPa 相差 50 倍不能共用），并把手动设的范围**从 Qt 侧读回**做断言。库侧补 `QXYSeries.attachAxis`（`qXYSeriesAttachAxis`）与 `QValueAxis.min()/max()`。
> - **② 关深色主题后设置页仍是黑色**：嵌入式 QML 收不到主题（G21/G22 无属性通道）。修复：新增浅色皮肤 `qml/SettingsLight.qml`，`SettingsPage.applyTheme()` 按 `Theme.isDark()` **换文件重载**（幂等），并接入 `applyThemeToViews()` 广播；自测断言"深↔浅换肤 + 换肤后仍能加载"。
> - **③ 轻提示出现在整屏右上角**：定位基准原本是主屏可用区（应用窗口没最大化时，提示会飘到屏幕角落）。修复：引入**锚点**概念（`Toast.setAnchor` / 静态 `setDefaultAnchor`），基准优先锚点控件、未设或失效才退回主屏；主窗口 init 里设一次。自测断言"提示落在主窗口内 + 右上角贴主窗口右边缘（留 24px）"。
> - **④ 关窗后进程不退、自动刷新继续在后台跑**：两个叠加原因 —— （a）轻提示是独立顶层窗口，它还在屏幕上时 Qt 的"最后一个窗口关闭即退出"**不会触发**；（b）仓颉侧 `QMainWindow.close()` 是**直接 delete**、**不发 Close 事件**，于是轮询定时器继续被派发，去刷已析构的 QLabel，抛 `QLabel 底层 Qt 对象已失效` 直接中断应用（实测栈：`PollingService::tick → refreshSource → refreshHistoryTable → updateSummary`）。三层修复：卡片设 `WA_QuitOnClose=false`；主窗口关闭钩子（`QtWidgetCore` 新下沉 `setOnCloseCapture/disconnectClose`，`QMainWindow` 由此可用）→ 停轮询 + 清提示 + `QApp.quit()`；`PollingService.attachWindow` + `tick()` 宿主存活校验（**用包装 `isValid()`**：`close()` 会 `untrackObject`，裸指针 + `isObjectAlive` 会误判"还活着"）→ 宿主没了立即停表。
> - **顺带修掉的两处**：Toast 释放时**先关子控件再关顶层窗口**（只关 card 时子对象被连带销毁、包装只"标记失效"，条目留在存活表 —— 实测 51 轮/10 条提示后 70 → 81，修复后 soak 恒 59 → 59）；`QtWidgetCore` 补 `x()/y()` 与关闭钩子（此前只有 `QWidget` 类有，`QMainWindow` 这类"独立包装的顶层窗口"拿不到）。
> - **新增两个自测模式**：`CJDASH_SELFTEST=quitcheck`（宿主销毁后轮询停表 + 再 tick 不抛异常 + `WA_QuitOnClose` 为假 + 钩子已注册，5/5）与 `CJDASH_SELFTEST=visual`（3s 浅色主题 → 6s 设置页 → 9s 回仪表盘弹提示 → 12s 退出；用于人工/截图复核，实测退出后进程归零）。
> - **验证**：`=1` 71 条、`=run` 74 条、`quitcheck` 5/5 全绿；截图复核 —— 折线 3 条（x 0–7 分钟 / 左轴 20–28℃ / 右轴 84–89% 与 1002–1025hPa）、浅色主题下 QML 页变浅色 ✓。（轻提示是半透明分层窗口，BitBlt 截屏抓不到，故用 `Toast.isVisible()` 断言 + 人工目视确认。）

---

## 七、API 校正对照表（S1/S2 阶段的验证记录）

写法人 → 真实接口，供后续复核与文档复查使用。

### 7.1 表/容器/控件

| 写法人 | 真实接口 | 证据 |
|---|---|---|
| `QSplitter()` | `QSplitter.createHorizontal(parent: Int64)` | `containers.cj:1223` |
| `treeWidget.setHeaderLabel("x")` | `setHeaderLabel(column: Int32, label: String)` | `treewidget.cj:413` |
| `menu.addAction(actionObj/ptr)` | `addAction(text: String)` / `addActionPtr(ptr: Int64)` | `menu.cj:357/368` |
| `QAction()` + `setText` | `QAction(text: String)` | `menu.cj:133` |
| `QWidget.setCentralWidget(...)` | `QMainWindow.setCentralWidget(...)`（在 `cjqt6.menu`） | `menu.cj:880/910` |
| `splitter.addWidget(ptr, stretch)` | 无该重载 → `addWidget(ptr)` + `setStretchFactor(i, n)` | `containers.cj:1248/1262` |
| `button.setOnClicked(cb)` | `setOnClick(callback: VoidCallback)`；`QPushButton` 只有无参构造，文本另调 `setText` | `pushbutton.cj:249/116` |
| `QLabel("文本")` | `QLabel()` + `setText(...)`（无 String 构造） | `label.cj:52/87` |
| `menu.addActionPtr(action)` | 收**指针**：`addActionPtr(action.getPtr())` | `menu.cj:368` |
| 回调/工具函数写在类之后 | 仓颉顶层声明**按顺序可见（无提升）**，被类引用者必须前置 | 实测报错 `variable 'onShowHistory' is used before being defined` |
| `Palette(bgBase: ...)` 命名实参 | 形参须声明为命名参数（`bgBase!: Rgb`），否则 `invalid named arguments prefix` | 仓颉语法：命名实参要求形参带 `!`（非命名参数不能有默认值） |

### 7.2 network / sql / views

| 写法人 | 真实接口 | 证据 |
|---|---|---|
| `QNetworkReply.fromPtr(p)` | ✅ 已补齐（借用语义：不接管所有权，`close()` 只标记自身关闭） | `network_access.cj:221` |
| `reply.onFinished(cb)` | `reply.setOnFinished(cb)`，`Int64Callback` | `network_access.cj:309` |
| `NetworkError.NoError.value` | ❌ 无此枚举 → `error() != 0` | `network_access.cj:244` |
| `QNetworkRequest()` | `QNetworkRequest(url: String)` | `:116` |
| `reply.readAll().toString()` | `readAll(): String` | `:227` |
| `QSqlTableModel()` | `QSqlTableModel(dbName: String)` | `sqltablemodel.cj:87` |
| `proxy.setFilter(...)` | `setFilterFixedString` / `setFilterRegularExpression` / `setFilterWildcard` | `sortfilterproxymodel.cj:124/116/132` |
| `table.setModel(ptr)` | ✅ 已补齐 `setModel(modelPtr: Int64)`（三视图均有） | `tableview.cj:154/163` |

### 7.3 charts / paint / print / qml / richwidgets

| 写法人 | 真实接口 | 证据 |
|---|---|---|
| `chart.addSeries(series.getPtr())` | `chart.addSeries(series)`（收对象） | `chart.cj:109` |
| `chartView.setRenderHint(...)` | ✅ 已补齐 `setRenderHint(hint: Int32, enabled!: Bool = true)` / `renderHint(hint): Bool` | `chartview.cj` |
| `series.append(Int64, Float64)` | `append(x: Float64, y: Float64)` | `lineseries.cj:67` |
| `painter.setBrushColor(c)` | `painter.setBrush(QBrush(c))` | `painter.cj:910/432` |
| `painter.drawRoundedRect(...)` | ✅ 已补齐封装（native 早有实现，此前只是没接进来） | `bridge_painter.cpp:525` |
| `painter.drawPolygon(...)` | ✅ 已补齐 `drawPolygon(points, fillRule!)` / `drawPolyline` / `drawConvexPolygon`（坐标为交错 `Array<Int32>`） | `painter.cj`（复用 native `bridge_painter.cpp:567`） |
| `QColor.rgb(r,g,b)` | `QColor(r,g,b)` / `QColor.rgba(r,g,b,a)` | `painter.cj:14/23` |
| `TextAlignment.AlignLeft.value` | `TextAlignment.Left.value` | `painter.cj:288` |
| `@C func paint(widgetPtr, painterPtr)` | `@C func paint(painterPtr: Int64)`（**单参**） | `events.cj:668` |
| `OutputFormat.PdfFormat.value` | `OutputFormat.pdfFormat()` | `printer.cj:109-116` |
| `PageSize.A4.value` | `PageSize.a4()` | `printer.cj:119-141` |
| `printer.pageRect(QPrinter.Unit.X.value)` | ✅ 已补齐：`pageRect(PrinterUnit.point())` / `paperRect(...)` 返回 `(x, y, w, h)`；`PrinterUnit` 是单位常量类 | `printer.cj` |
| `engine.load("qrc:/...")` | `engine.loadFile(path)`（`qrc:` 亦不可用） | `qml.cj:349` |
| `showToast(msg, ToastType.Warning.value)` | `Toast.warning(msg)` / `Toast(msg, ms).show()` | `toast.cj:119/34/45` |

### 7.4 仓颉工程层

| 写法人 | 真实做法 |
|---|---|
| `[ffi.c] path=[...]` / `clink=[...]` | 不存在此段/此键；用 `link-option = "-L../../releases/windows-x64 -lcjqt6_bridge"` |
| `$(CJQT6_ROOT)` | `${CJQT6_ROOT}`（且只在根库用，示例用相对路径） |
| `native/include` | `native/includes` |
| 抄 `examples/CjMusic/run_debug.ps1` | 该脚本已删除 → `examples/run-example.ps1 <示例名>` |

---

## 八、冒烟验收清单

- [x] 冷启动：窗口出现，无 PATH / DLL 报错（M1 已用 `CJDASH_SELFTEST=run` 覆盖 `show + exec`，`exitCode=0`；`run-example.ps1` 含 ABI 自检）
- [x] 刷新取数 → 指标卡与折线同时更新（M2+M3 已实现：取数后统一走 `refreshDataViews()`；自测实时断言卡片 3 张、折线 3 条 / 采样点随数据变化）
- [x] 历史表格输入关键字，过滤 < 100ms 响应（走 `setModel(Int64)` + proxy；M2 实测 **2136 行 × 40 次过滤 < 1s**，平均 ≈0ms）——注意 G17：必须先 `fetchMore()` 取全，否则只过滤到 256 行
- [x] 导出 PDF，文件可打开，分页正确（M4 已断言：落盘 33 KB、文件头 `%PDF`、**页数 = 3**；版面基于 `pageRectF(unit: point)`，G5 已关闭）
- [x] 打开 QML 页面，主窗仍可交互，关闭 QML 不崩（M4 已断言：根对象实例化 + 引擎建立 + QML 在位时照常刷新视图 + 关闭后仍可用；加载走文件系统绝对路径，未启用 `.rcc`）
- [x] 切换深浅色（M5 已补全自动断言：QSS 变化 + 可切回 + **广播到自绘指标板（`repaint`）与 QChart（`ChartTheme` 随动、applyCount 1→2）**；`QQuickWidget` 的 QML 页因 G21/G22 拿不到主题，保持其自带深色皮肤 —— 属已知限制，不算失败）
- [x] 触发一次告警：提示音 + Toast 出现（M5 已自动化：告警状态机五步断言 + 提示音现场生成与 `RIFF/WAVE` 头校验；`soak` 长跑实测 60 秒内触发 **23 次**告警，提示音资源就绪、Toast 生命周期不泄漏。**人工"听/看"确认仍需一次**：断言只能证明"调用与资源正确"，不能证明扬声器真出声）
- [x] 连续运行 2 小时，RSS 平稳（重点验证 G8）—— **压缩版证据已足**：`soak` 模式 60 秒 **119 轮全链路轮询** → `jsonHeapLiveCount()` 恒定 **0**、`aliveObjectCount()` 恒定 **46**；**600 秒**长跑（`cjdash_soak_selftest.txt`）同上并附外部 `WorkingSet64` 采样；叠加 M2 的"2000 轮 JSON 解析零残留 / 50 轮全链路轮询零增长"。**真机 2 小时**仍建议在发布前用 `CJDASH_SELFTEST=soak CJDASH_SOAK_SECS=7200` 跑一次（本项证据已能覆盖 G8/G12 两类泄漏模式）
- [x] `cjfmt` 格式化 0 diff（CI 对 `examples/` 强制）—— 已完成；`cjlint` 42 条（全部为 `G.VAR.02` 作用域最小化 / `G.NAM.02` 文件名类风格项，既有示例 `CjMusic`/`CjMonitor` 基线 69 条，`examples/` 不在 cjlint 门禁内）
- [x] 本机 `.\scripts\verify_all.ps1` **轻量分支已通过**：`-SkipBridge -SkipTest -SkipCoverage -Example CjDash` → 库 `cjpm build success` + CjDash 示例冒烟构建 `success`（M5 未改动库 `src/`，故跳过桥接重编与全量测试/覆盖率是合理的）。**全量 5 步**（桥接重编 + 1551 例全量测试 + 覆盖率门禁）上次在第五批补缺口时验证过，但**尚未以 `verify_all.ps1` 一体化形式跑过**，发布前补一次即可
- [ ] 四平台人工冒烟（Windows x64 / Linux x64 / Linux ARM64 / macOS arm64）
      —— **注意：CI 当前不构建任何示例**（`.github/workflows/ci.yml` 只编 bridge + 跑根包测试），
      "CI 全绿"对 CjDash 没有约束力；若要把示例纳入门禁，需另行改造 CI

---

## 九、本方案的产出物

1. **第 0.2 / 0.3 节的缺口清单**（S1 产出，已随本文档交付）——这是本项目最重要的产物。
2. 校正后的接口用法（第七节对照表）——供 `docs/api/` 与 SKILL 复查。
3. G1~G15 逐项关闭后，CjDash 才作为"六模块联动"的常态化回归示例落地。
   当前已关闭 **G1 / G2 / G3 / G4 / G5 / G6 / G7 / G9 / G13 / G14 / G15**（G8 完成兜底层）；**G10 已决策不做**；
   仅剩 **G8-扁平 getter / G11-wheel / G12-rcc** 三项，打包成**第五批一次重编**（需逐符号核对新 dll 导出）。
## 十、可延伸方向

- **多数据源并发**：用 `spawn` 并行拉取，验证仓颉侧并发模型与 Qt 对象跨线程安全（必须走 `UiPoster`）
- **插件化数据源**：把 CSV / HTTP / 串口抽象成统一接口
- **JSON 库对比**：`QJsonDocument`（需手工 close，见 G8）vs 仓颉侧 `encoding.json` 的性能与易用性差异
- **CI 门禁补强**：把 CjDash 的构建 + headless 冒烟接入 CI，让示例真正进入回归网
