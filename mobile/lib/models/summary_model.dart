import 'transaction_model.dart';

class SummaryModel {
  const SummaryModel({
    required this.totals,
    required this.dailyTrend,
    required this.monthlyTrend,
    required this.categoryBreakdown,
    required this.recentTransactions,
  });

  final SummaryTotals totals;
  final List<ChartPoint> dailyTrend;
  final List<ChartPoint> monthlyTrend;
  final List<CategorySlice> categoryBreakdown;
  final List<TransactionModel> recentTransactions;

  factory SummaryModel.empty() {
    return SummaryModel(
      totals: const SummaryTotals(today: 0, month: 0, year: 0, lifetime: 0),
      dailyTrend: const [],
      monthlyTrend: const [],
      categoryBreakdown: const [],
      recentTransactions: const [],
    );
  }

  factory SummaryModel.fromJson(Map<String, dynamic> json) {
    return SummaryModel(
      totals: SummaryTotals.fromJson(json['totals'] as Map<String, dynamic>),
      dailyTrend: (json['daily_trend'] as List<dynamic>)
          .map((item) => ChartPoint.fromJson(item as Map<String, dynamic>))
          .toList(),
      monthlyTrend: (json['monthly_trend'] as List<dynamic>)
          .map((item) => ChartPoint.fromJson(item as Map<String, dynamic>))
          .toList(),
      categoryBreakdown: (json['category_breakdown'] as List<dynamic>)
          .map((item) => CategorySlice.fromJson(item as Map<String, dynamic>))
          .toList(),
      recentTransactions: (json['recent_transactions'] as List<dynamic>)
          .map((item) => TransactionModel.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SummaryTotals {
  const SummaryTotals({
    required this.today,
    required this.month,
    required this.year,
    required this.lifetime,
  });

  final double today;
  final double month;
  final double year;
  final double lifetime;

  factory SummaryTotals.fromJson(Map<String, dynamic> json) {
    return SummaryTotals(
      today: (json['today'] as num).toDouble(),
      month: (json['month'] as num).toDouble(),
      year: (json['year'] as num).toDouble(),
      lifetime: (json['lifetime'] as num).toDouble(),
    );
  }
}

class ChartPoint {
  const ChartPoint({
    required this.label,
    required this.amount,
  });

  final String label;
  final double amount;

  factory ChartPoint.fromJson(Map<String, dynamic> json) {
    return ChartPoint(
      label: json['label'] as String,
      amount: (json['amount'] as num).toDouble(),
    );
  }
}

class CategorySlice {
  const CategorySlice({
    required this.category,
    required this.amount,
    required this.percentage,
  });

  final String category;
  final double amount;
  final double percentage;

  factory CategorySlice.fromJson(Map<String, dynamic> json) {
    return CategorySlice(
      category: json['category'] as String,
      amount: (json['amount'] as num).toDouble(),
      percentage: (json['percentage'] as num).toDouble(),
    );
  }
}
