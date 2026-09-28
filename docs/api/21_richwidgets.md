# CJQT6 组件库模块（richwidgets）

`cjqt6.richwidgets` 提供"业务级组合组件"（在基础控件之上拼装好的成品），当前文档化的组件：

| 组件 | 说明 |
|------|------|
| [`Toast`](#toast---轻提示) | 无边框轻提示卡片（独立顶层窗口；九宫格定位、四类配色、可关闭、自动消失） |
| [`InlineToast`](#inlinetoast---窗口内轻提示子控件卡片) | 窗口内轻提示（锚点窗口的子控件卡片；不依赖窗口合成，环境适应性更好） |

> 该模块还有 Badge / Avatar / Steps / Timeline / Skeleton 等组件，尚未逐个成文，可先查源码
> `src/richwidgets/*.cj` 与 `src/test/richwidgets*_test.cj`。

---

## Toast - 轻提示

**一条短暂的浮层提示**：默认无边框、置顶、不抢焦点，倒计时结束后自动消失，可点「×」立即关闭。
支持**九宫格定位**（左上/上/右上/左/中/右/左下/下/右下）与四种类型配色。

```cangjie
import cjqt6.richwidgets.*

// 最简：顶部居中，2 秒后自动消失
Toast.info("已保存")

// 四类语义（图标与配色不同：成功=绿、警告=橙、错误=红、信息=灰）
Toast.success("加速已启动成功")                     // ✓ 绿
Toast.warning("磁盘使用率 92%", durationMs: 3000)   // ! 橙
Toast.error("连接失败", durationMs: 4000)           // ✕ 红

// 指定位置（九宫格）
Toast.success("导出完成", position: ToastPosition.BottomRight)
Toast.showAt("居中提示", position: ToastPosition.Center, kind: ToastType.Warning)

// 同文案时间窗去重（告警类场景：避免刷屏）
Toast.showThrottled("温度越过阈值 28.0℃", windowMs: 5000, durationMs: 3000,
    position: ToastPosition.TopRight, kind: ToastType.Warning)

// 全局默认位置（不逐个指定时生效）
Toast.setDefaultPosition(ToastPosition.Bottom)

// 手动打断 / 退出前清理（幂等，同时复位去重窗口）
Toast.clear()
```

需要精确控制生命周期时用实例 API：

```cangjie
import cjqt6.richwidgets.*

let toast = Toast("正在同步…", 5000, kind: ToastType.Info, position: ToastPosition.Center)
toast.show()                       // 显示并开始倒计时（必须在 QApplication 所属线程）
toast.setPosition(ToastPosition.Top)   // 运行时改位置（立即重排）
if (toast.isShown()) { /* … */ }
toast.close()                      // 关闭并释放（可在任意线程调用；幂等）
```

### 位置常量（`ToastPosition`）

| 常量 | 位置 | 常量 | 位置 |
|------|------|------|------|
| `TopLeft` | 左上 | `CenterRight` | 右中 |
| `Top` | 顶部居中（默认） | `BottomLeft` | 左下 |
| `TopRight` | 右上 | `Bottom` | 底部居中 |
| `CenterLeft` | 左中 | `BottomRight` | 右下 |
| `Center` | 屏幕正中 | `ToastPosition.name(pos)` | 位置名（日志/断言用） |

定位基准默认是**锚点控件**（通常是应用主窗口）：应用启动时 `Toast.setDefaultAnchor(Some(window))`
设一次，之后所有提示都相对它定位 —— 轻提示是"应用内的通知"，贴主窗口边上才符合直觉
（早期版本按整屏定位，提示会跑到屏幕角落，离应用很远）。
未设锚点、或锚点已失效时退回**主屏可用区** `QScreen.primaryAvailableGeometry()`（已排除任务栏/Dock）。
外边距默认 24px（`DEFAULT_MARGIN`）。

```cangjie
// 应用启动时设一次（CjDash 就在主窗口 init 里做）
Toast.setDefaultAnchor(Some(mainWindow))

// 或逐条指定（实例 API / 某个页面自己的提示）
let t = Toast("保存成功", 2000)
t.setAnchor(Some(somePanel))
```

**浮层不会挡住应用退出**：卡片设了 `WidgetAttribute.QuitOnClose = false`，
因此它开着时关掉主窗口，应用依然会正常退出（否则"最后一个窗口关闭即退出"不会触发）。

### 类型常量（`ToastType`）

| 常量 | 图标 | 卡片配色 |
|------|------|----------|
| `Success` | ✓ | 浅绿底 + 绿圆 + 深绿字 |
| `Warning` | ! | 浅橙底 + 橙圆 + 深棕字 |
| `Error` | ✕ | 浅红底 + 红圆 + 深红字 |
| `Info` | i | 浅灰底 + 灰圆 + 深灰字 |

### 方法

| 方法 | 说明 |
|------|------|
| `Toast(message, durationMs, kind!, position!)` | 构造（默认隐藏，`kind` 默认 `Info`、`position` 默认 `Top`） |
| `show()` | 显示并开始倒计时；**必须在 `QApplication` 所属线程调用** |
| `setPosition(pos: Int32)` | 改位置（显示中立即重排） |
| `setAnchor(?QtWidget)` / `getAnchor()` | 设置/读取定位基准控件（`None` = 用主屏可用区） |
| `close()` | 关闭并释放（幂等；**可在任意线程调用**） |
| `isShown(): Bool` / `isClosed(): Bool` | 当前是否可见 / 是否已结束 |
| `currentPosition(): Int32` / `kindOf(): Int32` | 当前位置 / 类型 |
| `windowFlags(): Int32` / `isFrameless(): Bool` / `isStaysOnTop(): Bool` | 窗口标志自查 |
| `x() / y() / width() / height()` | 屏幕坐标与尺寸（自测定位断言用） |
| `message(): String` | 当前文案 |
| `closeButton(): QPushButton` | 「×」按钮（自定义样式 / 测试驱动 `click()`） |
| `paintCount(): Int64` / `repaint()` | 底板自绘次数 / 立即重绘（自测取证用） |
| `isVisible(): Bool` | Qt 侧窗口可见性（与 `isShown()` 状态位区分） |

静态入口：`info` / `success` / `warning` / `error` / `showAt` / `showThrottled` / `clear` /
`setDefaultPosition` / `getDefaultPosition` / `setDefaultAnchor` / `getDefaultAnchor` /
`latestKind` / `latestPosition` / `latestInstance`（拿最近一条实例，便于断言自绘/可见性）。
静态入口内部**持有最近一条实例并自动替换上一条**，`latestKind()/latestPosition()` 便于自测断言。

### 实现要点（写代码前值得知道）

- **无边框**：`FramelessWindowHint | Tool | WindowStaysOnTopHint` —— `Tool` 让提示不进任务栏；
  `Tool` + `WindowStaysOnTopHint` 的常量值此前写错（见 `01_core.md` 的历史缺陷说明）。
- **圆角**：QSS `border-radius` 要真圆角，必须同时 `WidgetAttribute.TranslucentBackground`，
  否则四角会被窗口底色填满成直角。
- **底板是自绘的（重要坑）**：`WA_TranslucentBackground` 下 Qt **不会**为纯 `QWidget` 绘制
  QSS 的 `background`（加不加 `WA_StyledBackground` 都一样，`grab()` 出来中心是全透明），
  只会画子控件 —— 症状是"窗口在、位置对，但只剩图标和文字浮在空中"，看起来就像提示没显示。
  所以卡片用 `QEventWidget` + `setOnPaintCapture` **自绘圆角矩形 + 描边**；
  想复刻这个坑/验证效果，可用 Win32 `PrintWindow` 抓窗口内容（分层窗口用截屏 API 抓不到）。
- **不抢焦点**：`WidgetAttribute.ShowWithoutActivating`。
- **不阻塞退出**：`WidgetAttribute.QuitOnClose=false` —— 浮层窗口若参与"最后一个窗口关闭即退出"
  的计数，提示还开着时关主窗口会导致进程不退出（连带后台定时器继续跑）。
- **先关子控件再关窗口**：只关顶层窗口的话，子对象被连带销毁而包装只会"标记失效"，
  条目留在 native 存活表里 → 长跑时缓慢增长（实测 51 轮 / 10 条提示：70 → 81）。
- **尺寸与定位**：先 `adjustSize()`（按内容算尺寸）再 `move()`，否则只能靠猜宽度。
- **线程纪律（P1-5）**：`show()` 会创建/显示**顶层窗口**，非 `QApplication` 所属线程抛
  `GuiThreadViolationException`；`close()` 可跨线程（桥接层按线程归属走 `deleteLater`）。
- **回调内不释放**：倒计时回调与「×」回调里只做"停表 + 隐藏 + 置标志"，
  绝不 `close()/disconnect()`（那会在事件源派发中销毁它自己，表现为挂起）。
- **兼容模式（部分机器必需）**：某些桌面/会话下 **半透明（分层）窗口只有应用处于前台时才被合成**，
  症状是"提示一直不显示，先用鼠标点一下应用窗口，它立刻冒出来"。此时在应用启动时调一次
  `Toast.setOpaqueCard(true)`：卡片窗口不再设 `WA_TranslucentBackground`（改用普通窗口 +
  `QLabel` 底板铺满），任何情况下都能显示；代价只有圆角退化为直角、四角不再透明。
- **应用退出要自己收尾**：卡片是**无父顶层窗口**且 `QuitOnClose=false` —— **不随主窗口关闭而消失**，
  也就不会让进程退出。主窗口关闭时请显式清理并退出：
  `window.setOnCloseCapture({=> Toast.clear(); QApp.quit()})`（`InlineToast` 同理调 `InlineToast.clear()`）。

### 自测提示

顶层窗口的显示需要 GUI 线程，而测试框架常把用例派到 adopted worker 线程，因此**展示类断言
要先 `isGuiThread()` 守卫**（非 GUI 线程时按既有约定跳过，见
`src/test/frameless_toast_test.cj` 与 `src/test/richwidgets_test.cj` 的注释）。
位置计算、窗口标志、`adjustSize`、`click()` 等不依赖显示的断言则不在此限。

---

## InlineToast - 窗口内轻提示（子控件卡片）

**同样的卡片外观，但卡片是锚点窗口的子控件**（`QLabel` + QSS 圆角，走普通控件绘制路径），
位置在窗口**内部**的九宫格上，倒计时结束自动隐藏。

### 为什么要有它（选型理由）

`Toast` 是**独立无边框半透明顶层窗口**，显示要经过窗口管理器合成 —— 在部分环境
（远程桌面 / 多屏 / 特定驱动或合成设置）实测出现「窗口确实创建了、坐标也对、
`isVisible()` 也是 true，**但屏幕上就是看不到**」，表现为"点了按钮没有任何提示"。
`InlineToast` 只要锚点窗口能正常显示，它就一定看得见。

| | `Toast` | `InlineToast` |
|---|---|---|
| 形态 | 独立顶层窗口（可超出窗口边界） | 锚点窗口的子控件（不越出窗口） |
| 依赖 | 窗口管理器合成 | 普通控件绘制 |
| 跟随窗口移动/缩放 | 由锚点实时定位 ✔ | 需应用调 `reposition()` |
| 覆盖窗口以外的区域 | ✔ | ✘ |
| 线程 | `show()` 必须 GUI 线程 | 同左 |

### 用法

```cangjie
import cjqt6.richwidgets.*

// 1) 启动时设一次默认锚点（通常是主窗口），之后与 Toast 的调用形状一致
InlineToast.setDefaultAnchor(Some(window))
InlineToast.setDefaultPosition(ToastPosition.TopRight)   // 默认就是右上

InlineToast.success("已保存")                                 // ✓ 绿
InlineToast.warning("磁盘使用率 92%", durationMs: 3000)        // ! 橙
InlineToast.error("连接失败", durationMs: 4000, position: ToastPosition.BottomRight)

// 2) 或显式传锚点（不必设默认）
InlineToast.showOn(window, "导出完成", durationMs: 2000, kind: ToastType.Success)

// 3) 实例 API（精确控制生命周期）
let t = InlineToast(window, "正在同步…", 5000)
t.show()                        // 显示并开始倒计时（必须在 QApplication 所属线程）
t.setPosition(ToastPosition.Top)
window.resize(1024, 768)        // 窗口尺寸变了要自己重新摆一次
t.reposition()                  // ← 锚点移动/缩放后调用，卡片重新贴到窗口内角
t.close()                       // 关闭并释放（幂等；倒计时结束只隐藏）
```

### 方法

实例：`show()` / `close()` / `isShown()` / `isVisible()` / `isClosed()` /
`setPosition(pos)` / `reposition()` / `getAnchor()` /
`x() / y() / width() / height()`（**相对锚点窗口**）/ `currentPosition()` / `kindOf()` /
`message()` / `getPtr()`。

静态：`info` / `success` / `warning` / `error`（用默认锚点）/ `showOn(anchor, …)`（显式锚点）/
`setDefaultAnchor` / `getDefaultAnchor` / `setDefaultPosition` / `getDefaultPosition` /
`latestInstance` / `clear`。位置与类型常量复用 `ToastPosition` / `ToastType`。

### 实现要点

- **卡片尺寸用 `QFontMetrics` 精确算**（文本宽 + 内边距），**不用 `adjustSize()`**：
  QSS 的 padding/border 要等控件真正 `show()`、样式 polish 完成后才参与尺寸计算，
  当场 `adjustSize()` 会算小 → 按右边界定位后卡片又被撑大 → **右侧被窗口裁掉**（实测踩到）。
  宽度按 `INLINE_MAX_WIDTH`（420）与"锚点宽 - 2×16"双重夹紧，放不下才换行并加高。
- **锚点没设时不静默失败**：静态入口会往 `stderr` 打一行提示（怎么设锚点），不创建任何实例。
- **不发 `raise()`**：本库未导出 `QWidget::raise()`，卡片靠"创建时机晚于窗口内其它子控件"
  位于其上；若有更晚创建的同级控件盖住卡片，需自行调整或改用顶层 `Toast`。
- **回调内不释放**（与 `Toast` 同纪律）：倒计时回调只做"停表 + 隐藏 + 置标志"。
- **子控件生命周期**：卡片由锚点窗口连带销毁，`close()` 里先判 `isObjectAlive`——
  父窗口已先销毁时只 `untrack`，绝不 `delete`（否则 double-free / UAF）。

### 自测提示

`src/test/inline_toast_test.cj` 覆盖：卡片确实是锚点子控件（`findChild` 按 objectName 命中）、
九宫格九种位置都不越出窗口、**长文案被夹宽后右边界仍在窗口内**（上面那个坑的回归守卫）、
窄窗口收缩、窗口缩放后 `reposition()`、静态入口（有/无默认锚点两条分支）。
非 GUI 线程下 `show()` 按约定抛 `GuiThreadViolationException`，用例用 `@ExpectThrows` 断言。
