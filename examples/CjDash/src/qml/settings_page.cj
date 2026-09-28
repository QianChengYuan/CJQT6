package CjDash.qml

import cjqt6.core.*
import cjqt6.qml.*
import CjDash.app.*

// ============================================================
// M4 QML 页面：把 QML 嵌进 Widgets 布局（QQuickWidget 继承 QtWidget，可直接 addWidget）
// ------------------------------------------------------------
// 实测约束（都写进方案 0.3 了）：
//   - **G12**：仓库无 `.qrc`（本示例也没启用 ResourcePack），`qrc:/...` 加载不到 ——
//     必须传**文件系统绝对路径**（相对路径按进程 CWD 解析，部署后不可靠）；
//   - **G22**：`QQuickWidget` 只封装了 `setSource/setSourceUrl/rootObject/setResizeMode/engine`，
//     **没有 `status()` / `hasErrors()` / `rootContext()` / `setContextProperty*`**
//     （这些在 `QQmlApplicationEngine` 上才有）。所以嵌入式 QML 既查不到加载状态、
//     也无法从仓颉侧推值进去 —— 本页做成自包含展示页，加载与否用"根对象可实例化"判定；
//   - **G21**：`QQuickItem` 没有 property getter/setter，QML → 仓颉回传同样做不了。
//
// 主题联动（M5 收尾修复）：因为推不进"当前主题"，切换深浅色时改为**换一份皮肤文件重新加载**：
//   深色 → `Settings.qml`；浅色 → `SettingsLight.qml`（两者内容一致、只有配色不同）。
// ============================================================

// 模块级引用（CFunc 回调不能捕获局部变量）
var gSettingsPage: ?SettingsPage = None

public func settingsPage(): ?SettingsPage {
    gSettingsPage
}

public class SettingsPage {
    public let widget: QQuickWidget

    private let qmlDir: String
    /// 当前已加载的皮肤文件（深/浅两套；自测断言用）
    private var currentFile: String = ""
    private var loadedDark: Bool = false
    private var disposed: Bool = false

    /// qmlDir: QML 文件所在目录（传绝对路径）
    public init(qmlDir: String) {
        this.qmlDir = qmlDir
        this.widget = QQuickWidget()
        widget.setResizeMode(ResizeMode.SizeRootObjectToView) // 根项跟随视图尺寸
        widget.resize(640, 420)
        loadForTheme(Theme.isDark()) // 按当前主题选皮肤（本地文件为同步加载）
        gSettingsPage = this
    }

    /// 跟随应用主题：需要换皮肤时重新加载对应的 QML 文件
    ///
    /// 之所以"重加载"而不是"改属性"：见文件头 G21/G22 —— 嵌入式 QML 没有属性通道。
    /// 幂等：主题没变就不动（避免无谓重建 QML 组件）。
    public func applyTheme(): Unit {
        if (disposed) {
            return
        }
        let dark = Theme.isDark()
        if (dark != loadedDark) {
            loadForTheme(dark)
        }
    }

    /// 当前加载的 QML 文件路径
    public func qmlFile(): String {
        currentFile
    }

    /// 当前是否为深色皮肤（自测断言用）
    public func isDarkSkin(): Bool {
        loadedDark
    }

    /// 根对象是否已实例化 —— QML 加载成功的可观测证据
    /// （QQuickWidget 没有 status()/hasErrors()，见 G22）
    public func rootObjectReady(): Bool {
        widget.rootObject().isValid()
    }

    /// QML 引擎指针（非 0 说明引擎已建立）
    public func enginePtr(): Int64 {
        widget.engine()
    }

    /// 释放：rootObject() 是借用包装（根项归视图所有），只释放控件本身
    public func dispose(): Unit {
        if (disposed) {
            return
        }
        gSettingsPage = None
        widget.close()
        disposed = true
    }

    /// 换成指定主题的皮肤文件
    private func loadForTheme(dark: Bool): Unit {
        loadedDark = dark
        if (dark) {
            currentFile = "${qmlDir}/Settings.qml"
        } else {
            currentFile = "${qmlDir}/SettingsLight.qml"
        }
        widget.setSource(currentFile)
    }
}
