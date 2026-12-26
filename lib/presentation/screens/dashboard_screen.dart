import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/core/utils/date_formatter.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/widgets/bill_card.dart';
import 'package:dsk_bill_app/presentation/widgets/dsk_logo_widget.dart';

/// Shop Dashboard with Daily & Monthly Bill Reports (excludes drafts & deleted bills).
class DashboardScreen extends StatefulWidget {
  final VoidCallback onCreateNewBill;
  final VoidCallback onOpenProducts;
  final VoidCallback onOpenSavedBills;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenAccount;
  final ValueChanged<Bill> onPreviewBill;
  final ValueChanged<Bill> onEditBill;
  final ValueChanged<Bill> onDuplicateBill;
  final ValueChanged<Bill> onDeleteBill;

  const DashboardScreen({
    super.key,
    required this.onCreateNewBill,
    required this.onOpenProducts,
    required this.onOpenSavedBills,
    required this.onOpenSettings,
    required this.onOpenAccount,
    required this.onPreviewBill,
    required this.onEditBill,
    required this.onDuplicateBill,
    required this.onDeleteBill,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DateTime _selectedDay = DateTime.now();
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool _showMonthlyList = false;

  Future<void> _pickReportDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime(2015),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      setState(() => _selectedDay = picked);
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final settings = appState.settings;
    final dayBills = appState.billsForDate(_selectedDay);
    final dayTotal = appState.totalForDate(_selectedDay);
    final dayGst = appState.gstForDate(_selectedDay);
    final monthBills = appState.billsForMonth(_selectedMonth);
    final monthTotal = appState.totalForMonth(_selectedMonth);
    final monthGst = appState.gstForMonth(_selectedMonth);
    final monthCgst = appState.cgstForMonth(_selectedMonth);
    final monthSgst = appState.sgstForMonth(_selectedMonth);
    final monthIgst = appState.igstForMonth(_selectedMonth);
    final recentBills = appState.bills.take(5).toList();
    final isToday = _selectedDay.year == DateTime.now().year &&
        _selectedDay.month == DateTime.now().month &&
        _selectedDay.day == DateTime.now().day;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DSK Agency Billing'),
        actions: [
          if (appState.isSignedIn)
            IconButton(
              tooltip: 'Sync now',
              onPressed: appState.isSyncing ? null : () => appState.syncNow(),
              icon: appState.isSyncing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : const Icon(Icons.sync_rounded),
            ),
          IconButton(
            tooltip: 'Account & Cloud Sync',
            onPressed: widget.onOpenAccount,
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (appState.isSignedIn) {
            await appState.syncNow();
          }
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Branded Business Header Banner (Original DSK logo & exact details)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.deepPink, AppTheme.primaryPink],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.brandGold, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryPink.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  DskLogoWidget(
                    size: 72,
                    overrideBytes: settings.customLogoBytes,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          settings.companyName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          settings.ownerName,
                          style: const TextStyle(
                            color: AppTheme.brandGoldLight,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          settings.designation,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _CloudStatusChip(appState: appState),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Primary Action Buttons
            ElevatedButton.icon(
              onPressed: widget.onCreateNewBill,
              icon: const Icon(Icons.add_circle_rounded, size: 28),
              label: const Text('CREATE NEW CASH BILL'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(62),
                backgroundColor: AppTheme.brandBlack,
                foregroundColor: AppTheme.brandGoldLight,
                side: const BorderSide(color: AppTheme.brandGold, width: 1.8),
                textStyle: const TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.onOpenProducts,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: Text('Products (${appState.products.length})'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.onOpenSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Owner Settings'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Overview Stats Grid
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 700 ? 4 : 2;
                const spacing = 12.0;
                final tileWidth =
                    (constraints.maxWidth - (spacing * (columns - 1))) /
                        columns;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _StatCard(
                      width: tileWidth,
                      label: "Today's Sales",
                      value:
                          CurrencyFormatter.formatUi(appState.todayBilledAmount),
                      icon: Icons.today_rounded,
                      color: AppTheme.primaryPink,
                    ),
                    _StatCard(
                      width: tileWidth,
                      label: 'Final Bills',
                      value: '${appState.totalBillsCount}',
                      icon: Icons.receipt_long_rounded,
                      color: AppTheme.deepPink,
                    ),
                    _StatCard(
                      width: tileWidth,
                      label: 'Overall Sales',
                      value:
                          CurrencyFormatter.formatUi(appState.totalBilledAmount),
                      icon: Icons.account_balance_wallet_rounded,
                      color: AppTheme.successGreen,
                    ),
                    _StatCard(
                      width: tileWidth,
                      label: 'Next Bill No.',
                      value: appState.suggestNextBillNumber(),
                      icon: Icons.tag_rounded,
                      color: AppTheme.brandBlack,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),

            // ==================== DAILY REPORT ====================
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          color: AppTheme.primaryPink,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isToday
                                ? 'Daily Report (Today)'
                                : 'Daily Report',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.deepPink,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _pickReportDate,
                          icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                          label: Text(
                            DateFormatter.formatBillDate(_selectedDay),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      DateFormatter.formatDayName(_selectedDay),
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _MiniReportBox(
                            label: 'Bills Count',
                            value: '${dayBills.length}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniReportBox(
                            label: 'Total Sales',
                            value: CurrencyFormatter.formatUi(dayTotal),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniReportBox(
                            label: 'GST Collected',
                            value: CurrencyFormatter.formatUi(dayGst),
                          ),
                        ),
                      ],
                    ),
                    if (dayBills.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: dayBills
                            .map(
                              (b) => ActionChip(
                                label: Text(
                                  b.billNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.deepPink,
                                  ),
                                ),
                                backgroundColor: AppTheme.softPink,
                                side: const BorderSide(
                                  color: AppTheme.borderPink,
                                ),
                                onPressed: () => widget.onPreviewBill(b),
                              ),
                            )
                            .toList(),
                      ),
                    ] else
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          'No finalized bills for this date.',
                          style: TextStyle(color: AppTheme.textMuted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // ==================== MONTHLY REPORT ====================
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.bar_chart_rounded,
                          color: AppTheme.primaryPink,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Monthly Report',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.deepPink,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Previous month',
                          onPressed: () => _shiftMonth(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Text(
                          DateFormatter.formatMonthYear(_selectedMonth),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppTheme.textDark,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next month',
                          onPressed: () => _shiftMonth(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _MiniReportBox(
                            label: 'Monthly Bills',
                            value: '${monthBills.length}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniReportBox(
                            label: 'Monthly Sales',
                            value: CurrencyFormatter.formatUi(monthTotal),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniReportBox(
                            label: 'GST Total',
                            value: CurrencyFormatter.formatUi(monthGst),
                          ),
                        ),
                      ],
                    ),
                    if (monthGst > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'CGST: ${CurrencyFormatter.formatUi(monthCgst)}  •  SGST: ${CurrencyFormatter.formatUi(monthSgst)}  •  IGST: ${CurrencyFormatter.formatUi(monthIgst)}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                    if (monthBills.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => setState(
                            () => _showMonthlyList = !_showMonthlyList,
                          ),
                          icon: Icon(
                            _showMonthlyList
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                          ),
                          label: Text(
                            _showMonthlyList
                                ? 'Hide Monthly Bills'
                                : 'Show Monthly Bills (${monthBills.length})',
                          ),
                        ),
                      ),
                      if (_showMonthlyList)
                        ...monthBills.map(
                          (b) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${b.billNumber} • ${b.customerName.isEmpty ? "Unnamed" : b.customerName}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${DateFormatter.formatBillDate(b.billDate)} (${DateFormatter.formatDayName(b.billDate)})',
                            ),
                            trailing: Text(
                              CurrencyFormatter.formatUi(b.grandTotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppTheme.deepPink,
                              ),
                            ),
                            onTap: () => widget.onPreviewBill(b),
                          ),
                        ),
                    ] else
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          'No finalized bills for this month.',
                          style: TextStyle(color: AppTheme.textMuted),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (appState.pendingSyncCount > 0 || appState.draftsCount > 0) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.warningAmber.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.warningAmber.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppTheme.warningAmber,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${appState.draftsCount} draft(s) excluded from reports • ${appState.pendingSyncCount} waiting to sync.',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),

            // Recent Bills Header
            Row(
              children: [
                const Text(
                  'Recent Cash Bills',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.deepPink,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: widget.onOpenSavedBills,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('View All'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (recentBills.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 32,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 56,
                        color: AppTheme.borderPink,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No bills created yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textDark,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Tap "CREATE NEW CASH BILL" above to scan or enter products and print your pink A4 cash bill.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...recentBills.map(
                (bill) => BillCard(
                  bill: bill,
                  onPreviewPdf: () => widget.onPreviewBill(bill),
                  onEdit: () => widget.onEditBill(bill),
                  onDuplicate: () => widget.onDuplicateBill(bill),
                  onDelete: () => widget.onDeleteBill(bill),
                ),
              ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class _MiniReportBox extends StatelessWidget {
  final String label;
  final String value;

  const _MiniReportBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.blushBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderPink),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: AppTheme.deepPink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CloudStatusChip extends StatelessWidget {
  final AppState appState;

  const _CloudStatusChip({required this.appState});

  @override
  Widget build(BuildContext context) {
    final String label;
    final IconData icon;
    if (!appState.isCloudConfigured) {
      label = 'Offline Shop Mode';
      icon = Icons.phone_android_rounded;
    } else if (!appState.isSignedIn) {
      label = 'Tap Account for Cloud Sync';
      icon = Icons.cloud_off_rounded;
    } else if (!appState.isOnline) {
      label = 'Offline (Auto-Sync Ready)';
      icon = Icons.wifi_off_rounded;
    } else {
      label = 'Cloud Sync Active';
      icon = Icons.cloud_done_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final double width;
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
