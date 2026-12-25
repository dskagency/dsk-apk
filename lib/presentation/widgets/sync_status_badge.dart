import 'package:flutter/material.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';

class SyncStatusBadge extends StatelessWidget {
  final SyncStatus status;
  final bool isDraft;

  const SyncStatusBadge({
    super.key,
    required this.status,
    this.isDraft = false,
  });

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = _resolve();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  (String, Color, IconData) _resolve() {
    if (isDraft) {
      return ('Draft', AppTheme.warningAmber, Icons.edit_note_rounded);
    }
    switch (status) {
      case SyncStatus.synced:
        return ('Synced', AppTheme.successGreen, Icons.cloud_done_rounded);
      case SyncStatus.pendingUpload:
        return ('Pending Sync', AppTheme.warningAmber, Icons.cloud_upload_rounded);
      case SyncStatus.pendingDelete:
        return ('Deleting', AppTheme.dangerRed, Icons.cloud_off_rounded);
      case SyncStatus.draftLocal:
        return ('Local Draft', AppTheme.textMuted, Icons.save_outlined);
    }
  }
}
