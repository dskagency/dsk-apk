import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/widgets/bill_card.dart';

enum _BillFilter { all, finalized, drafts, pendingSync }

class SavedBillsScreen extends StatefulWidget {
  final ValueChanged<Bill> onPreviewBill;
  final ValueChanged<Bill> onEditBill;
  final ValueChanged<Bill> onDuplicateBill;
  final ValueChanged<Bill> onDeleteBill;

  const SavedBillsScreen({
    super.key,
    required this.onPreviewBill,
    required this.onEditBill,
    required this.onDuplicateBill,
    required this.onDeleteBill,
  });

  @override
  State<SavedBillsScreen> createState() => _SavedBillsScreenState();
}

class _SavedBillsScreenState extends State<SavedBillsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _BillFilter _filter = _BillFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Bill> _applyFilters(List<Bill> source) {
    final query = _searchCtrl.text.trim().toLowerCase();
    return source.where((bill) {
      final matchesFilter = switch (_filter) {
        _BillFilter.all => true,
        _BillFilter.finalized => !bill.isDraft,
        _BillFilter.drafts => bill.isDraft,
        _BillFilter.pendingSync =>
          bill.syncStatus == SyncStatus.pendingUpload ||
              bill.syncStatus == SyncStatus.pendingDelete,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return bill.customerName.toLowerCase().contains(query) ||
          bill.customerPhone.toLowerCase().contains(query) ||
          bill.billNumber.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final filtered = _applyFilters(appState.bills);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Cash Bills'),
        actions: [
          if (appState.isSignedIn)
            IconButton(
              tooltip: 'Sync with cloud',
              onPressed: appState.isSyncing ? null : () => appState.syncNow(),
              icon: appState.isSyncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 16),
              decoration: InputDecoration(
                hintText: 'Search by customer name or bill number...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                _chip(_BillFilter.all, 'All (${appState.bills.length})'),
                const SizedBox(width: 8),
                _chip(
                  _BillFilter.finalized,
                  'Final (${appState.totalBillsCount})',
                ),
                const SizedBox(width: 8),
                _chip(
                  _BillFilter.drafts,
                  'Drafts (${appState.draftsCount})',
                ),
                const SizedBox(width: 8),
                _chip(
                  _BillFilter.pendingSync,
                  'Pending (${appState.pendingSyncCount})',
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.search_off_rounded,
                            size: 56,
                            color: AppTheme.borderPink,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            appState.bills.isEmpty
                                ? 'No saved bills yet.'
                                : 'No bills match your search.',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      if (appState.isSignedIn) {
                        await appState.syncNow();
                      }
                    },
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final bill = filtered[idx];
                        return BillCard(
                          bill: bill,
                          onPreviewPdf: () => widget.onPreviewBill(bill),
                          onEdit: () => widget.onEditBill(bill),
                          onDuplicate: () => widget.onDuplicateBill(bill),
                          onDelete: () => widget.onDeleteBill(bill),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(_BillFilter filter, String label) {
    final selected = _filter == filter;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : AppTheme.deepPink,
        ),
      ),
      selected: selected,
      selectedColor: AppTheme.primaryPink,
      backgroundColor: AppTheme.surfaceWhite,
      side: const BorderSide(color: AppTheme.borderPink),
      onSelected: (_) => setState(() => _filter = filter),
    );
  }
}
