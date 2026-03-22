import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/bookkeeping_controller.dart';
import '../models/transaction_model.dart';
import '../theme/app_theme.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({
    super.key,
    required this.controller,
  });

  final BookkeepingController controller;

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(
      locale: 'zh_CN',
      symbol: '¥',
      decimalDigits: 2,
    );
    final grouped = _groupByDate(controller.transactions);

    return RefreshIndicator(
      onRefresh: () async {
        await controller.syncCapturedTransactions();
        await controller.refreshData();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(
            '交易明细',
            style: Theme.of(context).textTheme.displayMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '按照日期整理每一笔消费，方便回看与核对。',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          if (grouped.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('目前还没有交易，完成一笔支付后就会出现在这里。'),
              ),
            ),
          ...grouped.entries.map((entry) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.key,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 18),
                      ...entry.value.map((item) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _TransactionTile(
                            item: item,
                            currency: currency,
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Map<String, List<TransactionModel>> _groupByDate(List<TransactionModel> items) {
    final formatter = DateFormat('yyyy年MM月dd日 EEEE', 'zh_CN');
    final grouped = <String, List<TransactionModel>>{};
    for (final item in items) {
      final key = formatter.format(item.occurredAt);
      grouped.putIfAbsent(key, () => <TransactionModel>[]).add(item);
    }
    return grouped;
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.item,
    required this.currency,
  });

  final TransactionModel item;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final timeText = DateFormat('HH:mm').format(item.occurredAt);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: AppTheme.secondary.withValues(alpha: 0.12),
          ),
          alignment: Alignment.center,
          child: Text(
            item.category.characters.first,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.secondary,
                ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.merchantName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    currency.format(item.amount),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppTheme.ink,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _PillLabel(label: item.category),
                  _PillLabel(label: item.paymentChannel),
                  _PillLabel(label: timeText),
                ],
              ),
              if (item.originalText != null && item.originalText!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  item.originalText!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PillLabel extends StatelessWidget {
  const _PillLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: AppTheme.primary.withValues(alpha: 0.07),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.ink,
            ),
      ),
    );
  }
}
