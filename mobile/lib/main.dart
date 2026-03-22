import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'controllers/bookkeeping_controller.dart';
import 'screens/dashboard_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/transactions_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('zh_CN');
  runApp(const AutoBookkeepingApp());
}

class AutoBookkeepingApp extends StatelessWidget {
  const AutoBookkeepingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '记了么',
      theme: AppTheme.light(),
      debugShowCheckedModeBanner: false,
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late final BookkeepingController _controller;
  Timer? _syncTimer;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = BookkeepingController()..initialize();
    _syncTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _syncSilently(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncSilently();
      _controller.refreshPermissionStatus();
    }
  }

  Future<void> _syncSilently() async {
    await _controller.refreshPermissionStatus();
    await _controller.syncCapturedTransactions();
    await _controller.refreshData(showLoader: false);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFF9F4EC), Color(0xFFF3EDE3), Color(0xFFE9F0EA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Stack(
              children: [
                Positioned(
                  left: -40,
                  top: 30,
                  child: _BlurOrb(
                    color: AppTheme.secondary.withValues(alpha: 0.18),
                  ),
                ),
                Positioned(
                  right: -20,
                  top: 180,
                  child: _BlurOrb(
                    size: 180,
                    color: AppTheme.primary.withValues(alpha: 0.12),
                  ),
                ),
                SafeArea(
                  child: _controller.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : IndexedStack(
                          index: _selectedIndex,
                          children: [
                            DashboardScreen(
                              controller: _controller,
                              onOpenSetup: () {
                                setState(() {
                                  _selectedIndex = 2;
                                });
                              },
                            ),
                            TransactionsScreen(controller: _controller),
                            SetupScreen(controller: _controller),
                          ],
                        ),
                ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() {
                  _selectedIndex = index;
                });
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.auto_graph_rounded),
                  label: '概览',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_rounded),
                  label: '明细',
                ),
                NavigationDestination(
                  icon: Icon(Icons.shield_rounded),
                  label: '保障',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BlurOrb extends StatelessWidget {
  const _BlurOrb({
    required this.color,
    this.size = 220,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
