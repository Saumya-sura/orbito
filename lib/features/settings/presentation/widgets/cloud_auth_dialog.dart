import 'package:flutter/material.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/network/supabase_service.dart';
import '../../../../core/services/app_preferences_controller.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../core/theme/color_palette.dart';

class CloudAuthDialog extends StatefulWidget {
  final bool initialCreateAccount;

  const CloudAuthDialog({
    super.key,
    this.initialCreateAccount = false,
  });

  static Future<bool> show(
    BuildContext context, {
    bool initialCreateAccount = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => CloudAuthDialog(
        initialCreateAccount: initialCreateAccount,
      ),
    );
    return result == true;
  }

  @override
  State<CloudAuthDialog> createState() => _CloudAuthDialogState();
}

class _CloudAuthDialogState extends State<CloudAuthDialog> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  late bool _isCreateMode;
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _isCreateMode = widget.initialCreateAccount;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  SupabaseService? get _supabase =>
      sl.isRegistered<SupabaseService>() ? sl<SupabaseService>() : null;
  SyncManager? get _syncManager =>
      sl.isRegistered<SyncManager>() ? sl<SyncManager>() : null;

  Future<void> _submit() async {
    final supabase = _supabase;
    final syncManager = _syncManager;
    if (supabase == null || !supabase.isInitialized) {
      setState(() {
        _statusIsError = true;
        _statusMessage = 'Cloud backend is still initializing or offline.';
      });
      return;
    }

    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (!email.contains('@') || !email.contains('.')) {
      setState(() {
        _statusIsError = true;
        _statusMessage = 'Enter a valid email address.';
      });
      return;
    }

    if (pass.length < 6) {
      setState(() {
        _statusIsError = true;
        _statusMessage = 'Password must be at least 6 characters.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _statusMessage = null;
    });

    try {
      if (_isCreateMode) {
        final res = await supabase.signUpWithEmail(
          email,
          pass,
          displayName: AppPreferencesController().displayName,
        );
        if (res?.user != null && supabase.isAuthenticated && syncManager != null) {
          await syncManager.ensureAccountIsolation(res!.user!.id);
          await syncManager.synchronize();
          if (mounted) {
            Navigator.of(context).pop(true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Signed up & syncing to cloud ($email)'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return;
        }

        if (mounted) {
          setState(() {
            _isSubmitting = false;
            _statusIsError = false;
            _statusMessage =
                'Account created! Verify your email link if required, then tap Sign In.';
            _isCreateMode = false;
          });
        }
      } else {
        final res = await supabase.signInWithEmail(email, pass);
        if (res?.user != null && syncManager != null) {
          await syncManager.ensureAccountIsolation(res!.user!.id);
          await syncManager.synchronize();
        }
        final summary = syncManager?.lastSummary?.describe() ?? 'Cloud synced!';
        if (mounted) {
          Navigator.of(context).pop(true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Signed in • $summary'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final raw = e.toString();
        final lower = raw.toLowerCase();
        final String friendlyMessage;
        if (lower.contains('failed host lookup') ||
            lower.contains('socketexception') ||
            lower.contains('authretryablefetchexception')) {
          friendlyMessage =
              'Cannot reach Supabase cloud server (DNS / network blocked). '
              'Check Wi-Fi/mobile data, or on Jio/Indian ISPs set Android Private DNS to dns.google or 1.1.1.1. '
              'Your data remains safely stored locally.';
        } else {
          friendlyMessage = raw.replaceFirst('Exception: ', '');
        }
        setState(() {
          _isSubmitting = false;
          _statusIsError = true;
          _statusMessage = friendlyMessage;
        });
      }
    }
  }

  Future<void> _sendPasswordReset() async {
    final supabase = _supabase;
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _statusIsError = true;
        _statusMessage = 'Enter your email address first to reset password.';
      });
      return;
    }
    if (supabase == null) return;
    try {
      await supabase.resetPassword(email);
      if (mounted) {
        setState(() {
          _statusIsError = false;
          _statusMessage = 'Password reset link sent to $email.';
        });
      }
    } catch (e) {
      if (mounted) {
        final raw = e.toString().toLowerCase();
        setState(() {
          _statusIsError = true;
          _statusMessage = (raw.contains('failed host lookup') ||
                  raw.contains('socketexception') ||
                  raw.contains('authretryablefetchexception'))
              ? 'Cannot reach Supabase server (DNS/network blocked). Set Private DNS to dns.google or check internet.'
              : 'Could not send reset email: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? CalmColors.darkPrimary : CalmColors.lightPrimary;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Row(
        children: [
          Icon(Icons.cloud_sync_outlined, color: primaryColor, size: 22),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Orbito Cloud Sync',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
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
                'Use the same email on Mobile & Web to sync your tasks, habits, N-day goals, notes, and focus sessions in real time.',
                style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.35),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Sign In')),
                      selected: !_isCreateMode,
                      onSelected: _isSubmitting
                          ? null
                          : (_) => setState(() {
                                _isCreateMode = false;
                                _statusMessage = null;
                              }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Create Account')),
                      selected: _isCreateMode,
                      onSelected: _isSubmitting
                          ? null
                          : (_) => setState(() {
                                _isCreateMode = true;
                                _statusMessage = null;
                              }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _emailCtrl,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'you@example.com',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passCtrl,
                enabled: !_isSubmitting,
                obscureText: _obscurePassword,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password (6+ chars)',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              if (!_isCreateMode)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _isSubmitting ? null : _sendPasswordReset,
                    child: const Text(
                      'Forgot Password?',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                )
              else
                const SizedBox(height: 10),
              if (_statusMessage != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (_statusIsError ? CalmColors.error : CalmColors.success)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _statusIsError ? CalmColors.error : CalmColors.success,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? Colors.black : Colors.white,
          ),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_isCreateMode ? 'Create & Sync' : 'Sign In & Sync'),
        ),
      ],
    );
  }
}
