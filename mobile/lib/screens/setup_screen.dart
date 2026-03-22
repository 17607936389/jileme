import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/bookkeeping_controller.dart';
import '../services/native_payment_bridge.dart';
import '../theme/app_theme.dart';

class SetupScreen extends StatelessWidget {
  const SetupScreen({
    super.key,
    required this.controller,
  });

  final BookkeepingController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.permissionStatus;

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _BuildInfoBanner(),
                const SizedBox(height: 16),
                _SetupHero(status: status),
                const SizedBox(height: 20),
                _PermissionBlock(
                  title: '1. 支付通知监听',
                  subtitle: '这是自动记账的核心能力。没有它，微信和支付宝的付款通知不会进入本 App。',
                  accentColor: AppTheme.primary,
                  statusLabel: status.captureStatusLabel,
                  statusTone: status.capturePipelineReady
                      ? _StatusTone.good
                      : _StatusTone.warning,
                  actions: [
                    if (!status.notificationAccessGranted)
                      _SetupAction(
                        label: '去开启通知监听',
                        isPrimary: true,
                        onPressed: () async {
                          await controller.openNotificationAccessSettings();
                        },
                      ),
                    if (status.notificationAccessGranted &&
                        !status.listenerConnected)
                      _SetupAction(
                        label: '重新连接监听器',
                        isPrimary: true,
                        onPressed: () async {
                          final rebound = await controller
                              .requestNotificationListenerRebind();
                          if (context.mounted) {
                            _showMessage(
                              context,
                              rebound
                                  ? '已请求系统重新绑定通知监听器'
                                  : '当前还不能自动重连，请回到系统设置确认开关',
                            );
                          }
                        },
                      ),
                    _SetupAction(
                      label: '打开系统通知访问页',
                      onPressed: () async {
                        await controller.openNotificationAccessSettings();
                      },
                    ),
                  ],
                  footer: status.listenerConnectedAt == null
                      ? '监听服务还没有记录到稳定连接时间。'
                      : '最近一次连接：${DateFormat('MM-dd HH:mm').format(status.listenerConnectedAt!)}',
                ),
                const SizedBox(height: 18),
                _PermissionBlock(
                  title: '2. App 自身通知',
                  subtitle: '这不影响读取微信和支付宝通知，但会影响本 App 后续的同步提醒和异常提醒。',
                  accentColor: AppTheme.secondary,
                  statusLabel: status.appNotificationsEnabled &&
                          status.appNotificationPermissionReady
                      ? 'App 通知已开启'
                      : '建议开启 App 通知权限',
                  statusTone: status.appNotificationsEnabled &&
                          status.appNotificationPermissionReady
                      ? _StatusTone.good
                      : _StatusTone.info,
                  actions: [
                    if (status.notificationRuntimePermissionRequired &&
                        !status.postNotificationsGranted)
                      _SetupAction(
                        label: '申请通知权限',
                        isPrimary: true,
                        onPressed: () async {
                          final granted = await controller
                              .requestAppNotificationPermission();
                          if (context.mounted) {
                            _showMessage(
                              context,
                              granted ? 'App 通知权限已开启' : 'App 通知权限暂未开启',
                            );
                          }
                        },
                      ),
                    _SetupAction(
                      label: '打开通知设置',
                      onPressed: () async {
                        final opened =
                            await controller.openAppNotificationSettings();
                        if (context.mounted && !opened) {
                          _showMessage(context, '没能直接打开通知设置，已回退到应用详情页');
                          await controller.openAppDetailsSettings();
                        }
                      },
                    ),
                  ],
                  footer: status.notificationRuntimePermissionRequired
                      ? '当前系统版本为 Android ${status.sdkInt}，通知权限会单独管理。'
                      : '当前系统版本较低，App 通知通常由系统通知总开关控制。',
                ),
                const SizedBox(height: 18),
                _PermissionBlock(
                  title: '3. 后台保活与省电策略',
                  subtitle: '如果厂商系统限制后台运行，通知监听服务可能会被回收，表现就是偶尔漏记账。',
                  accentColor: AppTheme.accent,
                  statusLabel: status.batteryOptimizationIgnored
                      ? '电池优化已放宽'
                      : '建议放宽电池优化',
                  statusTone: status.batteryOptimizationIgnored
                      ? _StatusTone.good
                      : _StatusTone.warning,
                  actions: [
                    _SetupAction(
                      label: '放宽电池优化',
                      isPrimary: !status.batteryOptimizationIgnored,
                      onPressed: () async {
                        final opened =
                            await controller.openBatteryOptimizationSettings();
                        if (context.mounted && !opened) {
                          _showMessage(context, '没能直接打开省电设置，已回退到应用详情页');
                          await controller.openAppDetailsSettings();
                        }
                      },
                    ),
                    _SetupAction(
                      label: '品牌自启动设置',
                      onPressed: () async {
                        final opened = await controller.openAutoStartSettings();
                        if (context.mounted && !opened) {
                          _showMessage(context, '当前机型没有直接入口，已回退到应用详情页');
                          await controller.openAppDetailsSettings();
                        }
                      },
                    ),
                  ],
                  footer: '对 OPPO、vivo、小米这类系统来说，自启动和后台活动往往比普通 Android 权限更关键。',
                ),
                const SizedBox(height: 18),
                _GuideBlock(status: status),
                const SizedBox(height: 18),
                const _NoNeedPermissionBlock(),
                if (controller.errorMessage != null) ...[
                  const SizedBox(height: 18),
                  Text(
                    controller.errorMessage!,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.red.shade700,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _BuildInfoBanner extends StatelessWidget {
  const _BuildInfoBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.white.withValues(alpha: 0.72),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '记了么',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _MetaChip(
                label: '版本号 1.0.0',
                color: AppTheme.primary,
              ),
              _MetaChip(
                label: '作者：何志豪',
                color: AppTheme.secondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SetupHero extends StatelessWidget {
  const _SetupHero({required this.status});

  final PermissionSetupStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthy = status.pendingActionCount == 0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: LinearGradient(
          colors: healthy
              ? const [Color(0xFF163126), Color(0xFF2F6B4F), Color(0xFF4EA36E)]
              : const [Color(0xFF402014), Color(0xFF8A4A1F), Color(0xFFE08C5B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.18),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '权限与兼容性保障',
            style: theme.textTheme.titleMedium?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 12),
          Text(
            status.readinessHeadline,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: Colors.white.withValues(alpha: 0.12),
            ),
            child: Text(
              '设备：${status.displayManufacturer}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.12),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _PermissionBlock extends StatelessWidget {
  const _PermissionBlock({
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.statusLabel,
    required this.statusTone,
    required this.actions,
    required this.footer,
  });

  final String title;
  final String subtitle;
  final Color accentColor;
  final String statusLabel;
  final _StatusTone statusTone;
  final List<_SetupAction> actions;
  final String footer;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            _StatusChip(
              label: statusLabel,
              tone: statusTone,
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: actions.map((action) {
                if (action.isPrimary) {
                  return FilledButton(
                    onPressed: action.onPressed,
                    child: Text(action.label),
                  );
                }
                return OutlinedButton(
                  onPressed: action.onPressed,
                  child: Text(action.label),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text(
              footer,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _GuideBlock extends StatelessWidget {
  const _GuideBlock({required this.status});

  final PermissionSetupStatus status;

  @override
  Widget build(BuildContext context) {
    final title = status.isOppoFamily
        ? 'OPPO / ColorOS 兼容建议'
        : '${status.displayManufacturer} 兼容建议';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            Text(
              '不同品牌的后台策略差异很大。下面这些步骤能显著提高自动记账的稳定性。',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            ...status.brandGuideSteps.map(
              (step) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(top: 6),
                      decoration: const BoxDecoration(
                        color: AppTheme.secondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        step,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoNeedPermissionBlock extends StatelessWidget {
  const _NoNeedPermissionBlock();

  @override
  Widget build(BuildContext context) {
    const items = [
      '悬浮窗权限：当前自动记账方案不依赖悬浮窗。',
      '所有文件访问权限：我们不扫描本地账单文件，也不需要读写整机存储。',
      '修改系统设置权限：本 App 不会擅自改系统配置。',
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '不需要额外开的高风险权限',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            Text(
              '为了保证合规和信任感，这个版本不会去申请与自动记账无关的高风险权限。',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  item,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.tone,
  });

  final String label;
  final _StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final background = switch (tone) {
      _StatusTone.good => AppTheme.primary.withValues(alpha: 0.12),
      _StatusTone.warning => AppTheme.accent.withValues(alpha: 0.16),
      _StatusTone.info => AppTheme.secondary.withValues(alpha: 0.14),
    };
    final foreground = switch (tone) {
      _StatusTone.good => AppTheme.primary,
      _StatusTone.warning => const Color(0xFF8A4A1F),
      _StatusTone.info => AppTheme.secondary,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: background,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _SetupAction {
  const _SetupAction({
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isPrimary;
}

enum _StatusTone {
  good,
  warning,
  info,
}
