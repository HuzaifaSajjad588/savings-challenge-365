import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/sync_provider.dart';
import '../calendar/calendar_screen.dart';
import '../home/home_screen.dart';
import '../settings/settings_screen.dart';
import '../tiles/tiles_screen.dart';
import '../trends/trends_screen.dart';

/// Main bottom-navigation shell hosting the 5 app sections.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _currentIndex = 0;
  bool _showingConflictDialog = false;
  AppLifecycleListener? _lifecycleListener;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _periodicSyncTimer;

  static const _titles = [
    'Gullak',
    'Saving Tiles',
    'Calendar',
    'Trends',
    'Settings',
  ];

  @override
  void initState() {
    super.initState();
    final isWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (isWidgetTest) return;

    // Auto-sync on app open
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(syncProvider.notifier).tryAutoSync();
      }
    });

    // Auto-sync on app resume
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        if (mounted) {
          ref.read(syncProvider.notifier).tryAutoSync();
        }
      },
    );

    // Auto-sync when internet connectivity returns
    try {
      _connectivitySub =
          Connectivity().onConnectivityChanged.listen((results) {
        final online = results.any((r) => r != ConnectivityResult.none);
        if (online && mounted) {
          ref.read(syncProvider.notifier).tryAutoSync();
        }
      });
    } catch (_) {}

    // Periodic sync every 5 minutes while app is open
    _periodicSyncTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted) {
        ref.read(syncProvider.notifier).tryAutoSync();
      }
    });
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    _connectivitySub?.cancel();
    _periodicSyncTimer?.cancel();
    super.dispose();
  }

  void _goToTab(int index) {
    setState(() => _currentIndex = index);
  }

  Future<void> _showConflictDialog(SyncConflict conflict) async {
    if (_showingConflictDialog || !mounted) return;
    _showingConflictDialog = true;

    final localTotal =
        conflict.localData.entries.fold<int>(0, (s, e) => s + e.amount);
    final remoteTotal =
        conflict.remoteData.entries.fold<int>(0, (s, e) => s + e.amount);

    final choice = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sync conflict'),
        content: Text(
          '${conflict.reason}\n\n'
          '• This device: ${conflict.localData.entries.length} tiles (${AppFormatters.formatRupees(localTotal)})\n'
          '• Google Drive: ${conflict.remoteData.entries.length} tiles (${AppFormatters.formatRupees(remoteTotal)})\n\n'
          'Which version do you want to keep?',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep Drive'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keep Local'),
          ),
        ],
      ),
    );

    _showingConflictDialog = false;
    if (choice != null) {
      await ref.read(syncProvider.notifier).resolveConflict(keepLocal: choice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sync = ref.watch(syncProvider);

    ref.listen<SyncConflict?>(
      syncProvider.select((s) => s.conflict),
      (_, next) {
        if (next != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showConflictDialog(next);
          });
        }
      },
    );

    final screens = <Widget>[
      HomeScreen(onOpenTiles: () => _goToTab(1)),
      const TilesScreen(),
      const CalendarScreen(),
      const TrendsScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_currentIndex]),
        actions: [
          if (sync.isSignedIn && (sync.needsReconnect || !sync.hasLiveToken))
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: sync.isSyncing
                    ? null
                    : () => ref.read(syncProvider.notifier).reconnect(),
                icon: Icon(Icons.refresh_rounded, size: 16, color: colors.accent),
                label: Text(
                  sync.isSyncing ? 'Syncing...' : 'Reconnect',
                  style: TextStyle(
                    color: colors.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.border, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: _goToTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Tiles',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month_rounded),
              label: 'Calendar',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart_rounded),
              selectedIcon: Icon(Icons.show_chart_rounded),
              label: 'Trends',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
