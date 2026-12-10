import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/theme.dart';
import '../../providers/app_blocker_provider.dart';
import '../../services/firebase_service.dart';
import '../../services/app_blocking_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../models/user_profile.dart';

class AppBlockerScreen extends ConsumerStatefulWidget {
  const AppBlockerScreen({super.key});

  @override
  ConsumerState<AppBlockerScreen> createState() => _AppBlockerScreenState();
}

class _AppBlockerScreenState extends ConsumerState<AppBlockerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tab;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Refresh permissions & active state when user returns from system Settings
    if (state == AppLifecycleState.resumed) {
      ref.read(permissionsProvider.notifier).refresh();
      ref.read(blockingProvider.notifier).syncActiveState();
    }
  }

  @override
  void dispose() {
    _tab.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _toggleBlocking() async {
    final notifier = ref.read(blockingProvider.notifier);
    final blocking = ref.read(blockingProvider);
    if (blocking.isActive) {
      if (blocking.strictMode && blocking.hasStrictPin) {
        final verified = await _showVerifyPinDialog();
        if (!verified) return;
      }
      await notifier.stopBlocking();
    } else {
      await notifier.startBlocking();
      _persistBlockedApps();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(blocking.strictMode
                ? '🔒 Strict Focus mode enabled. Stay locked in!'
                : '🛡️ Focus mode enabled. Apps blocked!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _handleStrictModeToggle(bool value) async {
    final notifier = ref.read(blockingProvider.notifier);
    final blocking = ref.read(blockingProvider);
    if (blocking.isActive) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Stop blocking first before changing Strict Mode.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
      return;
    }
    if (value && !blocking.hasStrictPin) {
      final saved = await _showSetPinDialog();
      if (!saved) return;
    }
    await notifier.setStrictMode(value);
  }

  Future<bool> _showSetPinDialog() async {
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? error;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: const Text('Set Strict Mode PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enter a 4+ digit PIN required to stop blocking during Strict Mode.',
                style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 8,
                decoration: const InputDecoration(
                  labelText: 'PIN (min 4 digits)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: confirmCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 8,
                decoration: InputDecoration(
                  labelText: 'Confirm PIN',
                  border: const OutlineInputBorder(),
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final p1 = pinCtrl.text.trim();
                final p2 = confirmCtrl.text.trim();
                if (p1.length < 4) {
                  setLocalState(() => error = 'PIN must be at least 4 digits.');
                  return;
                }
                if (p1 != p2) {
                  setLocalState(() => error = 'PINs do not match.');
                  return;
                }
                await ref.read(blockingProvider.notifier).setStrictPin(p1);
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Save PIN'),
            ),
          ],
        ),
      ),
    );
    pinCtrl.dispose();
    confirmCtrl.dispose();
    return result ?? false;
  }

  Future<bool> _showVerifyPinDialog() async {
    final pinCtrl = TextEditingController();
    String? error;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: const Text('Strict Mode Active 🔒'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enter your Strict Mode PIN to stop blocking early.',
                style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Enter PIN',
                  border: const OutlineInputBorder(),
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final ok = await ref
                    .read(blockingProvider.notifier)
                    .verifyStrictPin(pinCtrl.text.trim());
                if (ok) {
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } else {
                  setLocalState(() => error = 'Incorrect PIN.');
                }
              },
              child: const Text('Unlock & Stop'),
            ),
          ],
        ),
      ),
    );
    pinCtrl.dispose();
    return result ?? false;
  }

  Future<void> _persistBlockedApps() async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;
    final selected = ref.read(blockingProvider).selectedPackages;
    final apps = selected
        .map((pkg) => {'appPackage': pkg, 'userId': user.uid})
        .toList();
    try {
      await FirebaseService().saveBlockedApps(user.uid, apps);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final perms = ref.watch(permissionsProvider);
    final blocking = ref.watch(blockingProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const tabLabels = ['Apps', 'Scheduled', 'Quick Block'];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // ─── Header & Segmented Pill Switcher ────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'App Shield',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: (blocking.strictMode ? AppColors.warning : AppColors.primary)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          blocking.strictMode ? '🔒 Iron Shield' : '🛡️ Standard',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: blocking.strictMode ? AppColors.warning : AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AnimatedBuilder(
                    animation: _tab,
                    builder: (context, _) => Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.surfaceDark
                            : AppColors.surfaceVariant.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: List.generate(tabLabels.length, (i) {
                          final selected = _tab.index == i;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _tab.animateTo(i);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? (isDark ? AppColors.primary : AppColors.surface)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: selected && !isDark
                                      ? [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.05),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  tabLabels[i],
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                    color: selected
                                        ? (isDark ? Colors.white : AppColors.onSurface)
                                        : const Color(0xFF6B7280),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tab,
                children: [
                  _BlockAppsTab(
                    perms: perms,
                    blocking: blocking,
                    searchQuery: _searchQuery,
                    onSearchChanged: (v) => setState(() => _searchQuery = v),
                    onTogglePackage: (pkg) {
                      HapticFeedback.selectionClick();
                      ref.read(blockingProvider.notifier).togglePackage(pkg);
                    },
                    onToggleBlocking: _toggleBlocking,
                    onToggleStrictMode: _handleStrictModeToggle,
                    onChangePin: _showSetPinDialog,
                  ),
                  const _ScheduledTab(),
                  _QuickBlockTab(
                    onQuickBlock: (minutes) async {
                      final perms = ref.read(permissionsProvider);
                      final blocking = ref.read(blockingProvider);
                      if (!perms.allGranted) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text('Please grant Usage Access and Overlay permissions first.'),
                            backgroundColor: AppColors.warning,
                          ));
                        }
                        return;
                      }
                      if (blocking.selectedPackages.isEmpty) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text('Please select at least one app to block.'),
                            backgroundColor: AppColors.warning,
                          ));
                        }
                        return;
                      }
                      final notifier = ref.read(blockingProvider.notifier);
                      final started = await notifier.startBlocking(durationMinutes: minutes);
                      if (started) {
                        _persistBlockedApps();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('🛡️ Blocking for $minutes minutes!'),
                            backgroundColor: AppColors.success,
                          ));
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Block Apps Tab ───────────────────────────────────────────────────────────

class _BlockAppsTab extends StatelessWidget {
  final PermissionsState perms;
  final BlockingState blocking;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onTogglePackage;
  final VoidCallback onToggleBlocking;
  final ValueChanged<bool> onToggleStrictMode;
  final VoidCallback onChangePin;

  const _BlockAppsTab({
    required this.perms,
    required this.blocking,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onTogglePackage,
    required this.onToggleBlocking,
    required this.onToggleStrictMode,
    required this.onChangePin,
  });

  @override
  Widget build(BuildContext context) {
    if (!perms.allGranted) {
      return _PermissionGate(perms: perms);
    }

    final filtered = blocking.installedApps.where((a) {
      if (searchQuery.isEmpty) return true;
      return a['name']!.toLowerCase().contains(searchQuery.toLowerCase());
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Search apps...',
              prefixIcon: const Icon(Icons.search_rounded),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.outlineColor),
              ),
            ),
            onChanged: onSearchChanged,
          ),
        ),
        // Active blocking banner
        if (blocking.isActive)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.success.withOpacity(0.4)),
            ),
            child: Row(
              children: [
                Icon(
                  blocking.strictMode ? Icons.lock_rounded : Icons.shield_rounded,
                  color: AppColors.success,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  blocking.strictMode
                      ? 'Strict Mode is ACTIVE 🔒'
                      : 'Focus mode is ACTIVE',
                  style: const TextStyle(
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: blocking.isLoading
              ? const Center(child: CircularProgressIndicator())
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 0.85,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final app = filtered[i];
                    final pkg = app['package']!;
                    final isSelected =
                        blocking.selectedPackages.contains(pkg);

                    return GestureDetector(
                      onTap: () => onTogglePackage(pkg),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withOpacity(0.12)
                              : Theme.of(ctx).cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : Theme.of(ctx).dividerColor.withOpacity(0.2),
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor:
                                  AppColors.primary.withValues(alpha: 0.1),
                              child: (app['icon'] ?? AppBlockingService.getCachedIcon(pkg)) != null
                                  ? ClipOval(
                                      child: Image.memory(
                                        (app['icon'] ?? AppBlockingService.getCachedIcon(pkg)) as Uint8List,
                                        width: 28,
                                        height: 28,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : FutureBuilder<Uint8List?>(
                                      future: AppBlockingService().getAppIcon(pkg),
                                      builder: (context, snapshot) {
                                        if (snapshot.connectionState == ConnectionState.waiting) {
                                          return const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          );
                                        }
                                        if (snapshot.hasData && snapshot.data != null) {
                                          return ClipOval(
                                            child: Image.memory(
                                              snapshot.data!,
                                              width: 28,
                                              height: 28,
                                              fit: BoxFit.cover,
                                            ),
                                          );
                                        }
                                        return Icon(Icons.android_rounded,
                                            color: isSelected
                                                ? AppColors.primary
                                                : const Color(0xFF9CA3AF));
                                      },
                                    ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              app['name']!,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: isSelected ? AppColors.primary : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        // Strict Mode bar
        Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: blocking.strictMode
                ? AppColors.warning.withValues(alpha: 0.1)
                : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: blocking.strictMode
                  ? AppColors.warning.withValues(alpha: 0.4)
                  : Theme.of(context).dividerColor.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 20,
                color: blocking.strictMode ? AppColors.warning : const Color(0xFF6B7280),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Strict Mode',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    Text(
                      blocking.strictMode
                          ? 'No 5-min override • PIN required to stop'
                          : 'Prevent early bypasses during focus',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                    ),
                  ],
                ),
              ),
              if (blocking.strictMode && !blocking.isActive)
                TextButton(
                  onPressed: onChangePin,
                  child: const Text('PIN', style: TextStyle(fontSize: 12)),
                ),
              Switch(
                value: blocking.strictMode,
                activeThumbColor: AppColors.warning,
                onChanged: blocking.isActive ? null : onToggleStrictMode,
              ),
            ],
          ),
        ),
        // Bottom action bar
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            border: Border(
              top: BorderSide(
                  color: Theme.of(context).dividerColor.withOpacity(0.2)),
            ),
          ),
          child: SafeArea(
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${blocking.selectedPackages.length} apps selected',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14)),
                  ],
                ),
                const Spacer(),
                // Stop is ALWAYS available when blocking is active
                if (blocking.isActive)
                  ElevatedButton.icon(
                    onPressed: onToggleBlocking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                    ),
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Stop Blocking'),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: blocking.selectedPackages.isEmpty
                        ? null
                        : onToggleBlocking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                    ),
                    icon: const Icon(Icons.shield_rounded, size: 18),
                    label: const Text('Start Block'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Permission Gate ──────────────────────────────────────────────────────────

class _PermissionGate extends ConsumerWidget {
  final PermissionsState perms;
  const _PermissionGate({required this.perms});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.warning.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.admin_panel_settings_rounded,
                size: 44, color: AppColors.warning),
          ),
          const SizedBox(height: 24),
          const Text('Permissions Required',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text(
            'App Blocker needs two special permissions to monitor and block apps.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF6B7280), height: 1.5),
          ),
          const SizedBox(height: 32),
          _PermissionRow(
            icon: Icons.query_stats_rounded,
            title: 'Usage Access',
            subtitle: 'Detects which app is in the foreground',
            granted: perms.hasUsageStats,
            onGrant: () =>
                ref.read(permissionsProvider.notifier).requestUsageStats(),
          ),
          const SizedBox(height: 16),
          _PermissionRow(
            icon: Icons.layers_rounded,
            title: 'Overlay Permission',
            subtitle: 'Shows the block screen over other apps',
            granted: perms.hasOverlay,
            onGrant: () =>
                ref.read(permissionsProvider.notifier).requestOverlay(),
          ),
          const SizedBox(height: 32),
          const Text(
            'After granting both permissions in Settings,\nreturn to this screen.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final VoidCallback onGrant;

  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onGrant,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: granted
            ? AppColors.success.withOpacity(0.08)
            : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: granted
              ? AppColors.success.withOpacity(0.4)
              : Theme.of(context).dividerColor.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: (granted ? AppColors.success : AppColors.primary)
                .withOpacity(0.12),
            child: Icon(granted ? Icons.check_rounded : icon,
                color: granted ? AppColors.success : AppColors.primary,
                size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(subtitle,
                    style: const TextStyle(
                        color: Color(0xFF6B7280), fontSize: 12)),
              ],
            ),
          ),
          if (!granted)
            TextButton(
              onPressed: onGrant,
              child: const Text('Grant'),
            )
          else
            const Icon(Icons.verified_rounded,
                color: AppColors.success, size: 20),
        ],
      ),
    );
  }
}

// ─── Scheduled Tab ────────────────────────────────────────────────────────────

class _ScheduledTab extends ConsumerWidget {
  const _ScheduledTab();

  void _showEditDialog(BuildContext context, WidgetRef ref, [BlockSchedule? schedule]) {
    showDialog(
      context: context,
      builder: (ctx) => _EditScheduleDialog(
        initialSchedule: schedule,
        onSave: (newSchedule) {
          final notifier = ref.read(settingsProvider.notifier);
          if (schedule == null) {
            notifier.addSchedule(newSchedule);
          } else {
            notifier.updateSchedule(newSchedule);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final schedules = settings.schedules;
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          const _SelectedAppsAction(),
          Expanded(
            child: schedules.isEmpty
                ? const Center(
                    child: Text('No schedules yet.\nTap below to add one.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF6B7280))),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: schedules.length,
                    itemBuilder: (ctx, i) {
                      final s = schedules[i];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('${s.startTime} - ${s.endTime}',
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                                  Switch(
                                    value: s.isEnabled,
                                    onChanged: (_) => notifier.toggleSchedule(s.id),
                                    activeColor: AppColors.primary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 4,
                                      children: ['M', 'T', 'W', 'T', 'F', 'S', 'S'].asMap().entries.map((e) {
                                        final dayNum = e.key + 1;
                                        final isSelected = s.days.contains(dayNum);
                                        return Container(
                                          width: 24,
                                          height: 24,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: isSelected ? AppColors.primary : Theme.of(context).cardColor,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                                color: isSelected ? AppColors.primary : Theme.of(context).dividerColor.withOpacity(0.2)),
                                          ),
                                          child: Text(
                                            e.value,
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: isSelected ? Colors.white : const Color(0xFF6B7280),
                                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit_rounded, color: AppColors.primary, size: 20),
                                    onPressed: () => _showEditDialog(context, ref, s),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_rounded, color: AppColors.error, size: 20),
                                    onPressed: () => notifier.removeSchedule(s.id),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEditDialog(context, ref),
        label: const Text('Add Schedule'),
        icon: const Icon(Icons.add_rounded),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
    );
  }
}

class _EditScheduleDialog extends StatefulWidget {
  final BlockSchedule? initialSchedule;
  final ValueChanged<BlockSchedule> onSave;

  const _EditScheduleDialog({this.initialSchedule, required this.onSave});

  @override
  State<_EditScheduleDialog> createState() => _EditScheduleDialogState();
}

class _EditScheduleDialogState extends State<_EditScheduleDialog> {
  late String _start;
  late String _end;
  late List<int> _days;

  @override
  void initState() {
    super.initState();
    _start = widget.initialSchedule?.startTime ?? '09:00';
    _end = widget.initialSchedule?.endTime ?? '17:00';
    _days = List.from(widget.initialSchedule?.days ?? [1, 2, 3, 4, 5]);
  }

  Future<void> _pickTime(bool isStart) async {
    final current = isStart ? _start : _end;
    final parts = current.split(':');
    final initialTime = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));

    final picked = await showTimePicker(context: context, initialTime: initialTime);
    if (picked != null) {
      final formatted = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      setState(() {
        if (isStart) _start = formatted;
        else _end = formatted;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initialSchedule == null ? 'New Schedule' : 'Edit Schedule'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _pickTime(true),
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Start Time', border: OutlineInputBorder()),
                    child: Text(_start, style: const TextStyle(fontSize: 16)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () => _pickTime(false),
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'End Time', border: OutlineInputBorder()),
                    child: Text(_end, style: const TextStyle(fontSize: 16)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text('Active Days', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S'].asMap().entries.map((e) {
              final dayNum = e.key + 1;
              final isSelected = _days.contains(dayNum);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (isSelected) _days.remove(dayNum);
                    else _days.add(dayNum);
                  });
                },
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: isSelected ? AppColors.primary : Theme.of(context).cardColor,
                  child: Text(
                    e.value,
                    style: TextStyle(
                      color: isSelected ? Colors.white : const Color(0xFF6B7280),
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () {
            if (_days.isEmpty) return; // Prevent saving with no days
            widget.onSave(BlockSchedule(
              id: widget.initialSchedule?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
              startTime: _start,
              endTime: _end,
              days: _days,
              isEnabled: widget.initialSchedule?.isEnabled ?? true,
            ));
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// ─── Quick Block Tab ──────────────────────────────────────────────────────────

class _QuickBlockTab extends StatelessWidget {
  final void Function(int minutes) onQuickBlock;
  const _QuickBlockTab({required this.onQuickBlock});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _SelectedAppsAction(),
          const Spacer(),
          const Icon(Icons.bolt_rounded, size: 64, color: AppColors.primary),
          const SizedBox(height: 16),
          const Text('Quick Block',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text(
            'Start blocking selected apps for a preset duration.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 32),
          for (final mins in [15, 30, 60, 120])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => onQuickBlock(mins),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    '⚡ Block for $mins minutes',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Shared UI for Selected Apps ───────────────────────────────────────────────

class _SelectedAppsAction extends ConsumerWidget {
  const _SelectedAppsAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocking = ref.watch(blockingProvider);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primary.withOpacity(0.15),
            child: const Icon(Icons.apps_rounded, color: AppColors.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Target Apps', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text('${blocking.selectedPackages.length} apps selected for blocking',
                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (ctx) => const _AppSelectorBottomSheet(),
              );
            },
            child: const Text('Edit'),
          ),
        ],
      ),
    );
  }
}

class _AppSelectorBottomSheet extends ConsumerStatefulWidget {
  const _AppSelectorBottomSheet();
  @override
  ConsumerState<_AppSelectorBottomSheet> createState() => _AppSelectorBottomSheetState();
}

class _AppSelectorBottomSheetState extends ConsumerState<_AppSelectorBottomSheet> {
  String _searchQuery = '';
  @override
  Widget build(BuildContext context) {
    final blocking = ref.watch(blockingProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final filtered = blocking.installedApps.where((a) {
      if (_searchQuery.isEmpty) return true;
      return a['name']!.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(10))),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Select Apps to Block', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search...',
                prefixIcon: const Icon(Icons.search_rounded),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                 final app = filtered[i];
                 final pkg = app['package']!;
                 final isSelected = blocking.selectedPackages.contains(pkg);
                 return ListTile(
                   leading: app['icon'] != null 
                     ? ClipOval(child: Image.memory(app['icon'] as Uint8List, width: 32, height: 32, fit: BoxFit.cover)) 
                     : FutureBuilder<Uint8List?>(
                         future: AppBlockingService().getAppIcon(pkg),
                         builder: (context, snapshot) {
                           if (snapshot.hasData && snapshot.data != null) {
                             return ClipOval(child: Image.memory(snapshot.data!, width: 32, height: 32, fit: BoxFit.cover));
                           }
                           return const Icon(Icons.android, size: 32);
                         },
                       ),
                   title: Text(app['name']!),
                   trailing: Checkbox(
                     value: isSelected,
                     activeColor: AppColors.primary,
                     onChanged: (_) => ref.read(blockingProvider.notifier).togglePackage(pkg),
                   ),
                   onTap: () => ref.read(blockingProvider.notifier).togglePackage(pkg),
                 );
              },
            ),
          ),
        ],
      ),
    );
  }
}
