package CjDash.ui

import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.sql.*
import cjqt6.views.*
import cjqt6.widgets.*
import CjDash.app.*
import CjDash.data.*

// ============================================================
// M2 历史页：模型/视图 + 代理层过滤
// ------------------------------------------------------------
// 链路：`QSqlTableModel(视图 metric_view)` → `QSortFilterProxyModel` → `QTableView`
//   - 只用 `metric_view`（4 列：时间/指标/数值/单位），不需要隐藏列；
//   - `setModel(modelPtr: Int64)` 是 G1 补的重载：proxy 不是 QStandardItemModel /
//     QAbstractItemModel，此前挂不上视图；
//   - 释放顺序（G13）：view → proxy → source model → db，由 dispose() 保证。
// ============================================================

// 模块级引用（CFunc 回调不能捕获局部变量）
var gHistory: ?HistoryTab = None

/// 历史页实例（供其他 UI 模块刷新表格）
public func historyTab(): ?HistoryTab {
    gHistory
}

/// 关键字输入回调：CStringCallback 只传文本，直接转换即可（无需捕获控件）
let onKeywordChanged: CStringCallback = {
    cs: CString => if (let Some(h) <- gHistory) {
        h.applyFilter(cs.toString())
    }
}

public class HistoryTab {
    public let page: QWidget
    public let keyword: QLineEdit
    public let table: QTableView
    public let model: QSqlTableModel
    public let proxy: QSortFilterProxyModel
    public let summary: QLabel

    private var disposed: Bool = false

    /// connName: 必须与 `MetricStore` 的连接名一致
    public init(connName: String) {
        this.keyword = QLineEdit()
        keyword.setPlaceholder("按指标名过滤，如 temperature / humidity")
        keyword.setOnTextChanged(onKeywordChanged)

        // 数据源模型：直接挂在展示视图上
        this.model = QSqlTableModel(connName)
        model.setTable(METRIC_VIEW)

        // 代理层：按"指标"列（第 1 列）做忽略大小写的子串过滤
        this.proxy = QSortFilterProxyModel()
        proxy.setSourceModel(model.getPtr())
        proxy.setFilterKeyColumn(1)
        proxy.setFilterCaseSensitivity(CaseSensitivity.insensitive())

        this.table = QTableView()
        table.setModel(proxy.getPtr()) // G1
        table.setColumnWidth(0, 170) // 时间
        table.setColumnWidth(1, 150) // 指标
        table.setColumnWidth(2, 110) // 数值
        table.horizontalHeaderSetStretchLastSection(true)
        table.setShowGrid(false)

        this.summary = QLabel()

        this.page = QWidget()
        let layout = QVBoxLayout()
        layout.addWidget(keyword.getPtr())
        layout.addWidget(table.getPtr())
        layout.addWidget(summary.getPtr())
        page.setLayout(layout.getPtr())

        refresh() // 所有成员已初始化后才可调用成员函数
        gHistory = this
    }

    /// 关键字过滤（空串 = 显示全部）；返回过滤后的行数
    public func applyFilter(text: String): Int32 {
        proxy.setFilterFixedString(text)
        updateSummary()
        proxy.rowCount()
    }

    /// 数据变更后刷新（QSqlTableModel 重新 select，代理随之重算）
    ///
    /// 注意：`QSqlTableModel` 默认**按 256 行一批懒加载**，只调 `select()` 时
    /// `rowCount()` 只反映已取的那一批（实测 2100 行只显示 256 行）。
    /// 这里一次性取完，保证 `rowCount()` 就是真实行数、过滤也是全量过滤。
    public func refresh(): Unit {
        model.select()
        var guard: Int32 = 0
        while (model.canFetchMore() && guard < 10000) {
            model.fetchMore()
            guard = guard + 1
        }
        updateSummary()
    }

    /// 总条数（源模型）
    public func totalRows(): Int32 {
        model.rowCount()
    }

    /// 过滤后条数（代理）
    public func visibleRows(): Int32 {
        proxy.rowCount()
    }

    /// 释放：view → proxy → source model（G13 顺序；db 由 app_state 释放）
    public func dispose(): Unit {
        if (disposed) {
            return
        }
        gHistory = None
        table.close()
        proxy.close()
        model.close()
        keyword.close()
        summary.close()
        page.close()
        disposed = true
    }

    /// 汇总文案：可见/总数
    private func updateSummary(): Unit {
        summary.setText("显示 ${proxy.rowCount()} / 共 ${model.rowCount()} 条采样")
    }
}
