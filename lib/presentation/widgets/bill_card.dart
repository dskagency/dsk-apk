import 'package:flutter/material.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/core/utils/currency_formatter.dart';
import 'package:dsk_bill_app/core/utils/date_formatter.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/presentation/widgets/sync_status_badge.dart';

class BillCard extends StatelessWidget {
  final Bill bill;
  final VoidCallback onPreviewPdf;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  const BillCard({
    super.key,
    required this.bill,
    required this.onPreviewPdf,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPreviewPdf,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryPink,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                bill.billNumber,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SyncStatusBadge(
                              status: bill.syncStatus,
                              isDraft: bill.isDraft,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          bill.customerName.isEmpty
                              ? 'Unnamed Customer'
                              : bill.customerName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DateFormatter.formatBillDate(bill.billDate),
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        CurrencyFormatter.formatUi(bill.grandTotal),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.deepPink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${bill.items.where((e) => e.hasContent).length} item(s)',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  _ActionChip(
                    icon: Icons.picture_as_pdf_rounded,
                    label: 'PDF',
                    color: AppTheme.primaryPink,
                    onTap: onPreviewPdf,
                  ),
                  _ActionChip(
                    icon: Icons.edit_rounded,
                    label: 'Edit',
                    color: AppTheme.brandBlack,
                    onTap: onEdit,
                  ),
                  _ActionChip(
                    icon: Icons.copy_rounded,
                    label: 'Duplicate',
                    color: const Color(0xFF6A1B9A),
                    onTap: onDuplicate,
                  ),
                  _ActionChip(
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete',
                    color: AppTheme.dangerRed,
                    onTap: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
