import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:dsk_bill_app/data/remote/firebase_service.dart';
import 'package:dsk_bill_app/data/repositories/auth_repository.dart';
import 'package:dsk_bill_app/data/repositories/bill_repository_impl.dart';
import 'package:dsk_bill_app/data/repositories/product_repository.dart';
import 'package:dsk_bill_app/data/repositories/settings_repository_impl.dart';
import 'package:dsk_bill_app/domain/models/bill.dart';
import 'package:dsk_bill_app/domain/models/bill_item.dart';
import 'package:dsk_bill_app/domain/models/business_settings.dart';
import 'package:dsk_bill_app/domain/models/product.dart';
import 'package:dsk_bill_app/domain/repositories/bill_repository.dart';
import 'package:dsk_bill_app/domain/repositories/settings_repository.dart';
import 'package:dsk_bill_app/services/bill_number_service.dart';
import 'package:dsk_bill_app/services/sync_service.dart';

/// Root application state coordinating bills, barcode product catalog,
/// settings, daily/monthly reports, auth, and two-phone sync.
class AppState extends ChangeNotifier {
  final BillRepository _billRepo;
  final ProductRepository _productRepo;
  final SettingsRepository _settingsRepo;
  final AuthRepository _authRepo;
  final BillNumberService _billNumberService;
  final SyncService _syncService;
  final Uuid _uuid = const Uuid();

  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<Bill>>? _remoteBillsSub;

  BusinessSettings _settings = BusinessSettings.defaults();
  List<Bill> _bills = <Bill>[];
  List<Product> _products = <Product>[];
  User? _user;
  bool _isLoading = true;
  bool _isSyncing = false;
  DateTime? _lastSyncAt;
  String? _syncNotice;

  AppState({
    BillRepository? billRepository,
    ProductRepository? productRepository,
    SettingsRepository? settingsRepository,
    AuthRepository? authRepository,
    BillNumberService? billNumberService,
    SyncService? syncService,
  })  : _billRepo = billRepository ?? BillRepositoryImpl(),
        _productRepo = productRepository ?? ProductRepository(),
        _settingsRepo = settingsRepository ?? SettingsRepositoryImpl(),
        _authRepo = authRepository ?? AuthRepository(),
        _billNumberService = billNumberService ?? BillNumberService(),
        _syncService = syncService ?? SyncService();

  BusinessSettings get settings => _settings;
  List<Bill> get bills => List.unmodifiable(_bills);
  List<Product> get products => List.unmodifiable(_products);
  User? get currentUser => _user;
  bool get isCloudConfigured => _authRepo.isCloudConfigured;
  bool get isSignedIn => _user != null;
  bool get isOnline => _syncService.isOnline;
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get syncNotice => _syncNotice ?? FirebaseService.statusMessage;

  /// Only finalized, non-draft, non-deleted bills, deduplicated by unique ID.
  List<Bill> get finalizedBills {
    final seen = <String>{};
    final result = <Bill>[];
    for (final bill in _bills) {
      if (bill.isDraft || bill.syncStatus == SyncStatus.pendingDelete) {
        continue;
      }
      if (seen.add(bill.id)) {
        result.add(bill);
      }
    }
    return result;
  }

  int get totalBillsCount => finalizedBills.length;
  int get draftsCount => _bills.where((b) => b.isDraft).length;
  int get pendingSyncCount => _bills
      .where(
        (b) =>
            b.syncStatus == SyncStatus.pendingUpload ||
            b.syncStatus == SyncStatus.pendingDelete,
      )
      .length;

  double get totalBilledAmount =>
      finalizedBills.fold<double>(0.0, (sum, b) => sum + b.grandTotal);

  double get todayBilledAmount => totalForDate(DateTime.now());

  /// Finalized bills saved on the given calendar day (year/month/day).
  List<Bill> billsForDate(DateTime day) {
    final list = finalizedBills
        .where(
          (b) =>
              b.billDate.year == day.year &&
              b.billDate.month == day.month &&
              b.billDate.day == day.day,
        )
        .toList();
    list.sort((a, b) => b.billDate.compareTo(a.billDate));
    return list;
  }

  double totalForDate(DateTime day) =>
      billsForDate(day).fold<double>(0.0, (sum, b) => sum + b.payableTotal);

  double gstForDate(DateTime day) =>
      billsForDate(day).fold<double>(0.0, (sum, b) => sum + b.totalGstAmount);

  /// Finalized bills saved in the given month (year/month).
  List<Bill> billsForMonth(DateTime month) {
    final list = finalizedBills
        .where(
          (b) =>
              b.billDate.year == month.year &&
              b.billDate.month == month.month,
        )
        .toList();
    list.sort((a, b) => b.billDate.compareTo(a.billDate));
    return list;
  }

  double totalForMonth(DateTime month) =>
      billsForMonth(month).fold<double>(0.0, (sum, b) => sum + b.payableTotal);

  double gstForMonth(DateTime month) =>
      billsForMonth(month).fold<double>(0.0, (sum, b) => sum + b.totalGstAmount);

  double cgstForMonth(DateTime month) => billsForMonth(month)
      .fold<double>(0.0, (sum, b) => sum + b.gstSummary.total.cgst);

  double sgstForMonth(DateTime month) => billsForMonth(month)
      .fold<double>(0.0, (sum, b) => sum + b.gstSummary.total.sgst);

  double igstForMonth(DateTime month) => billsForMonth(month)
      .fold<double>(0.0, (sum, b) => sum + b.gstSummary.total.igst);

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    _settings = await _settingsRepo.loadSettings();
    _bills = await _billRepo.getAllBills();
    _products = await _productRepo.getAllProducts();
    _user = _authRepo.currentUser;

    _syncService.startListening(
      onBackOnline: () {
        if (isSignedIn) {
          syncNow();
        } else {
          notifyListeners();
        }
      },
    );

    if (isCloudConfigured) {
      _authSub = _authRepo.authStateChanges().listen((user) {
        _user = user;
        if (user != null) {
          _attachRemoteListener(user.uid);
          syncNow();
        } else {
          _remoteBillsSub?.cancel();
          _remoteBillsSub = null;
        }
        notifyListeners();
      });

      if (_user != null) {
        _attachRemoteListener(_user!.uid);
        unawaited(syncNow());
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  void _attachRemoteListener(String uid) {
    _remoteBillsSub?.cancel();
    _remoteBillsSub = _billRepo.watchRemoteBills(uid).listen((_) async {
      await _billRepo.syncPendingBills(userId: uid);
      _bills = await _billRepo.getAllBills();
      _lastSyncAt = DateTime.now();
      notifyListeners();
    }, onError: (e) {
      debugPrint('Remote stream listener paused: $e');
    });
  }

  // ==================== PRODUCTS ====================

  Future<Product?> findProductByBarcode(String barcode) =>
      _productRepo.findByCode(barcode);

  Future<Product?> findProductByCode(String code) =>
      _productRepo.findByCode(code);

  Future<void> saveProduct(Product product) async {
    await _productRepo.saveProduct(product);
    _products = await _productRepo.getAllProducts();
    notifyListeners();
  }

  Future<void> deleteProduct(String id) async {
    await _productRepo.deleteProduct(id);
    _products = await _productRepo.getAllProducts();
    notifyListeners();
  }

  // ==================== BILLS ====================

  String suggestNextBillNumber() => _billNumberService.suggestNextBillNumber(
        settings: _settings,
        existingBills: _bills,
      );

  /// Saves a bill (draft or finalized), prevents duplicate bill numbers, and
  /// advances the next bill sequence when a finalized new bill uses it.
  Future<Bill> saveBill(Bill bill, {required bool isNewBill}) async {
    final saved = await _billRepo.saveBill(bill);
    _bills = await _billRepo.getAllBills();

    if (!bill.isDraft && isNewBill) {
      final seq = _billNumberService.extractSequence(bill.billNumber);
      if (seq != null && seq >= _settings.nextBillNumber) {
        final nextSettings = _settings.copyWith(nextBillNumber: seq + 1);
        _settings = nextSettings;
        await _settingsRepo.saveSettings(nextSettings, userId: _user?.uid);
      }
    }

    notifyListeners();
    return saved;
  }

  /// Creates an editable duplicate copy of an existing bill with a brand new
  /// bill number and today's date & time.
  Bill createDuplicateBill(Bill source) {
    final newNo = suggestNextBillNumber();
    final duplicatedItems = source.items
        .map(
          (item) => BillItem(
            id: _uuid.v4(),
            description: item.description,
            warranty: item.warranty,
            barcode: item.barcode,
            qrCode: item.qrCode,
            hsnCode: item.hsnCode,
            quantity: item.quantity,
            rate: item.rate,
            gstPercent: item.gstPercent,
            gstClassification: item.gstClassification,
            isManualAmount: item.isManualAmount,
            manualAmount: item.manualAmount,
          ),
        )
        .toList();

    return Bill.fromSettings(
      id: _uuid.v4(),
      billNumber: newNo,
      billDate: DateTime.now(),
      customerName: source.customerName,
      customerPhone: source.customerPhone,
      customerAddress: source.customerAddress,
      items: duplicatedItems,
      settings: _settings,
      isTaxInclusive: source.isTaxInclusive,
      isInterState: source.isInterState,
      paymentMethod: source.paymentMethod,
      signatureBase64: source.signatureBase64 ?? _settings.defaultSignatureBase64,
      isDraft: false,
      syncStatus: SyncStatus.pendingUpload,
    );
  }

  Future<void> deleteBill(String billId) async {
    await _billRepo.deleteBill(billId);
    _bills = await _billRepo.getAllBills();
    notifyListeners();
  }

  Future<void> saveSettings(BusinessSettings updated) async {
    _settings = updated.copyWith(updatedAt: DateTime.now());
    await _settingsRepo.saveSettings(_settings, userId: _user?.uid);
    notifyListeners();
  }

  Future<void> syncNow() async {
    final uid = _user?.uid;
    if (uid == null || _isSyncing) return;

    _isSyncing = true;
    _syncNotice = null;
    notifyListeners();

    try {
      await _billRepo.syncPendingBills(userId: uid);
      _settings = await _settingsRepo.syncSettings(uid);
      _bills = await _billRepo.getAllBills();
      _lastSyncAt = DateTime.now();
    } catch (e) {
      _syncNotice = 'Sync paused: $e';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) async {
    final cred = await _authRepo.signInWithEmail(
      email: email,
      password: password,
    );
    _user = cred.user;
    if (_user != null) {
      _attachRemoteListener(_user!.uid);
      await syncNow();
    }
    notifyListeners();
  }

  Future<void> register(String email, String password) async {
    final cred = await _authRepo.createAccount(
      email: email,
      password: password,
    );
    _user = cred.user;
    if (_user != null) {
      _attachRemoteListener(_user!.uid);
      await syncNow();
    }
    notifyListeners();
  }

  Future<void> sendPasswordReset(String email) =>
      _authRepo.sendPasswordReset(email);

  Future<void> signOut() async {
    await _remoteBillsSub?.cancel();
    _remoteBillsSub = null;
    await _authRepo.signOut();
    _user = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _remoteBillsSub?.cancel();
    _syncService.dispose();
    super.dispose();
  }
}
