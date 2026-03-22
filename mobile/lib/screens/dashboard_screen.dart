import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/bookkeeping_controller.dart';
import '../models/summary_model.dart';
import '../models/transaction_model.dart';
import '../services/native_payment_bridge.dart';
import '../theme/app_theme.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onOpenSetup,
  });

  final BookkeepingController controller;
  final VoidCallback onOpenSetup;

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(
      locale: 'zh_CN',
      symbol: '¥',
      decimalDigits: 2,
    );
    final summary = controller.summary;

    return RefreshIndicator(
      onRefresh: () async {
        await controller.syncCapturedTransactions();
        await controller.refreshData();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _HeroPanel(
                    totals: summary.totals,
                    currency: currency,
                    isSyncing: controller.isSyncing,
                    lastSyncAt: controller.lastSyncAt,
                  ),
                  const SizedBox(height: 20),
                  if (controller.permissionStatus.needsAttention)
                    _SetupReadinessCard(
                      status: controller.permissionStatus,
                      onPressed: onOpenSetup,
                    ),
                  if (controller.permissionStatus.needsAttention)
                    const SizedBox(height: 20),
                  _SummaryGrid(
                    totals: summary.totals,
                    currency: currency,
                  ),
                  const SizedBox(height: 20),
                  _SectionCard(
                    title: '近 7 日支出节奏',
                    subtitle: '付款一旦被通知监听捕获，会自动汇入这里。',
                    child: _BarTrend(
                      points: summary.dailyTrend,
                      currency: currency,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionCard(
                    title: '本月分类',
                    subtitle: '根据商家名称自动归类，可快速看出消费重心。',
                    child: _CategoryBreakdown(
                      slices: summary.categoryBreakdown,
                      currency: currency,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionCard(
                    title: '最近交易',
                    subtitle: '最新写入的消费记录会优先展示。',
                    child: _RecentTransactionList(
                      items: summary.recentTransactions,
                      currency: currency,
                    ),
                  ),
                  if (controller.errorMessage != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      controller.errorMessage!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.red.shade700,
                          ),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({
    required this.totals,
    required this.currency,
    required this.isSyncing,
    required this.lastSyncAt,
  });

  final SummaryTotals totals;
  final NumberFormat currency;
  final bool isSyncing;
  final DateTime? lastSyncAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final syncLabel = isSyncing
        ? '正在同步设备捕获的支付通知'
        : lastSyncAt == null
            ? '等待首次同步'
            : '最近同步 ${DateFormat('HH:mm').format(lastSyncAt!)}';

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          colors: [Color(0xFF163126), Color(0xFF2F6B4F), Color(0xFFE08C5B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.22),
            blurRadius: 36,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -10,
            child: Container(
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.1),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '记了么',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                currency.format(totals.month),
                style: theme.textTheme.displayLarge?.copyWith(
                  color: Colors.white,
                  height: 1,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '本月累计支出',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(Colors.white),
                        backgroundColor: Colors.white24,
                        value: isSyncing ? null : 1,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      syncLabel,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SetupReadinessCard extends StatelessWidget {
  const _SetupReadinessCard({
    required this.status,
    required this.onPressed,
  });

  final PermissionSetupStatus status;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '权限与兼容性提醒',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            Text(
              status.readinessHeadline,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Text(
              '当前状态：${status.captureStatusLabel}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onPressed,
              child: const Text('查看权限与机型设置'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({
    required this.totals,
    required this.currency,
  });

  final SummaryTotals totals;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('今日', totals.today, AppTheme.primary),
      ('本月', totals.month, AppTheme.secondary),
      ('本年', totals.year, AppTheme.accent),
      ('累计', totals.lifetime, AppTheme.ink),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.35,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: item.$3,
                    shape: BoxShape.circle,
                  ),
                ),
                const Spacer(),
                Text(
                  item.$1,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  currency.format(item.$2),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 20),
            child,
          ],
        ),
      ),
    );
  }
}

class _BarTrend extends StatelessWidget {
  const _BarTrend({
    required this.points,
    required this.currency,
  });

  final List<ChartPoint> points;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const _EmptyState(label: '还没有支出趋势数据');
    }

    final maxValue = points
        .map((item) => item.amount)
        .fold<double>(0, (value, amount) => amount > value ? amount : value);

    return SizedBox(
      height: 210,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: points.map((point) {
          final normalized = maxValue == 0 ? 0.05 : point.amount / maxValue;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    point.amount <= 0 ? '0' : currency.format(point.amount),
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: normalized),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) {
                      return Container(
                        height: 126 * (value == 0 ? 0.05 : value),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: const LinearGradient(
                            colors: [AppTheme.secondary, AppTheme.primary],
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    point.label,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({
    required this.slices,
    required this.currency,
  });

  final List<CategorySlice> slices;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) {
      return const _EmptyState(label: '本月还没有可分析的分类消费');
    }

    return Column(
      children: slices.take(6).map((slice) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    slice.category,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  Text(
                    currency.format(slice.amount),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 10,
                  value: slice.percentage.clamp(0, 1),
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.08),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppTheme.primary),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _RecentTransactionList extends StatelessWidget {
  const _RecentTransactionList({
    required this.items,
    required this.currency,
  });

  final List<TransactionModel> items;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _EmptyState(label: '还没有任何交易记录');
    }

    return Column(
      children: items.take(6).map((item) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: AppTheme.primary.withValues(alpha: 0.08),
                ),
                alignment: Alignment.center,
                child: Text(
                  item.category.characters.first,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppTheme.primary,
                      ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.merchantName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.paymentChannel} · ${DateFormat('MM-dd HH:mm').format(item.occurredAt)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Text(
                currency.format(item.amount),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: AppTheme.primary.withValues(alpha: 0.05),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}
