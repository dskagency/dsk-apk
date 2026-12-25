import 'package:dsk_bill_app/data/remote/firebase_service.dart';
import 'package:dsk_bill_app/data/remote/firestore_bill_source.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';

/// Generates unique sequential bill numbers and prevents duplicates across
/// both offline drafts and two-phone cloud sync.
class BillNumberService {
  final FirestoreBillSource _remote;

  BillNumberService({FirestoreBillSource? remoteSource})
      : _remote = remoteSource ?? FirestoreBillSource();

  /// Suggests the next unused bill number for display in the Create Bill form.
  String suggestNextBillNumber({
    required BusinessSettings settings,
    required List<Bill> existingBills,
  }) {
    final used = existingBills.map((b) => b.normalizedBillNumber).toSet();
    var candidateSeq = settings.nextBillNumber < 1 ? 1 : settings.nextBillNumber;
    while (used.contains(settings.formatBillNumber(candidateSeq).toUpperCase())) {
      candidateSeq++;
    }
    return settings.formatBillNumber(candidateSeq);
  }

  /// Extracts trailing numeric sequence from a bill number if present.
  int? extractSequence(String billNumber) {
    final match = RegExp(r'(\d+)$').firstMatch(billNumber.trim());
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  /// Attempts to reserve the next sequence atomically in Firestore when signed
  /// in, falling back smoothly to the local next sequence when offline.
  Future<int> reserveSequence({
    required BusinessSettings settings,
    required List<Bill> existingBills,
  }) async {
    var localMin = settings.nextBillNumber < 1 ? 1 : settings.nextBillNumber;
    final used = existingBills.map((b) => b.normalizedBillNumber).toSet();
    while (used.contains(settings.formatBillNumber(localMin).toUpperCase())) {
      localMin++;
    }

    final uid = FirebaseService.auth?.currentUser?.uid;
    if (uid != null) {
      try {
        return await _remote.reserveNextSequence(
          userId: uid,
          minimumNextSequence: localMin,
        );
      } catch (_) {
        // Offline — fall back to localMin; duplicate guard protects on upload.
      }
    }
    return localMin;
  }
}
