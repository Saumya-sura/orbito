import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/theme/color_palette.dart';
import '../../../../shared/models/common_enums.dart';
import '../../../../shared/widgets/orbito_logo_mark.dart';
import '../../../habits/data/repositories/habit_repository.dart';
import '../../../habits/domain/models/habit.dart';
import 'cloud_auth_dialog.dart';

/// Clean 3-step onboarding modal to set user name, ritual cadence, and optional starter habits.
class OnboardingDialog extends StatefulWidget {
  final VoidCallback? onCompleted;

  const OnboardingDialog({super.key, this.onCompleted});

  @override
  State<OnboardingDialog> createState() => _OnboardingDialogState();
}

class _OnboardingDialogState extends State<OnboardingDialog> {
  late TextEditingController _nameController;
  late TimeOfDay _morningTime;
  late TimeOfDay _eveningTime;
  late int _dailyQuotaMins;

  final Map<String, bool> _starterHabits = {
    'Morning Deep Work Block': true,
    'Read 20 Minutes': false,
    'Evening Review & Plan': false,
  };

  @override
  void initState() {
    super.initState();
    final prefs = AppPreferencesController();
    _nameController = TextEditingController(
      text: prefs.displayName == 'Explorer' ? '' : prefs.displayName,
    );
    _morningTime = prefs.morningStartupTime;
    _eveningTime = prefs.eveningShutdownTime;
    _dailyQuotaMins = prefs.dailyFocusQuotaMinutes;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveAndFinish() async {
    final prefs = AppPreferencesController();
    final chosenName = _nameController.text.trim();
    if (chosenName.isNotEmpty) {
      await prefs.setDisplayName(chosenName);
    }
    await prefs.setMorningStartupTime(_morningTime);
    await prefs.setEveningShutdownTime(_eveningTime);
    await prefs.setFocusQuotas(
      dailyMinutes: _dailyQuotaMins,
      weeklyMinutes: prefs.weeklyFocusQuotaMinutes,
    );
    await prefs.setOnboardingCompleted(true);

    if (sl.isRegistered<HabitRepository>()) {
      final habitRepo = sl<HabitRepository>();
      final existingTitles = habitRepo.getHabits().map((h) => h.title.toLowerCase()).toSet();
      final now = DateTime.now();
      for (final entry in _starterHabits.entries) {
        if (entry.value && !existingTitles.contains(entry.key.toLowerCase())) {
          await habitRepo.saveHabit(
            Habit(
              id: const Uuid().v4(),
              title: entry.key,
              category: 'Focus & Craft',
              frequencyType: FrequencyType.daily,
              scheduledDays: const [1, 2, 3, 4, 5, 6, 7],
              startDate: now,
              createdAt: now,
            ),
          );
        }
      }
    }

    widget.onCompleted?.call();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = AppPreferencesController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;
    final supabase = sl.isRegistered<SupabaseService>() ? sl<SupabaseService>() : null;
    final signedInEmail = supabase?.isAuthenticated == true
        ? supabase?.currentUser?.email
        : null;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Row(
        children: [
          const OrbitoLogoMark(size: 30),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Welcome to Orbito',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Personalize your workspace & sign in with email to sync Mobile + Web.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (signedInEmail != null ? CalmColors.success : primaryColor)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (signedInEmail != null ? CalmColors.success : primaryColor)
                        .withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          signedInEmail != null
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_sync_outlined,
                          size: 16,
                          color: signedInEmail != null
                              ? CalmColors.success
                              : primaryColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            signedInEmail != null
                                ? 'Cloud Sync Active: $signedInEmail'
                                : 'Sync Mobile & Web with Email',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (signedInEmail == null) ...[
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final ok = await CloudAuthDialog.show(context);
                          if (ok && mounted) {
                            final syncedName = AppPreferencesController().displayName;
                            if (_nameController.text.trim().isEmpty &&
                                syncedName != 'Explorer') {
                              _nameController.text = syncedName;
                            }
                            setState(() {});
                          }
                        },
                        icon: const Icon(Icons.email_outlined, size: 15),
                        label: const Text(
                          'Sign In / Create Sync Account',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Your Name',
                  hintText: 'e.g., Alex',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _morningTime,
                        );
                        if (picked != null) setState(() => _morningTime = picked);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      icon: const Icon(Icons.wb_sunny_outlined, size: 15),
                      label: Text(
                        prefs.formatTimeDisplay(_morningTime),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _eveningTime,
                        );
                        if (picked != null) setState(() => _eveningTime = picked);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      icon: const Icon(Icons.nightlight_outlined, size: 15),
                      label: Text(
                        prefs.formatTimeDisplay(_eveningTime),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Daily Focus Quota: $_dailyQuotaMins min',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              SizedBox(
                width: double.infinity,
                child: Slider(
                  value: _dailyQuotaMins.toDouble().clamp(30, 360),
                  min: 30,
                  max: 360,
                  divisions: 22,
                  onChanged: (v) => setState(() => _dailyQuotaMins = (v / 15).round() * 15),
                ),
              ),
              const SizedBox(height: 6),
              const Text('Optional Starter Habits:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ..._starterHabits.entries.map(
                (e) => CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.key, style: const TextStyle(fontSize: 12)),
                  value: e.value,
                  onChanged: (v) => setState(() => _starterHabits[e.key] = v ?? false),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final nav = Navigator.of(context);
            await prefs.setOnboardingCompleted(true);
            if (mounted) nav.pop();
          },
          child: const Text('Skip'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? Colors.black : Colors.white,
          ),
          onPressed: _saveAndFinish,
          child: const Text('Launch Orbito'),
        ),
      ],
    );
  }
}
