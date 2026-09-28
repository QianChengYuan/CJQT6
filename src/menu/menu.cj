package cjqt6.menu

import cjqt6.core.*

// FFI 声明
// ============================================================

// QWidget公共函数
foreign func qWidgetShow(ptr: Int64): Unit

foreign func qWidgetHide(ptr: Int64): Unit

foreign func qWidgetResize(ptr: Int64, width: Int32, height: Int32): Unit

foreign func qWidgetDelete(ptr: Int64): Unit

// QMenuBar
foreign func qMenuBarCreate(): Int64

foreign func qMenuBarAddMenu(ptr: Int64, title: CString): Int64

foreign func qMenuBarDelete(ptr: Int64): Unit

// QMenu
foreign func qMenuCreate(title: CString): Int64

foreign func qMenuAddAction(ptr: Int64, text: CString): Int64

foreign func qMenuAddActionByPtr(menuPtr: Int64, actionPtr: Int64): Unit

foreign func qMenuAddSeparator(ptr: Int64): Int64

foreign func qMenuAddMenu(ptr: Int64, title: CString): Int64

foreign func qMenuSetTitle(ptr: Int64, title: CString): Unit

foreign func qMenuPopup(ptr: Int64, x: Int32, y: Int32): Unit

foreign func qMenuDelete(ptr: Int64): Unit

// QAction
foreign func qActionCreate(text: CString): Int64

foreign func qActionSetText(ptr: Int64, text: CString): Unit

foreign func qActionText(ptr: Int64): CString

foreign func qActionSetShortcut(ptr: Int64, shortcut: CString): Unit

foreign func qActionSetCheckable(ptr: Int64, checkable: Bool): Unit

foreign func qActionIsCheckable(ptr: Int64): Bool

foreign func qActionSetChecked(ptr: Int64, checked: Bool): Unit

foreign func qActionIsChecked(ptr: Int64): Bool

foreign func qActionSetEnabled(ptr: Int64, enabled: Bool): Unit

foreign func qActionIsEnabled(ptr: Int64): Bool

foreign func qActionSetVisible(ptr: Int64, visible: Bool): Unit

foreign func qActionIsVisible(ptr: Int64): Bool

foreign func qActionConnectTriggered(ptr: Int64, callback: VoidCallback): Unit

foreign func qActionDisconnectTriggered(ptr: Int64): Unit

foreign func qActionDelete(ptr: Int64): Unit

// P1c：闭包捕获 id 版连接（native 仅保存 id，信号触发时回调顶层调度器）
foreign func qActionConnectTriggeredId(ptr: Int64, id: Int64): Unit

// 统一信号表清理（native bridge_signal.cpp；与 core 各封装类 close 范式一致）
foreign func qSignalCleanup(ptr: Int64): Unit

// QToolBar
foreign func qToolBarCreate(title: CString): Int64

foreign func qToolBarAddAction(ptr: Int64, actionPtr: Int64): Unit

foreign func qToolBarAddSeparator(ptr: Int64): Unit

foreign func qToolBarAddWidget(ptr: Int64, widgetPtr: Int64): Unit

foreign func qToolBarSetMovable(ptr: Int64, movable: Bool): Unit

foreign func qToolBarDelete(ptr: Int64): Unit

// QStatusBar
foreign func qStatusBarCreate(): Int64

foreign func qStatusBarShowMessage(ptr: Int64, message: CString, timeout: Int32): Unit

foreign func qStatusBarClearMessage(ptr: Int64): Unit

foreign func qStatusBarAddWidget(ptr: Int64, widgetPtr: Int64, stretch: Int32): Unit

foreign func qStatusBarDelete(ptr: Int64): Unit

// QMainWindow
foreign func qMainWindowCreate(): Int64

foreign func qMainWindowSetMenuBar(ptr: Int64, menuBarPtr: Int64): Unit

foreign func qMainWindowAddToolBar(ptr: Int64, toolBarPtr: Int64): Unit

foreign func qMainWindowSetStatusBar(ptr: Int64, statusBarPtr: Int64): Unit

foreign func qMainWindowSetCentralWidget(ptr: Int64, widgetPtr: Int64): Unit

foreign func qMainWindowSetWindowTitle(ptr: Int64, title: CString): Unit

foreign func qMainWindowDelete(ptr: Int64): Unit

foreign func qMainWindowMenuBar(ptr: Int64): Int64

foreign func qMainWindowStatusBar(ptr: Int64): Int64

// ============================================================
// QAction - 动作类
// ============================================================

public class QAction <: QtResource {
    private var ptr: Int64 = 0
    private var closed: Bool = false
    /// 是否拥有原生对象所有权：init(text) 创建的对象为 true；init(ptr) 包装（menu.addAction 等返回）为 false，
    /// close() 只标记关闭、不删除底层对象（避免删除仍被菜单/工具栏引用的动作导致悬垂或二次释放）
    private var owned: Bool = true

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init(text: String) {
        unsafe {
            var cstr = LibC.mallocCString(text)
            ptr = qActionCreate(cstr)
            LibC.free(cstr)
            if (ptr == 0) {
                throw CreateFailedException("QAction 创建失败")
            }
        }
        owned = true
        trackObject(ptr)
    }

    // 内部构造函数（从指针创建，不获取所有权）
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init(ptr: Int64) {
        if (ptr == 0) {
            throw CreateFailedException("QAction 指针为空")
        }
        this.ptr = ptr
        this.owned = false
        closed = false
        // 借用包装同样要注册存活表：否则地址复用时会被陈旧死条目误判失效（见 reverse_invalidation_test.cj）
        trackObject(ptr)
    }

    public func setText(text: String): Unit {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(text)
            qActionSetText(ptr, cstr)
            LibC.free(cstr)
        }
    }

    public func text(): String {
        checkValid()
        unsafe {
            let cstr = qActionText(ptr)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    public func setShortcut(shortcut: String): Unit {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(shortcut)
            qActionSetShortcut(ptr, cstr)
            LibC.free(cstr)
        }
    }

    public func setCheckable(checkable: Bool): Unit {
        checkValid()
        unsafe {
            qActionSetCheckable(ptr, checkable)
        }
    }

    public func isCheckable(): Bool {
        checkValid()
        unsafe {
            qActionIsCheckable(ptr)
        }
    }

    public func setChecked(checked: Bool): Unit {
        checkValid()
        unsafe {
            qActionSetChecked(ptr, checked)
        }
    }

    public func isChecked(): Bool {
        checkValid()
        unsafe {
            qActionIsChecked(ptr)
        }
    }

    public func setEnabled(enabled: Bool): Unit {
        checkValid()
        unsafe {
            qActionSetEnabled(ptr, enabled)
        }
    }

    public func isEnabled(): Bool {
        checkValid()
        unsafe {
            qActionIsEnabled(ptr)
        }
    }

    public func setVisible(visible: Bool): Unit {
        checkValid()
        unsafe {
            qActionSetVisible(ptr, visible)
        }
    }

    public func isVisible(): Bool {
        checkValid()
        unsafe {
            qActionIsVisible(ptr)
        }
    }

    public func setOnTriggered(callback: VoidCallback): Unit {
        checkValid()
        unsafe {
            qActionConnectTriggered(ptr, callback)
        }
    }

    /// 设置触发回调（可捕获局部变量；P1c 闭包捕获），返回 SignalConnection 句柄
    /// 闭包注册到对象名下，close() 时自动注销（即使句柄被丢弃也不滞留注册表）
    public func setOnTriggeredCapture(callback: () -> Unit): SignalConnection {
        checkValid()
        let id = registerObjectVoidCallback(ptr, callback)
        unsafe {
            qActionConnectTriggeredId(ptr, id)
        }
        return SignalConnection.createCapturing(ptr, SIGNAL_TRIGGERED, WIDGET_TYPE_ACTION, id)
    }

    public func disconnect(): Unit {
        checkValid()
        unsafe {
            qActionDisconnectTriggered(ptr)
        }
    }

    public func getPtr(): Int64 {
        return ptr
    }

    public func isClosed(): Bool {
        return closed
    }

    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    /// throws: NullPointerException 空指针访问时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("QAction 已经被释放")
        }
        if (ptr == 0) {
            throw NullPointerException("QAction 指针为空")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QAction 底层 Qt 对象已失效")
        }
    }

    /// 关闭资源，释放Qt对象（仅 owned 动作删除底层对象；借用包装只标记关闭）
    public func close(): Unit {
        if (!closed && ptr != 0) {
            // 统一注销本对象名下 Capture 闭包
            unregisterObjectVoidCallbacks(ptr)
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe {
                qSignalCleanup(ptr)
                if (owned) {
                    qActionDelete(ptr)
                }
            }
            closed = true
            ptr = 0
        }
    }

    /// 删除动作（兼容旧API）
    public func delete(): Unit {
        close()
    }
}

// ============================================================
// QMenu - 菜单类
// ============================================================

/// 菜单类
/// 支持资源管理，可使用 try-with-resources 自动释放
public class QMenu <: QtWidget {
    private var ptr: Int64 = 0
    private var closed: Bool = false
    private let ownsPtr: Bool

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init(title: String) {
        unsafe {
            var cstr = LibC.mallocCString(title)
            ptr = qMenuCreate(cstr)
            LibC.free(cstr)
            if (ptr == 0) {
                throw CreateFailedException("QMenu 创建失败")
            }
        }
        ownsPtr = true
        trackObject(ptr)
    }

    // 内部构造函数（从指针创建，不获取所有权）
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init(ptr: Int64) {
        if (ptr == 0) {
            throw CreateFailedException("QMenu 指针为空")
        }
        this.ptr = ptr
        this.ownsPtr = false
        this.closed = false
        // 借用包装同样要注册存活表：否则地址复用时会被陈旧死条目误判失效（见 reverse_invalidation_test.cj）。
        // 借用分支的 close() 不会 untrack（整体被 ownsPtr 门控），故不会误删他人条目。
        trackObject(ptr)
    }

    public func addAction(text: String): QAction {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(text)
            let actionPtr = qMenuAddAction(ptr, cstr)
            LibC.free(cstr)
            return QAction(actionPtr)
        }
    }

    // 通过指针添加已存在的QAction
    public func addActionPtr(actionPtr: Int64): Unit {
        checkValid()
        unsafe {
            qMenuAddActionByPtr(ptr, actionPtr)
        }
    }

    public func addSeparator(): Unit {
        checkValid()
        unsafe {
            qMenuAddSeparator(ptr)
        }
    }

    public func addMenu(title: String): QMenu {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(title)
            let menuPtr = qMenuAddMenu(ptr, cstr)
            LibC.free(cstr)
            return QMenu(menuPtr)
        }
    }

    public func setTitle(title: String): Unit {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(title)
            qMenuSetTitle(ptr, cstr)
            LibC.free(cstr)
        }
    }

    public func popup(globalX: Int32, globalY: Int32): Unit {
        checkValid()
        unsafe {
            qMenuPopup(ptr, globalX, globalY)
        }
    }

    public func getPtr(): Int64 {
        return ptr
    }

    public func isClosed(): Bool {
        return closed
    }

    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// throws: NullPointerException 空指针访问时抛出
    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("QMenu 已经被释放")
        }
        if (ptr == 0) {
            throw NullPointerException("QMenu 指针为空")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QMenu 底层 Qt 对象已失效")
        }
    }

    /// 关闭资源，释放Qt对象（仅 ownsPtr=true 时删除C++对象）
    public func close(): Unit {
        if (!closed && ptr != 0 && ownsPtr) {
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                closed = true
                ptr = 0
                return
            }
            untrackObject(ptr)
            unsafe {
                qMenuDelete(ptr)
            }
        }
        closed = true
        ptr = 0
    }

    /// 删除菜单（兼容旧API）
    public func delete(): Unit {
        close()
    }
}

// ============================================================
// QMenuBar - 菜单栏类
// ============================================================

public class QMenuBar <: QtWidget {
    private var ptr: Int64 = 0
    private var closed: Bool = false
    /// 是否拥有底层对象：借用构造（QMainWindow 持有的菜单栏）为 false，close() 只注销不删除
    private var ownsPtr: Bool = true

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init() {
        unsafe {
            ptr = qMenuBarCreate()
            if (ptr == 0) {
                throw CreateFailedException("QMenuBar 创建失败")
            }
        }
        trackObject(ptr)
    }

    /// 从已有指针包装（**不取得所有权**）：用于借用 QMainWindow 持有的菜单栏。
    /// close() 只标记关闭，不删除底层对象。
    /// throws: CreateFailedException 指针为空时抛出
    public init(ptr: Int64) {
        if (ptr == 0) {
            throw CreateFailedException("QMenuBar 指针为空")
        }
        this.ptr = ptr
        this.ownsPtr = false
        this.closed = false
        // 借用包装同样要注册存活表：否则地址复用时会被陈旧死条目误判失效（见 reverse_invalidation_test.cj）。
        // 借用分支的 close() 在 untrack 之前就返回，故不会误删他人条目。
        trackObject(ptr)
    }

    public func addMenu(title: String): QMenu {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(title)
            let menuPtr = qMenuBarAddMenu(ptr, cstr)
            LibC.free(cstr)
            return QMenu(menuPtr)
        }
    }

    public func getPtr(): Int64 {
        ptr
    }

    public func isClosed(): Bool {
        return closed
    }

    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    /// throws: NullPointerException 空指针访问时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("QMenuBar 已经被释放")
        }
        if (ptr == 0) {
            throw NullPointerException("QMenuBar 指针为空")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QMenuBar 底层 Qt 对象已失效")
        }
    }

    /// 关闭资源，释放Qt对象
    public func close(): Unit {
        if (!closed && ptr != 0) {
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            if (!ownsPtr) {
                // 借用包装：底层对象由 QMainWindow 持有，不可删除
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe {
                qMenuBarDelete(ptr)
            }
        }
        closed = true
        ptr = 0
    }

    /// 删除菜单栏（兼容旧API）
    public func delete(): Unit {
        close()
    }
}

// ============================================================
// QToolBar - 工具栏类
// ============================================================

public class QToolBar <: QtWidget {
    private var ptr: Int64 = 0
    private var closed: Bool = false

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init(title: String) {
        unsafe {
            var cstr = LibC.mallocCString(title)
            ptr = qToolBarCreate(cstr)
            LibC.free(cstr)
            if (ptr == 0) {
                throw CreateFailedException("QToolBar 创建失败")
            }
        }
        trackObject(ptr)
    }

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init() {
        unsafe {
            var cstr = LibC.mallocCString("")
            ptr = qToolBarCreate(cstr)
            LibC.free(cstr)
            if (ptr == 0) {
                throw CreateFailedException("QToolBar 创建失败")
            }
        }
        trackObject(ptr)
    }

    public func addAction(actionPtr: Int64): Unit {
        checkValid()
        unsafe {
            qToolBarAddAction(ptr, actionPtr)
        }
    }

    public func addSeparator(): Unit {
        checkValid()
        unsafe {
            qToolBarAddSeparator(ptr)
        }
    }

    public func addWidget(widgetPtr: Int64): Unit {
        checkValid()
        unsafe {
            qToolBarAddWidget(ptr, widgetPtr)
        }
    }

    public func setMovable(movable: Bool): Unit {
        checkValid()
        unsafe {
            qToolBarSetMovable(ptr, movable)
        }
    }

    public func getPtr(): Int64 {
        ptr
    }

    public func isClosed(): Bool {
        return closed
    }

    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// throws: NullPointerException 空指针访问时抛出
    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("QToolBar 已经被释放")
        }
        if (ptr == 0) {
            throw NullPointerException("QToolBar 指针为空")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QToolBar 底层 Qt 对象已失效")
        }
    }

    /// 关闭资源，释放Qt对象
    public func close(): Unit {
        if (!closed && ptr != 0) {
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe {
                qToolBarDelete(ptr)
            }
        }
        closed = true
        ptr = 0
    }

    /// 删除工具栏（兼容旧API）
    public func delete(): Unit {
        close()
    }
}

// ============================================================
// QStatusBar - 状态栏类
// ============================================================

public class QStatusBar <: QtWidget {
    private var ptr: Int64 = 0
    private var closed: Bool = false
    /// 是否拥有底层对象：借用构造（QMainWindow 持有的状态栏）为 false，close() 只注销不删除
    private var ownsPtr: Bool = true

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init() {
        unsafe {
            ptr = qStatusBarCreate()
            if (ptr == 0) {
                throw CreateFailedException("QStatusBar 创建失败")
            }
        }
        trackObject(ptr)
    }

    /// 从已有指针包装（**不取得所有权**）：用于借用 QMainWindow 持有的状态栏。
    /// close() 只标记关闭，不删除底层对象。
    /// throws: CreateFailedException 指针为空时抛出
    public init(ptr: Int64) {
        if (ptr == 0) {
            throw CreateFailedException("QStatusBar 指针为空")
        }
        this.ptr = ptr
        this.ownsPtr = false
        this.closed = false
        // 借用包装同样要注册存活表：否则地址复用时会被陈旧死条目误判失效（见 reverse_invalidation_test.cj）。
        // 借用分支的 close() 在 untrack 之前就返回，故不会误删他人条目。
        trackObject(ptr)
    }

    public func showMessage(message: String): Unit {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(message)
            qStatusBarShowMessage(ptr, cstr, 0)
            LibC.free(cstr)
        }
    }

    public func showMessageWithTimeout(message: String, timeout: Int32): Unit {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(message)
            qStatusBarShowMessage(ptr, cstr, timeout)
            LibC.free(cstr)
        }
    }

    public func clearMessage(): Unit {
        checkValid()
        unsafe {
            qStatusBarClearMessage(ptr)
        }
    }

    public func addWidget(widgetPtr: Int64): Unit {
        checkValid()
        unsafe {
            qStatusBarAddWidget(ptr, widgetPtr, 0)
        }
    }

    public func addWidgetWithStretch(widgetPtr: Int64, stretch: Int32): Unit {
        checkValid()
        unsafe {
            qStatusBarAddWidget(ptr, widgetPtr, stretch)
        }
    }

    public func getPtr(): Int64 {
        ptr
    }

    public func isClosed(): Bool {
        return closed
    }

    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// throws: NullPointerException 空指针访问时抛出
    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("QStatusBar 已经被释放")
        }
        if (ptr == 0) {
            throw NullPointerException("QStatusBar 指针为空")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QStatusBar 底层 Qt 对象已失效")
        }
    }

    /// 关闭资源，释放Qt对象
    public func close(): Unit {
        if (!closed && ptr != 0) {
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            if (!ownsPtr) {
                // 借用包装：底层对象由 QMainWindow 持有，不可删除
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe {
                qStatusBarDelete(ptr)
            }
        }
        closed = true
        ptr = 0
    }

    /// 删除状态栏（兼容旧API）
    public func delete(): Unit {
        close()
    }
}

// ============================================================
// QMainWindow - 主窗口类
// ============================================================

public class QMainWindow <: QtWidget {
    private var ptr: Int64 = 0
    private var closed: Bool = false

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init() {
        unsafe {
            ptr = qMainWindowCreate()
            if (ptr == 0) {
                throw CreateFailedException("QMainWindow 创建失败")
            }
        }
        trackObject(ptr)
    }

    public func show(): Unit {
        checkValid()
        unsafe {
            qWidgetShow(ptr)
        }
    }

    public func hide(): Unit {
        checkValid()
        unsafe {
            qWidgetHide(ptr)
        }
    }

    /// 设置窗口标题（Qt 惯用名，与 `setTitle` 等价）
    public func setWindowTitle(title: String): Unit {
        setTitle(title)
    }

    public func setTitle(title: String): Unit {
        checkValid()
        unsafe {
            var cstr = LibC.mallocCString(title)
            qMainWindowSetWindowTitle(ptr, cstr)
            LibC.free(cstr)
        }
    }

    public func resize(width: Int32, height: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetResize(ptr, width, height)
        }
    }

    /// 取得已有菜单栏（**借用**：对象由 QMainWindow 持有，请勿 close()）。
    /// Qt 语义：未设置时 menuBar() 会创建一个空菜单栏，故返回值必然可用。
    public func menuBar(): QMenuBar {
        checkValid()
        return QMenuBar(unsafe { qMainWindowMenuBar(ptr) })
    }

    /// 取得已有状态栏（**借用**：对象由 QMainWindow 持有，请勿 close()）。
    /// Qt 语义：未设置状态栏时返回 None。
    public func statusBar(): ?QStatusBar {
        checkValid()
        let sbPtr = unsafe { qMainWindowStatusBar(ptr) }
        if (sbPtr == 0) {
            return None
        }
        return Some(QStatusBar(sbPtr))
    }

    /// 设置菜单栏（接收控件对象，避免裸指针误配）
    public func setMenuBar(menuBar: QtResource): Unit {
        setMenuBar(menuBar.getPtr())
    }

    /// 设置状态栏（接收控件对象）
    public func setStatusBar(statusBar: QtResource): Unit {
        setStatusBar(statusBar.getPtr())
    }

    /// 设置中心部件（接收控件对象）
    public func setCentralWidget(widget: QtResource): Unit {
        setCentralWidget(widget.getPtr())
    }

    /// 添加工具条（接收控件对象）
    public func addToolBar(toolBar: QtResource): Unit {
        addToolBar(toolBar.getPtr())
    }

    public func setMenuBar(menuBarPtr: Int64): Unit {
        checkValid()
        unsafe {
            qMainWindowSetMenuBar(ptr, menuBarPtr)
        }
    }

    public func addToolBar(toolBarPtr: Int64): Unit {
        checkValid()
        unsafe {
            qMainWindowAddToolBar(ptr, toolBarPtr)
        }
    }

    public func setStatusBar(statusBarPtr: Int64): Unit {
        checkValid()
        unsafe {
            qMainWindowSetStatusBar(ptr, statusBarPtr)
        }
    }

    public func setCentralWidget(widgetPtr: Int64): Unit {
        checkValid()
        unsafe {
            qMainWindowSetCentralWidget(ptr, widgetPtr)
        }
    }

    public func getPtr(): Int64 {
        ptr
    }

    public func isClosed(): Bool {
        return closed
    }

    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    /// throws: NullPointerException 空指针访问时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("QMainWindow 已经被释放")
        }
        if (ptr == 0) {
            throw NullPointerException("QMainWindow 指针为空")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QMainWindow 底层 Qt 对象已失效")
        }
    }

    /// 关闭资源，释放Qt对象
    public func close(): Unit {
        if (!closed && ptr != 0) {
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe {
                qMainWindowDelete(ptr)
            }
        }
        closed = true
        ptr = 0
    }

    /// 删除主窗口（兼容旧API）
    public func delete(): Unit {
        close()
    }
}
