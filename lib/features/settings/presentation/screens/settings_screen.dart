import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/services/backup_service.dart';
import '../../../../core/services/home_widget_service.dart';
import '../../../../core/services/os_reminder_service.dart';
import '../../../../core/services/web_focus_bridge.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../features/vault/data/services/vault_platform_service.dart';
import '../../../../shared/widgets/calm_card.dart';
import '../../../../shared/widgets/orbito_ambient_canvas.dart';
import '../widgets/android_widget_preview.dart';
import '../widgets/cloud_auth_dialog.dart';
import '../widgets/onboarding_dialog.dart';
import '../widgets/sync_conflict_diff_sheet.dart';
import '../widgets/sync_queue_inspector_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  late LocalStorageService _storage;
  late SupabaseService _supabase;
  late SyncManager _syncManager;
  bool _isSyncing = false;
  AndroidBackgroundHealth _bgHealth = const AndroidBackgroundHealth();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _storage = sl<LocalStorageService>();
    _supabase = sl<SupabaseService>();
    _syncManager = sl<SyncManager>();
    _syncManager.dataRevision.addListener(_onStateChanged);
    AppPreferencesController().addListener(_onStateChanged);
    _refreshBackgroundHealth();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshBackgroundHealth();
    }
  }

  Future<void> _refreshBackgroundHealth() async {
    final health = await OsReminderService.getBackgroundHealthStatus();
    if (mounted) {
      setState(() => _bgHealth = health);
    }
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncManager.dataRevision.removeListener(_onStateChanged);
    AppPreferencesController().removeListener(_onStateChanged);
    super.dispose();
  }

  Future<void> _triggerManualSync() async {
    setState(() => _isSyncing = true);
    final success = await _syncManager.synchronize();
    if (mounted) {
      setState(() => _isSyncing = false);
      final summaryText = _syncManager.lastSummary?.describe();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? (summaryText ?? 'Synchronization completed!')
                : (_supabase.isAuthenticated
                      ? (summaryText ?? 'Sync failed. Check database tables.')
                      : 'Sync skipped: Please sign in to authenticate with Supabase.'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleSignOut() async {
    await _syncManager.signOutCleanly();
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Signed out cleanly. Local cache cleared for account privacy.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _editDisplayNameDialog() async {
    final prefs = AppPreferencesController();
    final ctrl = TextEditingController(text: prefs.displayName);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile Name'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Display Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await prefs.setDisplayName(ctrl.text.trim());
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  String _formatLastSynced(String raw) {
    if (raw == 'Never') return 'Never';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return DateFormat('MMM d, h:mm a').format(dt.toLocal());
  }

  Future<void> _showAuthDialog() async {
    final signedIn = await CloudAuthDialog.show(context);
    if (signedIn && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? CalmColors.darkPrimary
        : CalmColors.lightPrimary;
    final lastSync =
        _storage
            .getPreference('last_synced_at', defaultValue: 'Never')
            ?.toString() ??
        'Never';

    final prefs = AppPreferencesController();
    final isRealtime = _syncManager.isRealtimeActive;
    final isMobile = MediaQuery.sizeOf(context).width < 800;

    return Scaffold(
      backgroundColor: context.orbitoScaffoldBg,
      appBar: AppBar(
        leading: isMobile
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back to Home',
                onPressed: () => context.go('/'),
              )
            : null,
        title: const Text('Settings & Profile'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, isMobile ? 48 : 32),
        children: [
          // Profile Card
          CalmCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: isDark
                      ? CalmColors.darkPrimaryTint
                      : CalmColors.lightPrimaryTint,
                  child: Text(
                    prefs.displayInitial,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prefs.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text(
                        'Personal Life Management OS',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  tooltip: 'Edit Profile Name',
                  onPressed: _editDisplayNameDialog,
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  icon: const Icon(Icons.auto_fix_high_outlined, size: 18),
                  tooltip: 'Setup Wizard',
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => OnboardingDialog(
                        onCompleted: () {
                          if (mounted) setState(() {});
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Supabase Cloud Sync Card
          CalmCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.cloud_sync_outlined,
                      color: primaryColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Cloud Sync & Live Multi-Device',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isRealtime
                            ? const Color(0xFF4CAF7D).withValues(alpha: 0.14)
                            : (_supabase.isInitialized
                                  ? Colors.green.withValues(alpha: 0.12)
                                  : Colors.orange.withValues(alpha: 0.12)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isRealtime
                            ? 'Live Sync'
                            : (_supabase.isInitialized
                                  ? 'Connected'
                                  : 'Offline First'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isRealtime
                              ? const Color(0xFF4CAF7D)
                              : (_supabase.isInitialized
                                    ? Colors.green
                                    : Colors.orange),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pending offline queue: ${_syncManager.pendingQueueCount} items',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _isSyncing ? null : _triggerManualSync,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                      ),
                      icon: _isSyncing
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.sync, size: 14),
                      label: Text(
                        _isSyncing ? 'Syncing...' : 'Sync Now',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                if (lastSync != 'Never') ...[
                  const SizedBox(height: 4),
                  Text(
                    'Last synced: ${_formatLastSynced(lastSync)}',
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
                const Divider(height: 20),

                // Supabase Auth Status & Controls
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _supabase.isAuthenticated
                              ? Icons.verified_user
                              : Icons.no_accounts_outlined,
                          size: 18,
                          color: _supabase.isAuthenticated
                              ? Colors.green
                              : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _supabase.isAuthenticated
                                ? (_supabase.currentUser?.email ??
                                      'Guest Session')
                                : 'Not Authenticated (Local-Only)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (_supabase.isAuthenticated)
                      TextButton(
                        onPressed: _handleSignOut,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(
                          'Sign Out',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.redAccent,
                          ),
                        ),
                      )
                    else
                      TextButton(
                        onPressed: _showAuthDialog,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(
                          'Sign In',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => SyncQueueInspectorSheet.show(context),
                        icon: const Icon(Icons.storage_rounded, size: 15),
                        label: Text(
                          'Queue (${_storage.getSyncQueueEntries().length}) & Conflict Guard',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Appearance & Theme Studio (Brightness + Options 3 to 12)
          CalmCard(
            padding: const EdgeInsets.all(18),
            child: AnimatedBuilder(
              animation: AppPreferencesController(),
              builder: (context, _) {
                final prefs = AppPreferencesController();
                final spec = context.orbitoTheme;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Appearance & Theme',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: spec.palette.primaryTint,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: spec.palette.primary.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Text(
                            'Option ${prefs.visualTheme.optionNumber}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: spec.palette.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Default: Option 3 (Vision Spatial Glass). Switch brightness or choose Options 3–12 anytime.',
                      style: TextStyle(
                        fontSize: 12,
                        color: spec.palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _ThemeModeOptionChip(
                          label: 'System',
                          icon: Icons.brightness_auto_outlined,
                          selected: prefs.themeMode == ThemeMode.system,
                          primaryColor: spec.palette.primary,
                          onTap: () => prefs.setThemeMode(ThemeMode.system),
                        ),
                        const SizedBox(width: 8),
                        _ThemeModeOptionChip(
                          label: 'Light',
                          icon: Icons.wb_sunny_outlined,
                          selected: prefs.themeMode == ThemeMode.light,
                          primaryColor: spec.palette.primary,
                          onTap: () => prefs.setThemeMode(ThemeMode.light),
                        ),
                        const SizedBox(width: 8),
                        _ThemeModeOptionChip(
                          label: 'Dark',
                          icon: Icons.dark_mode_outlined,
                          selected: prefs.themeMode == ThemeMode.dark,
                          primaryColor: spec.palette.primary,
                          onTap: () => prefs.setThemeMode(ThemeMode.dark),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'VISUAL THEME PRESETS (OPTIONS 3–12)',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: spec.palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 680 ? 5 : 2;
                        const spacing = 10.0;
                        final tileWidth =
                            (constraints.maxWidth - (spacing * (cols - 1))) /
                            cols;
                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: OrbitoVisualTheme.values.map((theme) {
                            return SizedBox(
                              width: tileWidth,
                              child: _VisualThemePresetCard(
                                theme: theme,
                                selected: prefs.visualTheme == theme,
                                previewDark: isDark || theme.darkDefault,
                                onTap: () => prefs.setVisualTheme(theme),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'CARD DENSITY (#66 COMPACT VS. COZY)',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: spec.palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: const Text('Cozy Cards (Default)', style: TextStyle(fontSize: 11.5)),
                          selected: !prefs.isCompactDensity,
                          onSelected: (sel) {
                            if (sel) prefs.setUiDensity('cozy');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Compact Density (More per screen)', style: TextStyle(fontSize: 11.5)),
                          selected: prefs.isCompactDensity,
                          onSelected: (sel) {
                            if (sel) prefs.setUiDensity('compact');
                          },
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // Daily Ritual Reminders (#7)
          CalmCard(
            padding: const EdgeInsets.all(16),
            child: AnimatedBuilder(
              animation: AppPreferencesController(),
              builder: (context, _) {
                final prefs = AppPreferencesController();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Daily Ritual Schedule',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap either routine below to customize your preferred startup and shutdown times.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.wb_sunny_outlined),
                        title: const Text('Morning Startup Routine'),
                        subtitle: Text(
                          'Preferred time: ${prefs.formatTimeDisplay(prefs.morningStartupTime)}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: prefs.morningStartupTime,
                          );
                          if (picked != null) {
                            await prefs.setMorningStartupTime(picked);
                          }
                        },
                      ),
                    ),
                    const Divider(),
                    Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.nightlight_round),
                        title: const Text('Evening Shutdown Routine'),
                        subtitle: Text(
                          'Preferred time: ${prefs.formatTimeDisplay(prefs.eveningShutdownTime)}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: prefs.eveningShutdownTime,
                          );
                          if (picked != null) {
                            await prefs.setEveningShutdownTime(picked);
                          }
                        },
                      ),
                    ),
                    const Divider(),
                    Material(
                      color: Colors.transparent,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'Weekday Focus vs Weekend Recharge Mode',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          prefs.weekendRechargeMode
                              ? 'Mon-Fri: ${prefs.weekdayCapacityHours.toStringAsFixed(1)}h • Sat-Sun: ${prefs.weekendCapacityHours.toStringAsFixed(1)}h'
                              : 'Fixed ${prefs.weekdayCapacityHours.toStringAsFixed(1)}h every day',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey,
                          ),
                        ),
                        value: prefs.weekendRechargeMode,
                        activeThumbColor: primaryColor,
                        onChanged: (v) => prefs.setDayProfileConfiguration(
                          weekendRechargeMode: v,
                        ),
                      ),
                    ),
                    if (prefs.weekendRechargeMode) ...[
                      Row(
                        children: [
                          const Text(
                            'Mon-Fri',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          Expanded(
                            child: Slider(
                              value: prefs.weekdayCapacityHours,
                              min: 1.0,
                              max: 10.0,
                              divisions: 18,
                              activeColor: primaryColor,
                              onChanged: (v) => prefs
                                  .setDayProfileConfiguration(weekdayHours: v),
                            ),
                          ),
                          Text(
                            '${prefs.weekdayCapacityHours.toStringAsFixed(1)}h',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          const Text(
                            'Sat-Sun',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          Expanded(
                            child: Slider(
                              value: prefs.weekendCapacityHours,
                              min: 0.5,
                              max: 8.0,
                              divisions: 15,
                              activeColor: const Color(0xFF4C9A9A),
                              onChanged: (v) => prefs
                                  .setDayProfileConfiguration(weekendHours: v),
                            ),
                          ),
                          Text(
                            '${prefs.weekendCapacityHours.toStringAsFixed(1)}h',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF4C9A9A),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // Unified Focus Quotas & Completion Alert Settings
          CalmCard(
            padding: const EdgeInsets.all(18),
            child: AnimatedBuilder(
              animation: AppPreferencesController(),
              builder: (context, _) {
                final prefs = AppPreferencesController();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Focus Quotas & Completion Alert',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Configure your daily/weekly focus targets and completion alarm style.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Daily Focus Quota',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${prefs.dailyFocusQuotaMinutes} min',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: prefs.dailyFocusQuotaMinutes.toDouble().clamp(
                        15,
                        360,
                      ),
                      min: 15,
                      max: 360,
                      divisions: 23,
                      activeColor: primaryColor,
                      label: '${prefs.dailyFocusQuotaMinutes}m',
                      onChanged: (v) => prefs.setFocusQuotas(
                        dailyMinutes: v.round(),
                        weeklyMinutes: prefs.weeklyFocusQuotaMinutes,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Weekly Focus Quota',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${prefs.weeklyFocusQuotaMinutes} min',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: prefs.weeklyFocusQuotaMinutes.toDouble().clamp(
                        60,
                        2400,
                      ),
                      min: 60,
                      max: 2400,
                      divisions: 39,
                      activeColor: primaryColor,
                      label: '${prefs.weeklyFocusQuotaMinutes}m',
                      onChanged: (v) => prefs.setFocusQuotas(
                        dailyMinutes: prefs.dailyFocusQuotaMinutes,
                        weeklyMinutes: v.round(),
                      ),
                    ),
                    const Divider(height: 20),
                    const Text(
                      'Completion Rhyme Style',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: FocusRhymeStyle.values.map((style) {
                        final selected = prefs.rhymeStyle == style;
                        return ChoiceChip(
                          label: Text(switch (style) {
                            FocusRhymeStyle.executive => 'Executive',
                            FocusRhymeStyle.poetic => 'Poetic',
                            FocusRhymeStyle.zenChimeOnly => 'Zen Chime',
                            FocusRhymeStyle.custom => 'Custom',
                          }, style: const TextStyle(fontSize: 11)),
                          selected: selected,
                          selectedColor: primaryColor.withValues(alpha: 0.18),
                          onSelected: (_) =>
                              prefs.setRhymeConfiguration(style: style),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: Colors.transparent,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'Auto-start break after alarm dismiss',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: prefs.autoStartBreakOnDismiss,
                        activeThumbColor: primaryColor,
                        onChanged: (v) => prefs.setRhymeConfiguration(
                          style: prefs.rhymeStyle,
                          autoStartBreak: v,
                        ),
                      ),
                    ),
                    if (!kIsWeb &&
                        defaultTargetPlatform == TargetPlatform.android) ...[
                      const Divider(height: 20),
                      Row(
                        children: [
                          Icon(
                            _bgHealth.allHealthy
                                ? Icons.verified_user_outlined
                                : Icons.battery_alert_outlined,
                            size: 16,
                            color: _bgHealth.allHealthy
                                ? CalmColors.success
                                : const Color(0xFFD97706),
                          ),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'Background Alarm Health',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Recheck Android permissions',
                            visualDensity: VisualDensity.compact,
                            iconSize: 16,
                            onPressed: _refreshBackgroundHealth,
                            icon: const Icon(Icons.refresh_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _AndroidHealthRow(
                        label: 'Exact Focus Alarms',
                        healthy: _bgHealth.exactAlarmAllowed,
                        okText: 'Allowed',
                        fixText: 'Allow',
                        onFix: () async {
                          await OsReminderService.requestExactAlarmPermission();
                          await _refreshBackgroundHealth();
                        },
                      ),
                      const SizedBox(height: 6),
                      _AndroidHealthRow(
                        label: 'Unrestricted Battery',
                        healthy: _bgHealth.batteryUnrestricted,
                        okText: 'Unrestricted',
                        fixText: 'Exempt',
                        onFix: () async {
                          await OsReminderService.requestIgnoreBatteryOptimizations();
                          await _refreshBackgroundHealth();
                        },
                      ),
                      const SizedBox(height: 6),
                      _AndroidHealthRow(
                        label: 'Lock-Screen Notifications',
                        healthy: _bgHealth.notificationsAllowed,
                        okText: 'Enabled',
                        fixText: 'Enable',
                        onFix: () async {
                          await OsReminderService.openAppNotificationSettings();
                          await _refreshBackgroundHealth();
                        },
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await OsReminderService.triggerTestInteractiveReminder();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Sent interactive Android notification (Mark Done / Snooze 30m / 25m Focus)',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          icon: const Icon(Icons.notifications_active_outlined, size: 16),
                          label: const Text(
                            'Test Interactive Notification Actions',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // Android Home-Screen Widgets Gallery & 1-Tap Pinning
          CalmCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.widgets_outlined, color: primaryColor, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Android Home-Screen Widgets (${HomeWidgetService.androidWidgetCatalog.length})',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pin interactive Orbito widgets to check off habits/tasks in the background, launch Focus, or view Readiness telemetry.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _showAndroidWidgetsPicker(primaryColor),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.add_to_home_screen, size: 16),
                      label: const Text(
                        'Add Home Widget',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await HomeWidgetService.syncAllWidgets();
                        if (mounted) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                'Synced all ${HomeWidgetService.androidWidgetCatalog.length} Android home-screen widgets.',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text(
                        'Refresh All',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'PIN LAUNCHER APP SHORTCUTS (#25)',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.grey),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final sc in const [
                        (id: 'pin_focus_25', label: 'Focus 25m', uri: 'orbito://action/focus'),
                        (id: 'pin_capture', label: 'Quick Capture', uri: 'orbito://action/capture'),
                        (id: 'pin_habits', label: 'Morning Habits', uri: 'orbito://habits'),
                        (id: 'pin_progress', label: 'Progress Hub', uri: 'orbito://insights?tab=progress'),
                      ])
                        ActionChip(
                          avatar: Icon(Icons.shortcut_rounded, size: 14, color: primaryColor),
                          label: Text('Pin ${sc.label}', style: const TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final ok = await HomeWidgetService.requestPinLauncherShortcut(
                              shortcutId: sc.id,
                              label: sc.label,
                              routeUri: sc.uri,
                            );
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(ok
                                      ? 'Launcher prompt opened to pin "${sc.label}"!'
                                      : 'Shortcut pinning unsupported on this launcher — long-press the Orbito app icon instead.'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // #21 Vacation Shield + #53 Web Push + #B Conflict Diff + #6 Offline Backup + #A Bookmarklet
          CalmCard(
            padding: const EdgeInsets.all(18),
            child: AnimatedBuilder(
              animation: AppPreferencesController(),
              builder: (context, _) {
                final prefs = AppPreferencesController();
                final pendingConflicts = _syncManager.getPendingConflicts();
                final notifPerm = kIsWeb ? WebFocusBridge.getNotificationPermissionState() : 'native';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.shield_moon_outlined, color: primaryColor, size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Power Controls, Backup & Web Clipping',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: Colors.transparent,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('Pause / Vacation Streak Shield (#21)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          prefs.vacationModeEnabled && prefs.vacationStartDate != null
                              ? '${prefs.vacationStartDate} → ${prefs.vacationEndDate ?? ''} (Habit streaks protected)'
                              : 'Pause habits cleanly during travel, exams, or sick days',
                          style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                        ),
                        value: prefs.vacationModeEnabled,
                        activeThumbColor: primaryColor,
                        onChanged: (val) async {
                          if (!val) {
                            await prefs.setVacationMode(enabled: false);
                            return;
                          }
                          final range = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime.now().subtract(const Duration(days: 7)),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                            initialDateRange: DateTimeRange(
                              start: DateTime.now(),
                              end: DateTime.now().add(const Duration(days: 3)),
                            ),
                          );
                          if (range != null) {
                            final fmt = DateFormat('yyyy-MM-dd');
                            await prefs.setVacationMode(
                              enabled: true,
                              startDate: fmt.format(range.start),
                              endDate: fmt.format(range.end),
                            );
                          }
                        },
                      ),
                    ),
                    if (kIsWeb) ...[
                      const Divider(),
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text('Browser Push Alerts in Background (#53)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            'Permission: $notifPerm • Pops OS toast when Pomodoro finishes in background tab',
                            style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                          ),
                          value: prefs.webPushEnabled,
                          activeThumbColor: primaryColor,
                          onChanged: (v) async {
                            if (v) {
                              await WebFocusBridge.requestNotificationPermission();
                            }
                            await prefs.setWebPushEnabled(v);
                          },
                        ),
                      ),
                    ],
                    const Divider(),
                    Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.compare_arrows_rounded, color: pendingConflicts.isNotEmpty ? CalmColors.warning : primaryColor),
                        title: Text('Offline Conflict Diff Resolver (${pendingConflicts.length} pending)'),
                        subtitle: const Text('Side-by-side resolver when a Note or Task is edited offline on 2 devices'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => SyncConflictDiffSheet.show(context),
                      ),
                    ),
                    const Divider(),
                    const Text(
                      'OFFLINE JSON + MARKDOWN BACKUP (#6)',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final ok = await BackupService.exportFullJsonFile();
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(content: Text(ok ? 'Exported full JSON backup!' : 'Backup export cancelled.')),
                              );
                            }
                          },
                          icon: const Icon(Icons.download_outlined, size: 15),
                          label: const Text('Export JSON', style: TextStyle(fontSize: 11.5)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final ok = await BackupService.exportMarkdownArchiveFile();
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(content: Text(ok ? 'Exported Markdown Second Brain notes!' : 'Markdown export cancelled.')),
                              );
                            }
                          },
                          icon: const Icon(Icons.description_outlined, size: 15),
                          label: const Text('Export .MD Notes', style: TextStyle(fontSize: 11.5)),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final picked = await pickPlatformDocument();
                            if (picked == null) return;
                            final res = await BackupService.restoreFromJsonBytes(picked.bytes, _storage);
                            if (mounted) {
                              messenger.showSnackBar(SnackBar(content: Text(res.message)));
                            }
                          },
                          icon: const Icon(Icons.restore_rounded, size: 15),
                          label: const Text('Restore Backup', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'DESKTOP BROWSER URL CLIP BOOKMARKLET (#A)',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Copy this JavaScript bookmarklet into your Chrome/Edge bookmarks bar to clip any webpage into Orbito in 1 click:',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        const baseOrigin = 'https://saumyasrivastava.github.io/orbito/';
                        final currentBase = kIsWeb
                            ? '${Uri.base.origin}${Uri.base.path.isEmpty ? '/' : Uri.base.path}'
                            : baseOrigin;
                        final bookmarklet =
                            "javascript:(function(){var u=encodeURIComponent(location.href),t=encodeURIComponent(document.title);window.open('$currentBase#/?action=capture&url='+u+'&title='+t,'_blank');})();";
                        await Clipboard.setData(ClipboardData(text: bookmarklet));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied Browser URL Clip Bookmarklet! Paste into a new Chrome/Edge bookmark URL.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.bookmark_add_outlined, size: 15),
                      label: const Text('Copy 1-Click Bookmarklet', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // Web Keyboard Shortcuts & Command Palette Card
          CalmCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.keyboard_alt_outlined,
                      color: primaryColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Web Keyboard Shortcuts & Command Palette',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Use Ctrl/Cmd+K for quick jump across Notes, Tasks, Goals & Habits, Ctrl/Cmd+Q for Quick Capture, or open the full shortcuts reference.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => context.go('/shortcuts'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.keyboard_rounded, size: 16),
                  label: const Text(
                    'View All Web Shortcuts',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAndroidWidgetsPicker(Color primaryColor) {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (ctx, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.widgets_outlined, color: primaryColor),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Add Orbito Android Widget',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              if (!isAndroid)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 4,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '1-tap pinning works on Android devices (Android 8.0+). On Web/Desktop you can preview all ${HomeWidgetService.androidWidgetCatalog.length} available widgets below.',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: HomeWidgetService.androidWidgetCatalog.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (ctx, i) {
                    final item = HomeWidgetService.androidWidgetCatalog[i];
                    return CalmCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        Text(
                                          item.title,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.withValues(
                                              alpha: 0.16,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            item.cellSizeLabel,
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (item.isInteractiveBackground)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: primaryColor.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'Interactive',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: primaryColor,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.subtitle,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () async {
                                  final ok =
                                      await HomeWidgetService.requestPinAndroidWidget(
                                        item.providerName,
                                      );
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? 'Requested launcher pin for "${item.title}".'
                                            : (isAndroid
                                                  ? 'Your launcher does not support 1-tap pinning; add "${item.title}" from your home-screen Widgets menu.'
                                                  : 'Open Orbito on an Android phone to pin "${item.title}".'),
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  minimumSize: Size.zero,
                                ),
                                child: const Text(
                                  'Pin',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          AndroidWidgetPreviewCard(
                            providerName: item.providerName,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeModeOptionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color primaryColor;
  final VoidCallback onTap;

  const _ThemeModeOptionChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? primaryColor.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? primaryColor
                  : Colors.grey.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? primaryColor : Colors.grey,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: selected ? primaryColor : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VisualThemePresetCard extends StatelessWidget {
  final OrbitoVisualTheme theme;
  final bool selected;
  final bool previewDark;
  final VoidCallback onTap;

  const _VisualThemePresetCard({
    required this.theme,
    required this.selected,
    required this.previewDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final preset = OrbitoThemePalettes.forTheme(theme);
    final p = previewDark ? preset.dark : preset.light;
    final activeBorder = context.orbitoTheme.palette.primary;

    return Semantics(
      button: true,
      selected: selected,
      label: 'Option ${theme.optionNumber} ${theme.title}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? activeBorder : p.border,
                width: selected ? 2.0 : 1.0,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: p.primary.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Mini UI preview header bar + accent swatches
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: p.border, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 18,
                        height: 6,
                        decoration: BoxDecoration(
                          color: p.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        width: 8,
                        height: 6,
                        decoration: BoxDecoration(
                          color: p.secondary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const Spacer(),
                      if (selected)
                        Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: p.primary,
                        )
                      else
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: p.primary, width: 1.5),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'OPT ${theme.optionNumber}',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: p.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        theme.badge,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: p.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  theme.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: p.textMain,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AndroidHealthRow extends StatelessWidget {
  final String label;
  final bool healthy;
  final String okText;
  final String fixText;
  final VoidCallback onFix;

  const _AndroidHealthRow({
    required this.label,
    required this.healthy,
    required this.okText,
    required this.fixText,
    required this.onFix,
  });

  @override
  Widget build(BuildContext context) {
    final color = healthy ? CalmColors.success : const Color(0xFFD97706);
    return Row(
      children: [
        Icon(
          healthy ? Icons.check_circle_outline : Icons.warning_amber_rounded,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5),
          ),
        ),
        const SizedBox(width: 6),
        if (healthy)
          Text(
            okText,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          )
        else
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: color,
            ),
            onPressed: onFix,
            child: Text(
              fixText,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
  }
}
