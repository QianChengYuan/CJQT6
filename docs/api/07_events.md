# CJQT6 事件处理模块

本模块提供基于 Qt 事件系统的轻量封装，当前核心类型是 QEventWidget。它位于 core 包中，使用方式与普通 QWidget 相似，但额外支持鼠标、键盘和绘制事件回调。

```cangjie
import cjqt6.core.*

let widget = QEventWidget()
widget.setOnMouseMove({ x: Int32, y: Int32, buttons: Int32 =>
    println("鼠标移动: (${x}, ${y})，按钮: ${buttons}")
})

widget.setOnKeyPress({ key: Int32, modifiers: Int32, unicode: Int32 =>
    println("按键: ${key}, 修饰键: ${modifiers}, unicode: ${unicode}")
})

widget.show()
```

## QEventWidget

### 常用方法

| 方法 | 说明 |
|------|------|
| `show()` / `hide()` | 显示或隐藏控件 |
| `setTitle(title: String)` | 设置标题 |
| `resize(width, height)` | 调整大小 |
| `setGeometry(x, y, width, height)` | 设置位置和尺寸 |
| `setLayout(layoutPtr: Int64)` | 绑定布局 |
| `getPtr(): Int64` | 获取底层控件指针 |
| `getId(): Int64` | 获取控件唯一 ID |
| `update()` | 触发重绘 |
| `setOnMousePress(callback)` | 鼠标按下回调 |
| `setOnMouseMove(callback)` | 鼠标移动回调 |
| `setOnMouseRelease(callback)` | 鼠标释放回调 |
| `setOnKeyPress(callback)` | 键盘按下回调 |
| `setOnKeyRelease(callback)` | 键盘释放回调 |
| `setOnPaint(callback)` | 绘制事件回调（`CFunc`，参数 `painterPtr`） |
| `setOnPaintCapture(callback)` | 绘制事件回调（**可捕获局部变量**，参数 `widgetPtr, painterPtr`） |
| `repaint()` | 立即重绘（同步调 `paintEvent`；自测无事件循环时用） |
| `update()` | 请求重绘（异步，等下一轮事件循环） |
| `setOnWheel(callback)` | 滚轮回调 `(delta, x, y)` |
| `setOnWheelCapture(callback)` | 滚轮回调（**可捕获局部变量**版） |
| `sendWheel(delta, x, y)` | 投递合成滚轮事件（自动化测试 / 脚本驱动） |
| `clearWheelCallback()` | 清除滚轮回调（直连与捕获版一并清除） |
| `clearMousePressCallback()` | 清除鼠标按下回调 |
| `clearMouseMoveCallback()` | 清除鼠标移动回调 |
| `clearMouseReleaseCallback()` | 清除鼠标释放回调 |
| `clearKeyPressCallback()` | 清除键盘按下回调 |
| `clearKeyReleaseCallback()` | 清除键盘释放回调 |
| `clearPaintCallback()` | 清除绘制回调 |
| `clearAllCallbacks()` | 清除所有回调 |
| `delete()` | 释放资源 |

### 绘制事件（自绘）

两种注册方式，区别只在"**闭包能否捕获局部变量 / 能否区分是谁在画**"：

| 方法 | 闭包捕获 | 回调参数 | 适用 |
|------|----------|----------|------|
| `setOnPaint` | 否（`CFunc`） | `painterPtr` | 单实例自绘（全库共用一个回调） |
| `setOnPaintCapture` | **是** | `widgetPtr`, `painterPtr` | **多实例各自自绘**（按控件指针分派） |

```cangjie
let card = QEventWidget()
card.setOnPaintCapture({_, painterPtr: Int64 =>
    let p = QPainter.fromPtr(painterPtr)   // 借用 native 的 painter；**不要** close()
    p.setRenderHint(RenderHint.Antialiasing.value)
    p.setBrush(QBrush(QColor(240, 249, 235)))
    p.setPen(QPen(QColor(225, 243, 216)))
    p.drawRoundedRect(0, 0, card.width() - 1, card.height() - 1, 8.0f32, 8.0f32)
})
```

> ⚠️ **半透明顶层窗口下 QSS 不画底板**：`WA_TranslucentBackground` 的窗口里，Qt 不会为纯
> `QWidget` 绘制 QSS 的 `background`（`WA_StyledBackground` 也不管用）——想画底板只能自绘。
> 症状很有迷惑性："窗口在、位置对、`isVisible()` 为真，但只剩子控件浮在空中"。
> 排查利器：Win32 `PrintWindow`（分层窗口用截屏 API 抓不到，`PrintWindow` 走窗口自身渲染路径）。

### 释放资源

在释放前建议先清空回调，避免回调仍引用已销毁的对象：

```cangjie
widget.clearAllCallbacks()
widget.delete()
```

### 滚轮事件

```cangjie
// CFunc 版：闭包不能捕获局部变量
widget.setOnWheel({ delta: Int32, x: Int32, y: Int32 =>
    println("滚轮 delta=${delta} at (${x}, ${y})") // 上滚为正、下滚为负，通常 ±120 的倍数
})

// 捕获版：闭包可直接捕获局部变量（如当前缩放级别）
var zoom: Int32 = 3
widget.setOnWheelCapture({ delta: Int32, x: Int32, y: Int32 =>
    if (delta > 0) {
        zoom = zoom + 1
    } else {
        zoom = zoom - 1
    }
})
```

**关键语义**：装了滚轮回调即视为"该控件自行处理滚轮"——事件会被 `accept()`，
**不再冒泡到父级**（Ctrl+滚轮缩放自绘图表需要的正是这个）；未装回调时保持 Qt 默认行为
（`ignore()` → 由父级处理，例如 `QScrollArea` 滚动）。

`setOnWheelCapture` 的闭包按控件指针登记，控件 `close()` / `clearAllCallbacks()` 时自动注销。

**自动化测试**：`sendWheel(delta, x, y)` 投递一个合成滚轮事件来驱动回调（无需真实鼠标输入），
用法见 `src/test/events_wheel_test.cj`。

## 常量辅助类

### MouseButton

```cangjie
MouseButton.left()    // 左键
MouseButton.right()   // 右键
MouseButton.middle()  // 中键
```

### Modifier

```cangjie
Modifier.shift()    // Shift
Modifier.control()  // Ctrl
Modifier.alt()      // Alt
Modifier.meta()     // Meta

Modifier.hasShift(modifiers)
Modifier.hasControl(modifiers)
Modifier.hasAlt(modifiers)
Modifier.hasMeta(modifiers)
```

### Key

键盘按键常量，全部为静态方法，返回 `Int32`：

| 方法 | 说明 |
|------|------|
| `escape()` | Esc |
| `tab()` | Tab |
| `backspace()` | 退格 |
| `enter()` | 回车（Return） |
| `returnKey()` | 回车（Enter 键码） |
| `insert()` | Insert |
| `delete()` | Delete |
| `pause()` | Pause |
| `print()` | Print |
| `home()` | Home |
| `end()` | End |
| `left()` / `up()` / `right()` / `down()` | 方向键 |
| `pageUp()` / `pageDown()` | 翻页键 |
| `shift()` / `control()` / `meta()` / `alt()` | 修饰键 |
| `capsLock()` / `numLock()` / `scrollLock()` | 锁定键 |
| `space()` | 空格 |
| `f1()` ~ `f12()` | 功能键 F1-F12 |
| `a()` ~ `z()` | 字母键（ASCII 码 65-90） |
| `num0()` ~ `num9()` | 数字键（ASCII 码 48-57） |

```cangjie
Key.escape()
Key.enter()
Key.space()
Key.f1()
Key.a()       // 65
Key.num0()    // 48
```

> 说明：当前实现中的事件回调签名使用 C 回调风格，调用时需要传入与源码保持一致的参数个数。

## 拖放支持

拖放相关类（QMimeData、QDrag）位于 `cjqt6.core` 包，详见 [17_dragdrop.md](./17_dragdrop.md)。