import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/widgets/bill_card.dart';
import 'package:dsk_bill_app/presentation/widgets/dsk_logo_widget.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback onCreateNewBill;
  final VoidCallback onOpenSavedBills;
  final VoidCallback onOpenSettings;
  final ValueChanged<Bill> onPreviewBill;
  final ValueChanged<Bill> onEditBill;
  final ValueChanged<Bill> onDuplicateBill;
  final ValueChanged<Bill> onDeleteBill;

  const DashboardScreen({
    super.key,
    required this.onCreateNewBill,
    required this.onOpenSavedBills,
    required this.onOpenSettings,
    required this.onPreviewBill,
    required this.onEditBill,
    required this.onDuplicateBill,
    required this.onDeleteBill,
  });

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final settings = appState.settings;
    final recentBills = appState.bills.take(5).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('DSK Agency Cash Bill'),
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
            tooltip: 'Business Settings',
            onPressed: onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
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
            // Branded Business Header Banner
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
                  const DskLogoWidget(size: 72),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          settings.companyName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          settings.ownerName,
                          style: const TextStyle(
                            color: AppTheme.brandGoldLight,
                            fontSize: 15,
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
            const SizedBox(height: 18),

            // Primary Senior-Friendly CTA
            ElevatedButton.icon(
              onPressed: onCreateNewBill,
              icon: const Icon(Icons.add_circle_rounded, size: 28),
              label: const Text('CREATE NEW CASH BILL'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                backgroundColor: AppTheme.brandBlack,
                foregroundColor: AppTheme.brandGoldLight,
                side: const BorderSide(color: AppTheme.brandGold, width: 1.8),
                textStyle: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Summary Metrics Grid
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 700 ? 4 : 2;
                final spacing = 12.0;
                final tileWidth =
                    (constraints.maxWidth - (spacing * (columns - 1))) /
                        columns;

                final stats = [
                  _StatCard(
                    width: tileWidth,
                    label: "Today's Total",
                    value: CurrencyFormatter.formatUi(appState.todayBilledAmount),
                    icon: Icons.today_rounded,
                    color: AppTheme.primaryPink,
                  ),
                  _StatCard(
                    width: tileWidth,
                    label: 'Total Bills',
                    value: '${appState.totalBillsCount}',
                    icon: Icons.receipt_long_rounded,
                    color: AppTheme.deepPink,
                  ),
                  _StatCard(
                    width: tileWidth,
                    label: 'Overall Billed',
                    value: CurrencyFormatter.formatUi(appState.totalBilledAmount),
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
                ];

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: stats,
                );
              },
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
                        '${appState.draftsCount} draft(s) • ${appState.pendingSyncCount} bill(s) waiting to sync when online.',
                        style: const TextStyle(
                          fontSize: 14,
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
                  onPressed: onOpenSavedBills,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('View All'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (recentBills.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 34,
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 56,
                        color: AppTheme.borderPink,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'No bills created yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Tap "CREATE NEW CASH BILL" above to generate your first pink A4 cash bill.',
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
                  onPreviewPdf: () => onPreviewBill(bill),
                  onEdit: () => onEditBill(bill),
                  onDuplicate: () => onDuplicateBill(bill),
                  onDelete: () => onDeleteBill(bill),
                ),
              ),
            const SizedBox(height: 20),
          ],
        ),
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
      label = 'Local Offline Mode';
      icon = Icons.phone_android_rounded;
    } else if (!appState.isSignedIn) {
      label = 'Sign in for 2-Phone Sync';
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
