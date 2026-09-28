package cjqt6.resource

// ============================================================
// 运行时资源包（.rcc）（缺口 G12）
// ------------------------------------------------------------
// 背景：仓库此前没有任何 .qrc / .rcc 链路，`qrc:/...` 路径在运行时无处可寻
// —— QML、图标、样式表、翻译只能以松散文件形式随程序分发，靠"绝对路径 +
// 工作目录约定"加载（既有示例均如此）。
//
// 本类型把 Qt 的 QResource::registerResource / unregisterResource 暴露出来：
// 程序启动时注册随程序分发的 .rcc 包，之后即可用 `:/xxx` 路径访问其中资源：
//     let pack = ResourcePack("./res/app.rcc")
//     if (!pack.register()) { /* 降级为文件系统路径加载 */ }
//     engine.loadUrl("qrc:/qml/Settings.qml")
//     quickWidget.setSourceUrl("qrc:/qml/Settings.qml")
//
// 资源包由 Qt 自带的 rcc 工具生成：
//     rcc --binary -o app.rcc app.qrc
// 其中 app.qrc 形如：
//     <RCC><qresource prefix="/qml"><file>Settings.qml</file></qresource></RCC>
//
// 注意：Qt 资源系统是**进程级全局**的，同一文件重复注册时 Qt 内部引用计数
// 递增，未注销的注册会一直保留到进程退出，因此请成对使用 register/unregister。
// ============================================================

foreign func qResourceRegister(rccPath: CString): Bool

foreign func qResourceUnregister(rccPath: CString): Bool

foreign func qResourceExists(path: CString): Bool

/// 查询资源是否存在；`path` 形如 `":/qml/Settings.qml"`
///
/// 已注册 .rcc 包内的条目返回 true；磁盘上的真实路径同样返回 true。
public func resourceExists(path: String): Bool {
    unsafe {
        let c = LibC.mallocCString(path)
        let exists = qResourceExists(c)
        LibC.free(c)
        exists
    }
}

/// 运行时资源包（`.rcc`）：注册后进程内可用 `":/..."` 路径访问包内资源
public class ResourcePack {
    private let path: String
    private var registered: Bool = false

    /// path: `.rcc` 文件路径（相对路径按进程当前工作目录解析）
    public init(path: String) {
        this.path = path
    }

    /// 注册资源包；已注册时直接返回 true（幂等，不重复注册）
    public func register(): Bool {
        if (registered) {
            return true
        }
        let ok = unsafe {
            let c = LibC.mallocCString(path)
            let r = qResourceRegister(c)
            LibC.free(c)
            r
        }
        if (ok) {
            registered = true
        }
        return ok
    }

    /// 注销资源包；未注册（或已注销）时直接返回 false（幂等）
    public func unregister(): Bool {
        if (!registered) {
            return false
        }
        let ok = unsafe {
            let c = LibC.mallocCString(path)
            let r = qResourceUnregister(c)
            LibC.free(c)
            r
        }
        registered = false
        return ok
    }

    /// 本实例是否已注册（仅反映本对象的注册状态）
    public func isRegistered(): Bool {
        registered
    }

    /// 资源包文件路径
    public func getPath(): String {
        path
    }
}
