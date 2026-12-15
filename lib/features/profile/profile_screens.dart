import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/utils/validators.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/user_profile.dart';
import 'package:societyplay/data/repositories/providers.dart';

class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: AsyncValueWidget<UserProfile?>(
        value: profileAsync,
        onRetry: () => ref.invalidate(userProfileProvider),
        data: (profile) {
          if (profile == null) {
            return const EmptyStateWidget(
              icon: Icons.person_off_outlined,
              title: 'Profile not found',
              subtitle: 'Please sign in again.',
            );
          }
          final palette = context.palette;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AnimatedFadeSlide(
                child: GradientBannerCard(
                  colors: [palette.blue, palette.purple],
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.7),
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 32,
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                          backgroundImage: profile.photoUrl != null
                              ? NetworkImage(profile.photoUrl!)
                              : null,
                          child: profile.photoUrl == null
                              ? Text(
                                  profile.displayName.isNotEmpty
                                      ? profile.displayName[0].toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.displayName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '@${profile.username}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile.email,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                onTap: () => context.push('/profile/edit'),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: TintedIconBadge(
                    icon: Icons.edit_rounded,
                    color: palette.blueText,
                    backgroundColor: palette.bluePastel,
                  ),
                  title: const Text('Edit Profile'),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
              const SizedBox(height: 10),
              SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                onTap: () => context.push('/communities'),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: TintedIconBadge(
                    icon: Icons.groups_rounded,
                    color: palette.greenText,
                    backgroundColor: palette.greenPastel,
                  ),
                  title: const Text('My Communities'),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
              const SizedBox(height: 10),
              SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                onTap: () => context.push('/profile/notifications'),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: TintedIconBadge(
                    icon: Icons.notifications_rounded,
                    color: palette.orangeText,
                    backgroundColor: palette.orangePastel,
                  ),
                  title: const Text('Notification Settings'),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
              const SizedBox(height: 10),
              SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                onTap: () => context.push('/profile/account'),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: TintedIconBadge(
                    icon: Icons.manage_accounts_rounded,
                    color: palette.purpleText,
                    backgroundColor: palette.purplePastel,
                  ),
                  title: const Text('Account Settings'),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
              const SizedBox(height: 18),
              SoftCard(
                backgroundColor: palette.dangerPastel,
                borderColor: palette.danger.withValues(alpha: 0.25),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                onTap: () async {
                  await ref.read(authRepositoryProvider).signOut();
                  if (context.mounted) context.go('/welcome');
                },
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: TintedIconBadge(
                    icon: Icons.logout_rounded,
                    color: palette.dangerText,
                    backgroundColor: palette.danger.withValues(alpha: 0.14),
                  ),
                  title: Text(
                    'Sign Out',
                    style: TextStyle(
                      color: palette.dangerText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _loading = false;
  bool _initialized = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(UserProfile profile) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ref.read(userRepositoryProvider).updateProfile(
            userId: profile.userId,
            displayName: _nameCtrl.text,
            phoneNumber: _phoneCtrl.text,
          );

      final newUsername = _usernameCtrl.text.trim().toLowerCase();
      if (newUsername != profile.normalizedUsername) {
        await ref.read(userRepositoryProvider).changeUsername(
              userId: profile.userId,
              newUsername: newUsername,
            );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated.')),
        );
        context.pop();
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    if (profile != null && !_initialized) {
      _nameCtrl.text = profile.displayName;
      _usernameCtrl.text = profile.username;
      _phoneCtrl.text = profile.phoneNumber ?? '';
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: profile == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 42,
                      backgroundImage: profile.photoUrl != null
                          ? NetworkImage(profile.photoUrl!)
                          : null,
                      child: profile.photoUrl == null
                          ? Text(
                              profile.displayName.isNotEmpty
                                  ? profile.displayName[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(fontSize: 28),
                            )
                          : null,
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Display Name'),
                      validator: Validators.fullName,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _usernameCtrl,
                      decoration: const InputDecoration(labelText: 'Username'),
                      validator: Validators.username,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number (Optional)',
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _loading ? null : () => _save(profile),
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save Changes'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    if (profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final prefs = profile.notificationPreferences;

    Future<void> update(NotificationPreferences updated) async {
      await ref
          .read(userRepositoryProvider)
          .updateNotificationPreferences(profile.userId, updated);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Notification Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Join Requests & Approvals'),
            value: prefs.joinRequests,
            onChanged: (v) => update(prefs.copyWith(joinRequests: v)),
          ),
          SwitchListTile(
            title: const Text('Community Invitations'),
            value: prefs.invitations,
            onChanged: (v) => update(prefs.copyWith(invitations: v)),
          ),
          SwitchListTile(
            title: const Text('Play Groups'),
            value: prefs.playGroups,
            onChanged: (v) => update(prefs.copyWith(playGroups: v)),
          ),
          SwitchListTile(
            title: const Text('Match Schedules & Reminders'),
            value: prefs.matches,
            onChanged: (v) => update(prefs.copyWith(matches: v)),
          ),
          SwitchListTile(
            title: const Text('Group Purchases & Contributions'),
            value: prefs.purchases,
            onChanged: (v) => update(prefs.copyWith(purchases: v)),
          ),
          SwitchListTile(
            title: const Text('Equipment Reservations & Returns'),
            value: prefs.equipment,
            onChanged: (v) => update(prefs.copyWith(equipment: v)),
          ),
        ],
      ),
    );
  }
}

class AccountSettingsScreen extends ConsumerWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final isPasswordUser = profile?.authProvider == 'password';

    return Scaffold(
      appBar: AppBar(title: const Text('Account Settings')),
      body: ListView(
        children: [
          if (isPasswordUser)
            ListTile(
              leading: const Icon(Icons.lock_reset_outlined),
              title: const Text('Change Password'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profile/change-password'),
            ),
          if (!isPasswordUser)
            ListTile(
              leading: const Icon(Icons.switch_account_outlined),
              title: const Text('Switch Google Account'),
              onTap: () async {
                try {
                  await ref
                      .read(authRepositoryProvider)
                      .signInWithGoogle(forceAccountPicker: true);
                  if (context.mounted) context.go('/');
                } on AppException catch (e) {
                  if (context.mounted && e.code != 'cancelled') {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(e.message)));
                  }
                }
              },
            ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined,
                color: Theme.of(context).colorScheme.error),
            title: Text(
              'Delete Account',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: () => _confirmDelete(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account?'),
        content: const Text(
          'This permanently deletes your account, username reservation, and active memberships.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      try {
        await ref.read(authRepositoryProvider).deleteAccount();
        if (context.mounted) context.go('/welcome');
      } on AppException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }
  }
}

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(
            currentPassword: _currentCtrl.text,
            newPassword: _newCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated.')),
        );
        context.pop();
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change Password')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _currentCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Current Password'),
                validator: (v) =>
                    (v ?? '').isEmpty ? 'Current password required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _newCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New Password'),
                validator: Validators.password,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirm Password'),
                validator: (v) => Validators.confirmPassword(v, _newCtrl.text),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: const Text('Update Password'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
