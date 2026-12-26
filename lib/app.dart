import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/presentation/screens/create_bill_screen.dart';
import 'package:dsk_bill_app/presentation/screens/dashboard_screen.dart';
import 'package:dsk_bill_app/presentation/screens/pdf_preview_screen.dart';
import 'package:dsk_bill_app/presentation/screens/products_screen.dart';
import 'package:dsk_bill_app/presentation/screens/profile_account_screen.dart';
import 'package:dsk_bill_app/presentation/screens/saved_bills_screen.dart';
import 'package:dsk_bill_app/presentation/screens/settings_screen.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/widgets/responsive_shell.dart';

class DskBillApp extends StatelessWidget {
  const DskBillApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppDefaults.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const _HomeCoordinator(),
    );
  }
}

class _HomeCoordinator extends StatefulWidget {
  const _HomeCoordinator();

  @override
  State<_HomeCoordinator> createState() => _HomeCoordinatorState();
}

class _HomeCoordinatorState extends State<_HomeCoordinator> {
  int _tabIndex = 0;
  int _editorSeed = 0;
  Bill? _editorBill;
  bool _editorTreatAsNew = true;

  void _openNewBill() {
    setState(() {
      _editorBill = null;
      _editorTreatAsNew = true;
      _editorSeed++;
      _tabIndex = 1;
    });
  }

  void _openEditBill(Bill bill) {
    setState(() {
      _editorBill = bill;
      _editorTreatAsNew = false;
      _editorSeed++;
      _tabIndex = 1;
    });
  }

  void _openDuplicateBill(Bill source) {
    final duplicate = context.read<AppState>().createDuplicateBill(source);
    setState(() {
      _editorBill = duplicate;
      _editorTreatAsNew = true;
      _editorSeed++;
      _tabIndex = 1;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Duplicated as ${duplicate.billNumber}. Review and save.',
        ),
      ),
    );
  }

  void _openPdfPreview(Bill bill) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfPreviewScreen(
          bill: bill,
          onEditBill: () {
            Navigator.of(context).pop();
            _openEditBill(bill);
          },
        ),
      ),
    );
  }

  void _openAccount() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ProfileAccountScreen(),
      ),
    );
  }

  Future<void> _confirmDeleteBill(Bill bill) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Cash Bill?'),
        content: Text(
          'Are you sure you want to delete bill ${bill.billNumber}'
          '${bill.customerName.isEmpty ? "" : " for ${bill.customerName}"}? '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerRed,
              minimumSize: const Size(110, 44),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await context.read<AppState>().deleteBill(bill.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted bill ${bill.billNumber}.')),
    );
  }

  void _onDestinationSelected(int index) {
    if (index == 1 && _tabIndex != 1) {
      _openNewBill();
      return;
    }
    setState(() => _tabIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.select<AppState, bool>((s) => s.isLoading);
    if (isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final Widget screen = switch (_tabIndex) {
      0 => DashboardScreen(
          onCreateNewBill: _openNewBill,
          onOpenProducts: () => setState(() => _tabIndex = 2),
          onOpenSavedBills: () => setState(() => _tabIndex = 3),
          onOpenSettings: () => setState(() => _tabIndex = 4),
          onOpenAccount: _openAccount,
          onPreviewBill: _openPdfPreview,
          onEditBill: _openEditBill,
          onDuplicateBill: _openDuplicateBill,
          onDeleteBill: _confirmDeleteBill,
        ),
      1 => CreateBillScreen(
          key: ValueKey('bill_editor_$_editorSeed'),
          existingBill: _editorBill,
          treatAsNew: _editorTreatAsNew,
          onBillSavedAndPreview: (saved) {
            setState(() => _tabIndex = 3);
            _openPdfPreview(saved);
          },
          onBillSavedOnly: (_) => setState(() => _tabIndex = 3),
        ),
      2 => const ProductsScreen(),
      3 => SavedBillsScreen(
          onPreviewBill: _openPdfPreview,
          onEditBill: _openEditBill,
          onDuplicateBill: _openDuplicateBill,
          onDeleteBill: _confirmDeleteBill,
        ),
      _ => SettingsScreen(onOpenAccount: _openAccount),
    };

    return ResponsiveShell(
      currentIndex: _tabIndex,
      onDestinationSelected: _onDestinationSelected,
      body: screen,
    );
  }
}
