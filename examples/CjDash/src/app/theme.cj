package CjDash.app

import cjqt6.core.*

// ============================================================
// 主题：深浅两套 QSS + 运行时切换（M1）
// ------------------------------------------------------------
// 色值统一取自 app/palette.cj（单一数据源，M3 的自绘指标卡复用同一套色值）。
// QSS 以常量字符串内嵌，**不走 .qrc**（G12 已提供 ResourcePack，但按方案约定本示例
// 不引入资源包；图标同样走文件系统路径）。
// ============================================================

/// 主题状态 + 应用入口
public class Theme {
    private static var dark: Bool = true

    /// 当前是否深色
    public static func isDark(): Bool {
        dark
    }

    /// 当前调色板（M3 自绘从同一处取色，保证与 QSS 不漂移）
    public static func palette(): Palette {
        paletteOf(dark)
    }

    /// 切换深浅色并立即应用；返回切换后是否深色
    public static func toggle(): Bool {
        dark = !dark
        apply()
        return dark
    }

    /// 显式指定并应用
    public static func setDark(value: Bool): Unit {
        dark = value
        apply()
    }

    /// 应用当前主题到整个应用（须在 QApplication 创建之后调用）
    public static func apply(): Unit {
        QApp.setStyleSheet(qss())
    }

    /// 当前主题的完整 QSS
    public static func qss(): String {
        if (dark) {
            darkQss()
        } else {
            lightQss()
        }
    }
}

/// 深色主题 QSS
public func darkQss(): String {
    qssFor(DARK)
}

/// 浅色主题 QSS
public func lightQss(): String {
    qssFor(LIGHT)
}

/// 按调色板生成 QSS（深浅共用同一套规则，只换色值）
func qssFor(p: Palette): String {
    let bgBase = p.bgBase.hex()
    let bgPanel = p.bgPanel.hex()
    let bgElevated = p.bgElevated.hex()
    let border = p.border.hex()
    let textPrimary = p.textPrimary.hex()
    let textSecondary = p.textSecondary.hex()
    let textMuted = p.textMuted.hex()
    let accent = p.accent.hex()
    let onAccent = p.onAccent.hex()

    """
    /* ---------- 基础 ---------- */
    QWidget {
        background-color: ${bgBase};
        color: ${textPrimary};
        font-family: "Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", sans-serif;
        font-size: 12px;
    }
    QMainWindow, QDialog {
        background-color: ${bgBase};
    }
    QToolTip {
        background-color: ${bgElevated};
        color: ${textPrimary};
        border: 1px solid ${border};
        padding: 4px 6px;
    }

    /* ---------- 菜单栏 / 菜单 ---------- */
    QMenuBar {
        background-color: ${bgPanel};
        color: ${textSecondary};
        border-bottom: 1px solid ${border};
        padding: 2px 6px;
    }
    QMenuBar::item {
        background: transparent;
        padding: 5px 10px;
        border-radius: 4px;
    }
    QMenuBar::item:selected {
        background-color: ${bgElevated};
        color: ${textPrimary};
    }
    QMenu {
        background-color: ${bgPanel};
        color: ${textPrimary};
        border: 1px solid ${border};
        padding: 4px;
    }
    QMenu::item {
        padding: 5px 24px 5px 12px;
        border-radius: 4px;
    }
    QMenu::item:selected {
        background-color: ${accent};
        color: ${onAccent};
    }
    QMenu::separator {
        height: 1px;
        background: ${border};
        margin: 4px 8px;
    }

    /* ---------- 状态栏 ---------- */
    QStatusBar {
        background-color: ${bgPanel};
        color: ${textSecondary};
        border-top: 1px solid ${border};
    }
    QStatusBar::item {
        border: none;
    }

    /* ---------- 分栏 ---------- */
    QSplitter::handle {
        background-color: ${border};
    }
    QSplitter::handle:horizontal {
        width: 1px;
    }
    QSplitter::handle:hover {
        background-color: ${accent};
    }

    /* ---------- 树 ---------- */
    QTreeWidget, QTreeView {
        background-color: ${bgPanel};
        alternate-background-color: ${bgElevated};
        color: ${textPrimary};
        border: 1px solid ${border};
        border-radius: 6px;
        outline: none;
    }
    QTreeWidget::item, QTreeView::item {
        padding: 4px 6px;
        border-radius: 4px;
    }
    QTreeWidget::item:selected, QTreeView::item:selected {
        background-color: ${accent};
        color: ${onAccent};
    }
    QTreeWidget::item:hover, QTreeView::item:hover {
        background-color: ${bgElevated};
    }
    QHeaderView::section {
        background-color: ${bgElevated};
        color: ${textSecondary};
        border: none;
        border-bottom: 1px solid ${border};
        padding: 6px 8px;
    }

    /* ---------- 页签 ---------- */
    QTabWidget::pane {
        background-color: ${bgPanel};
        border: 1px solid ${border};
        border-radius: 6px;
        top: -1px;
    }
    QTabBar::tab {
        background-color: ${bgBase};
        color: ${textSecondary};
        padding: 7px 16px;
        margin-right: 2px;
        border: 1px solid ${border};
        border-bottom: none;
        border-top-left-radius: 6px;
        border-top-right-radius: 6px;
    }
    QTabBar::tab:selected {
        background-color: ${bgPanel};
        color: ${textPrimary};
        border-bottom: 2px solid ${accent};
    }
    QTabBar::tab:hover {
        color: ${textPrimary};
    }

    /* ---------- 按钮 ---------- */
    QPushButton {
        background-color: ${bgElevated};
        color: ${textPrimary};
        border: 1px solid ${border};
        border-radius: 6px;
        padding: 6px 14px;
    }
    QPushButton:hover {
        border-color: ${accent};
    }
    QPushButton:pressed {
        background-color: ${accent};
        color: ${onAccent};
    }
    QPushButton:disabled {
        color: ${textMuted};
    }

    /* ---------- 标签 ---------- */
    QLabel {
        background: transparent;
        color: ${textSecondary};
    }
    """
}
