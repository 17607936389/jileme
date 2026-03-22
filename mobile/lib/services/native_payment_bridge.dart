import 'package:flutter/services.dart';

class NativePaymentBridge {
  static const MethodChannel _channel = MethodChannel('autobookkeeping/native');
  String? _cachedInstallationId;

  Future<PermissionSetupStatus> getPermissionSetupStatus() async {
    final raw = await _channel.invokeMapMethod<String, dynamic>(
      'getPermissionSetupStatus',
    );
    return PermissionSetupStatus.fromMap(raw ?? const {});
  }

  Future<String> getInstallationId() async {
    final cached = _cachedInstallationId;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }

    final installationId = await _channel.invokeMethod<String>(
      'getInstallationId',
    );
    if (installationId == null || installationId.trim().isEmpty) {
      throw StateError('无法获取当前设备的安装实例标识');
    }

    _cachedInstallationId = installationId.trim();
    return _cachedInstallationId!;
  }

  Future<bool> isNotificationAccessGranted() async {
    final granted =
        await _channel.invokeMethod<bool>('isNotificationAccessGranted');
    return granted ?? false;
  }

  Future<void> openNotificationAccessSettings() {
    return _channel.invokeMethod<void>('openNotificationAccessSettings');
  }

  Future<bool> requestNotificationListenerRebind() async {
    final rebound =
        await _channel.invokeMethod<bool>('requestNotificationListenerRebind');
    return rebound ?? false;
  }

  Future<bool> requestPostNotificationsPermission() async {
    final granted = await _channel.invokeMethod<bool>(
      'requestPostNotificationsPermission',
    );
    return granted ?? false;
  }

  Future<bool> openAppNotificationSettings() async {
    final opened = await _channel.invokeMethod<bool>(
      'openAppNotificationSettings',
    );
    return opened ?? false;
  }

  Future<bool> openBatteryOptimizationSettings() async {
    final opened = await _channel.invokeMethod<bool>(
      'openBatteryOptimizationSettings',
    );
    return opened ?? false;
  }

  Future<bool> openAutoStartSettings() async {
    final opened = await _channel.invokeMethod<bool>('openAutoStartSettings');
    return opened ?? false;
  }

  Future<bool> openAppDetailsSettings() async {
    final opened = await _channel.invokeMethod<bool>('openAppDetailsSettings');
    return opened ?? false;
  }

  Future<List<CapturedPayment>> getPendingTransactions() async {
    final raw = await _channel.invokeMethod<List<dynamic>>(
      'getPendingTransactions',
    );
    if (raw == null) {
      return const [];
    }
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (item) => CapturedPayment.fromMap(
            item.map(
              (key, value) => MapEntry(
                key.toString(),
                value,
              ),
            ),
          ),
        )
        .toList();
  }

  Future<void> removePendingTransactions(List<String> ids) {
    return _channel.invokeMethod<void>(
      'removePendingTransactions',
      <String, dynamic>{'ids': ids},
    );
  }
}

class CapturedPayment {
  const CapturedPayment({
    required this.id,
    required this.source,
    required this.paymentChannel,
    required this.merchantName,
    required this.amount,
    required this.occurredAt,
    this.originalText,
    this.packageName,
  });

  final String id;
  final String source;
  final String paymentChannel;
  final String merchantName;
  final double amount;
  final DateTime occurredAt;
  final String? originalText;
  final String? packageName;

  factory CapturedPayment.fromMap(Map<String, dynamic> json) {
    return CapturedPayment(
      id: json['id'] as String,
      source: json['source'] as String? ?? 'device_capture',
      paymentChannel: json['payment_channel'] as String? ?? '未知渠道',
      merchantName: json['merchant_name'] as String? ?? '未知商户',
      amount: (json['amount'] as num).toDouble(),
      occurredAt: DateTime.parse(json['occurred_at'] as String).toLocal(),
      originalText: json['original_text'] as String?,
      packageName: json['package_name'] as String?,
    );
  }

  Map<String, dynamic> toApiJson({String? deviceId}) {
    return {
      'id': id,
      if (deviceId != null && deviceId.isNotEmpty) 'device_id': deviceId,
      'source': source,
      'payment_channel': paymentChannel,
      'merchant_name': merchantName,
      'amount': amount,
      'occurred_at': occurredAt.toUtc().toIso8601String(),
      'original_text': originalText,
      'package_name': packageName,
    };
  }
}

class PermissionSetupStatus {
  const PermissionSetupStatus({
    required this.notificationAccessGranted,
    required this.listenerConnected,
    required this.appNotificationsEnabled,
    required this.postNotificationsGranted,
    required this.notificationRuntimePermissionRequired,
    required this.batteryOptimizationIgnored,
    required this.manufacturer,
    required this.brand,
    required this.sdkInt,
    this.listenerConnectedAt,
  });

  final bool notificationAccessGranted;
  final bool listenerConnected;
  final bool appNotificationsEnabled;
  final bool postNotificationsGranted;
  final bool notificationRuntimePermissionRequired;
  final bool batteryOptimizationIgnored;
  final String manufacturer;
  final String brand;
  final int sdkInt;
  final DateTime? listenerConnectedAt;

  factory PermissionSetupStatus.empty() {
    return const PermissionSetupStatus(
      notificationAccessGranted: false,
      listenerConnected: false,
      appNotificationsEnabled: false,
      postNotificationsGranted: false,
      notificationRuntimePermissionRequired: false,
      batteryOptimizationIgnored: false,
      manufacturer: '',
      brand: '',
      sdkInt: 0,
    );
  }

  factory PermissionSetupStatus.fromMap(Map<String, dynamic> json) {
    final rawConnectedAt = json['listener_connected_at'];
    return PermissionSetupStatus(
      notificationAccessGranted:
          json['notification_access_granted'] as bool? ?? false,
      listenerConnected: json['listener_connected'] as bool? ?? false,
      appNotificationsEnabled:
          json['app_notifications_enabled'] as bool? ?? false,
      postNotificationsGranted:
          json['post_notifications_granted'] as bool? ?? false,
      notificationRuntimePermissionRequired:
          json['notification_runtime_permission_required'] as bool? ?? false,
      batteryOptimizationIgnored:
          json['battery_optimization_ignored'] as bool? ?? false,
      manufacturer: json['manufacturer'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      sdkInt: json['sdk_int'] as int? ?? 0,
      listenerConnectedAt: rawConnectedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (rawConnectedAt as num).toInt(),
            ),
    );
  }

  bool get capturePipelineReady =>
      notificationAccessGranted && listenerConnected;

  bool get appNotificationPermissionReady =>
      !notificationRuntimePermissionRequired || postNotificationsGranted;

  bool get needsAttention =>
      !capturePipelineReady || !batteryOptimizationIgnored;

  int get pendingActionCount {
    var total = 0;
    if (!capturePipelineReady) {
      total += 1;
    }
    if (!batteryOptimizationIgnored) {
      total += 1;
    }
    return total;
  }

  String get vendorKey =>
      '${manufacturer.toLowerCase()} ${brand.toLowerCase()}'.trim();

  bool get isOppoFamily =>
      vendorKey.contains('oppo') ||
      vendorKey.contains('oneplus') ||
      vendorKey.contains('realme');

  bool get isXiaomiFamily =>
      vendorKey.contains('xiaomi') ||
      vendorKey.contains('redmi') ||
      vendorKey.contains('poco');

  bool get isVivoFamily =>
      vendorKey.contains('vivo') || vendorKey.contains('iqoo');

  bool get isHuaweiFamily =>
      vendorKey.contains('huawei') || vendorKey.contains('honor');

  bool get isSamsungFamily => vendorKey.contains('samsung');

  String get displayManufacturer {
    final merged = [manufacturer.trim(), brand.trim()]
        .where((item) => item.isNotEmpty)
        .join(' / ');
    return merged.isEmpty ? '当前设备' : merged;
  }

  String get captureStatusLabel {
    if (capturePipelineReady) {
      return '通知监听已就绪';
    }
    if (!notificationAccessGranted) {
      return '还没开启通知监听';
    }
    return '已授权，但监听服务未活跃';
  }

  String get readinessHeadline {
    if (pendingActionCount == 0) {
      return '自动记账运行环境已就绪';
    }
    return '还有 $pendingActionCount 项设置会影响自动记账稳定性';
  }

  List<String> get brandGuideSteps {
    if (isOppoFamily) {
      return const [
        '设置 > 应用 > 自动启动，确认本应用已允许自启动。',
        '设置 > 电池 > 更多设置或应用电量管理，允许本应用后台活动。',
        '如果系统清理后台后又失效，回到本页重新触发一次监听器重连。',
      ];
    }
    if (isXiaomiFamily) {
      return const [
        '设置 > 应用设置 > 授权管理 > 自启动，允许本应用自启动。',
        '设置 > 电量与性能 > 应用智能省电，把本应用改为无限制。',
      ];
    }
    if (isVivoFamily) {
      return const [
        'i管家 > 应用管理 > 自启动管理，允许本应用自启动。',
        '电池 > 后台高耗电管理或后台耗电管理，允许本应用后台运行。',
      ];
    }
    if (isHuaweiFamily) {
      return const [
        '设置 > 应用和服务 > 启动管理，关闭自动管理并手动允许本应用启动。',
        '设置 > 电池 > 应用启动或后台运行，把本应用放宽限制。',
      ];
    }
    if (isSamsungFamily) {
      return const [
        '设置 > 电池和设备维护 > 电池 > 后台使用限制，确保本应用不在休眠名单里。',
        '必要时把本应用加入“永不自动休眠”的列表。',
      ];
    }
    return const [
      '允许本应用自启动，并关闭过于激进的省电限制。',
      '保持通知监听和应用通知都处于开启状态。',
    ];
  }
}
