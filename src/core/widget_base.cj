package cjqt6.core

// ============================================================
// 控件通用能力接口
//
// 背景（见 docs/internal/cjmonitor-findings.md P0-1）：
// CJQT6 的控件类此前统一只实现 QtResource（仅 isClosed/close/getPtr/isValid/checkValid），
// 通用能力（样式 / 尺寸 / 可见性）由每个类各自复制一份，导致覆盖不齐——
// 例如 setVisible 全库仅 9 处，setMinimumWidth / setFixedWidth / setFixedHeight 全库 0 处。
//
// 两层结构（对应两类控件的历史形态）：
//   QtWidgetCore —— 只要实现者提供 getPtr()，即获得 11 个通用能力的**默认实现**
//                   （供未实现 QtResource 的老控件直接采纳）
//   QtWidget     —— QtWidgetCore + QtResource，即「资源管理 + 通用能力」的完整控件接口
//
// 默认实现全部基于 getPtr() 调用 native 既有的 qWidget* 导出，因此实现类无需重复编码；
// 类内若已有同名同签名方法，则以类实现为准（自动覆盖默认实现），既有行为不变。
//
// 安全前提：实现者的 getPtr() 必须指向 **QWidget 派生对象**。
// 非 QWidget 的指针持有者（如 QProcess / QTimer / QUiLoader / QSystemTrayIcon /
// QSqlDatabase / QAbstractItemModel / QGraphicsScene / QAction 等）**不得**实现本接口，
// 否则默认实现会产生未定义行为。
// ============================================================

/// 控件通用能力（默认实现）：实现者只需提供 `getPtr()`
public interface QtWidgetCore {
    /// 原生指针（由实现者提供，必须指向 QWidget 派生对象）
    func getPtr(): Int64

    /// 设置样式表
    func setStyleSheet(styleSheet: String): Unit {
        withCString(styleSheet) {c => unsafe { qWidgetSetStyleSheet(getPtr(), c) }}
    }

    /// 获取样式表
    func styleSheet(): String {
        unsafe {
            let cstr = qWidgetStyleSheet(getPtr())
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    /// 设置 objectName（QSS 的 `#id` 选择器依赖它）
    func setObjectName(name: String): Unit {
        withCString(name) {c => unsafe { qWidgetSetObjectName(getPtr(), c) }}
    }

    /// 设置最小尺寸
    func setMinimumSize(width: Int32, height: Int32): Unit {
        unsafe {
            qWidgetSetMinimumSize(getPtr(), width, height)
        }
    }

    /// 设置最大尺寸
    func setMaximumSize(width: Int32, height: Int32): Unit {
        unsafe {
            qWidgetSetMaximumSize(getPtr(), width, height)
        }
    }

    /// 设置固定尺寸（最小 = 最大；native `qWidgetSetFixedSize` 早已存在，
    /// 此前只有 `QWidget` 类包了它，QLabel/QPushButton 等要"钉死尺寸"只能绕道 min+max，这里补齐）
    func setFixedSize(width: Int32, height: Int32): Unit {
        unsafe {
            qWidgetSetFixedSize(getPtr(), width, height)
        }
    }

    /// 设置可见性
    func setVisible(visible: Bool): Unit {
        unsafe {
            qWidgetSetVisible(getPtr(), if (visible) {
                1
            } else {
                0
            })
        }
    }

    /// 是否可见
    func isVisible(): Bool {
        unsafe {
            return qWidgetIsVisible(getPtr()) == 1
        }
    }

    /// 设置启用状态
    func setEnabled(enabled: Bool): Unit {
        unsafe {
            qWidgetSetEnabled(getPtr(), if (enabled) {
                1
            } else {
                0
            })
        }
    }

    /// 是否启用
    func isEnabled(): Bool {
        unsafe {
            return qWidgetIsEnabled(getPtr()) == 1
        }
    }

    /// 当前宽度（像素）
    func width(): Int32 {
        unsafe {
            qWidgetWidth(getPtr())
        }
    }

    /// 当前高度（像素）
    func height(): Int32 {
        unsafe {
            qWidgetHeight(getPtr())
        }
    }

    /// 左上角 X（屏幕坐标；对子控件是相对父控件）
    ///
    /// 补齐原因：`width()/height()` 早有默认实现，`x()/y()` 却只有 `QWidget` 类自带，
    /// 于是"按另一个控件的位置来定位"（如轻提示相对主窗口）在只拿到 `QtWidget` 时做不了。
    func x(): Int32 {
        unsafe {
            qWidgetX(getPtr())
        }
    }

    /// 左上角 Y（屏幕坐标；对子控件是相对父控件）
    func y(): Int32 {
        unsafe {
            qWidgetY(getPtr())
        }
    }

    /// 移动控件（屏幕坐标；有父控件时是相对父控件）
    ///
    /// 与 `x()/y()` 一样下沉到接口：轻提示这类"按锚点定位"的组件，卡片可能是
    /// `QEventWidget`（自绘）而不一定是 `QWidget` 类，只有接口上有才能用。
    func move(x: Int32, y: Int32): Unit {
        unsafe {
            qWidgetMove(getPtr(), x, y)
        }
    }

    /// 显示控件/窗口
    func show(): Unit {
        unsafe {
            qWidgetShow(getPtr())
        }
    }

    /// 隐藏控件/窗口
    func hide(): Unit {
        unsafe {
            qWidgetHide(getPtr())
        }
    }

    /// 按内容自适应尺寸
    func adjustSize(): Unit {
        unsafe {
            qWidgetAdjustSize(getPtr())
        }
    }

    /// 设置窗口标志（`WindowFlags.*` 按位或）
    func setWindowFlags(flags: Int32): Unit {
        unsafe {
            qWidgetSetWindowFlags(getPtr(), flags)
        }
    }

    /// 读回窗口标志
    func windowFlags(): Int32 {
        unsafe {
            qWidgetWindowFlags(getPtr())
        }
    }

    // 注：**没有** `setAttribute` —— 它带可选命名参数（`on!: Bool = true`），
    // 而仓颉不允许抽象函数带可选参数。`QWidget` 与 `QEventWidget` 各自提供带默认值的版本。

    /// 读回控件属性
    func testAttribute(attribute: Int32): Bool {
        unsafe {
            qWidgetTestAttribute(getPtr(), attribute) == 1
        }
    }

    /// 设置布局（传 `layout.getPtr()`）
    func setLayout(layoutPtr: Int64): Unit {
        unsafe {
            qWidgetSetLayout(getPtr(), layoutPtr)
        }
    }

    /// 窗口关闭回调（可捕获局部变量；事件过滤器拦截 `QEvent::Close`）
    ///
    /// 此前只有 `QWidget` 类有，`QMainWindow` 这类"独立包装的顶层窗口"拿不到 ——
    /// 于是"关窗即停轮询/退出应用"只能靠默认的 lastWindowClosed 行为。返回注册 id，
    /// 断开时交给 `disconnectClose(id)` 清理闭包。
    func setOnCloseCapture(callback: () -> Unit): Int64 {
        let id = registerObjectVoidCallback(getPtr(), callback)
        unsafe {
            qWidgetConnectCloseId(getPtr(), id)
        }
        return id
    }

    /// 断开窗口关闭回调
    func disconnectClose(callbackId: Int64): Unit {
        let objectPtr = getPtr()
        if (objectPtr != 0) {
            unsafe {
                qWidgetDisconnectClose(objectPtr)
            }
        }
        if (callbackId != 0) {
            unregisterObjectVoidCallback(objectPtr, callbackId)
        }
    }
}

/// 完整控件接口：资源管理（QtResource）+ 通用能力（QtWidgetCore）
public interface QtWidget <: QtResource & QtWidgetCore {}
