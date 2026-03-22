import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/summary_model.dart';
import '../models/transaction_model.dart';
import 'native_payment_bridge.dart';

class ApiService {
  ApiService({
    String? baseUrl,
    http.Client? client,
    NativePaymentBridge? nativeBridge,
  })  : _baseUrl = baseUrl ??
            _normalizeBaseUrl(
              const String.fromEnvironment(
                'API_BASE_URL',
                defaultValue: 'http://10.0.2.2:8000',
              ),
            ),
        _client = client ?? http.Client(),
        _nativeBridge = nativeBridge ?? NativePaymentBridge();

  final String _baseUrl;
  final http.Client _client;
  final NativePaymentBridge _nativeBridge;

  Future<SummaryModel> fetchSummary() async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/summary'),
      headers: await _buildHeaders(),
    );
    _ensureSuccess(response);
    return SummaryModel.fromJson(_decodeMap(response.body));
  }

  Future<List<TransactionModel>> fetchTransactions({int limit = 120}) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/transactions?limit=$limit'),
      headers: await _buildHeaders(),
    );
    _ensureSuccess(response);
    final payload = _decodeMap(response.body);
    final items = payload['items'] as List<dynamic>? ?? const [];
    return items
        .map((item) => TransactionModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> uploadCapturedTransactions(List<CapturedPayment> items) async {
    final installationId = await _nativeBridge.getInstallationId();
    final headers = await _buildHeaders(
      installationId: installationId,
      includeJsonContentType: true,
    );
    for (final item in items) {
      final response = await _client.post(
        Uri.parse('$_baseUrl/transactions/ingest'),
        headers: headers,
        body: jsonEncode(item.toApiJson(deviceId: installationId)),
      );
      _ensureSuccess(response);
    }
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw ApiException(
      '接口请求失败（${response.statusCode}）: ${response.body}',
    );
  }

  Map<String, dynamic> _decodeMap(String body) {
    return jsonDecode(body) as Map<String, dynamic>;
  }

  Future<Map<String, String>> _buildHeaders({
    String? installationId,
    bool includeJsonContentType = false,
  }) async {
    final resolvedInstallationId =
        installationId ?? await _nativeBridge.getInstallationId();
    return {
      if (includeJsonContentType) 'Content-Type': 'application/json',
      'X-Installation-Id': resolvedInstallationId,
    };
  }

  static String _normalizeBaseUrl(String raw) {
    var normalized = raw.trim();
    if (normalized.isEmpty) {
      return 'http://10.0.2.2:8000';
    }

    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }

    const removableSuffixes = [
      '/health',
      '/summary',
      '/transactions',
      '/transactions/ingest',
    ];

    for (final suffix in removableSuffixes) {
      if (normalized.endsWith(suffix)) {
        normalized = normalized.substring(0, normalized.length - suffix.length);
        break;
      }
    }

    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }

    return normalized;
  }
}

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
