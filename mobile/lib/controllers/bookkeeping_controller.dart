import 'package:flutter/foundation.dart';

import '../models/summary_model.dart';
import '../models/transaction_model.dart';
import '../services/api_service.dart';
import '../services/native_payment_bridge.dart';

class BookkeepingController extends ChangeNotifier {
  BookkeepingController({
    ApiService? apiService,
    NativePaymentBridge? nativeBridge,
  })  : _apiService = apiService ?? ApiService(),
        _nativeBridge = nativeBridge ?? NativePaymentBridge();

  final ApiService _apiService;
  final NativePaymentBridge _nativeBridge;

  SummaryModel _summary = SummaryModel.empty();
  List<TransactionModel> _transactions = const [];
  PermissionSetupStatus _permissionStatus = PermissionSetupStatus.empty();
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isSyncing = false;
  String? _errorMessage;
  DateTime? _lastSyncAt;

  SummaryModel get summary => _summary;
  List<TransactionModel> get transactions => _transactions;
  PermissionSetupStatus get permissionStatus => _permissionStatus;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  bool get isSyncing => _isSyncing;
  bool get notificationAccessGranted =>
      _permissionStatus.notificationAccessGranted;
  String? get errorMessage => _errorMessage;
  DateTime? get lastSyncAt => _lastSyncAt;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      await refreshPermissionStatus();
      await syncCapturedTransactions();
      await refreshData(showLoader: false);
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshData({bool showLoader = true}) async {
    if (showLoader) {
      _isRefreshing = true;
      notifyListeners();
    }
    try {
      final summary = await _apiService.fetchSummary();
      final transactions = await _apiService.fetchTransactions();
      _summary = summary;
      _transactions = transactions;
      _errorMessage = null;
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> refreshPermissionStatus() async {
    try {
      _permissionStatus = await _nativeBridge.getPermissionSetupStatus();
    } catch (_) {
      _permissionStatus = PermissionSetupStatus.empty();
    }
    notifyListeners();
  }

  Future<void> refreshNotificationAccess() async {
    await refreshPermissionStatus();
  }

  Future<void> openNotificationAccessSettings() async {
    await _nativeBridge.openNotificationAccessSettings();
  }

  Future<bool> requestNotificationListenerRebind() async {
    final rebound = await _nativeBridge.requestNotificationListenerRebind();
    await refreshPermissionStatus();
    return rebound;
  }

  Future<bool> requestAppNotificationPermission() async {
    final granted = await _nativeBridge.requestPostNotificationsPermission();
    await refreshPermissionStatus();
    return granted;
  }

  Future<bool> openAppNotificationSettings() {
    return _nativeBridge.openAppNotificationSettings();
  }

  Future<bool> openBatteryOptimizationSettings() {
    return _nativeBridge.openBatteryOptimizationSettings();
  }

  Future<bool> openAutoStartSettings() {
    return _nativeBridge.openAutoStartSettings();
  }

  Future<bool> openAppDetailsSettings() {
    return _nativeBridge.openAppDetailsSettings();
  }

  Future<void> syncCapturedTransactions() async {
    if (_isSyncing) {
      return;
    }

    _isSyncing = true;
    notifyListeners();

    try {
      final pending = await _nativeBridge.getPendingTransactions();
      if (pending.isNotEmpty) {
        await _apiService.uploadCapturedTransactions(pending);
        await _nativeBridge.removePendingTransactions(
          pending.map((item) => item.id).toList(),
        );
        _lastSyncAt = DateTime.now();
      }
      _errorMessage = null;
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }
}
