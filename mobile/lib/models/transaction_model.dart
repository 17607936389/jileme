class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.source,
    required this.paymentChannel,
    required this.merchantName,
    required this.category,
    required this.amount,
    required this.occurredAt,
    required this.createdAt,
    this.originalText,
    this.packageName,
  });

  final String id;
  final String source;
  final String paymentChannel;
  final String merchantName;
  final String category;
  final double amount;
  final DateTime occurredAt;
  final DateTime createdAt;
  final String? originalText;
  final String? packageName;

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id'] as String,
      source: json['source'] as String,
      paymentChannel: json['payment_channel'] as String? ?? '未知渠道',
      merchantName: json['merchant_name'] as String? ?? '未知商户',
      category: json['category'] as String? ?? '其他',
      amount: (json['amount'] as num).toDouble(),
      occurredAt: DateTime.parse(json['occurred_at'] as String).toLocal(),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      originalText: json['original_text'] as String?,
      packageName: json['package_name'] as String?,
    );
  }
}

