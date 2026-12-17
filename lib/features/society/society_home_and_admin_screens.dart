import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/community.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/features/society/community_discovery_screens.dart';

class SocietyHomeScreen extends ConsumerWidget {
  const SocietyHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityAsync = ref.watch(activeCommunityProvider);
    final role = ref.watch(currentCommunityRoleProvider);
    final matches = ref.watch(matchesProvider).valueOrNull ?? const [];
    final purchases = ref.watch(purchasesProvider).valueOrNull ?? const [];
    final groups = ref.watch(playGroupsProvider).valueOrNull ?? const [];
    final pendingReqs =
        ref.watch(pendingJoinRequestsProvider).valueOrNull ?? const [];
    final unreadNotifs = ref.watch(unreadNotificationCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => showCommunitySwitcherSheet(context, ref),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  communityAsync.valueOrNull?.name ?? 'SocietyPlay',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: unreadNotifs > 0,
              label: Text('$unreadNotifs'),
              child: const Icon(Icons.notifications_outlined),
            ),
            tooltip: 'Notifications',
            onPressed: () => context.push('/notifications'),
          ),
          if (RolePermissions.canManageMembers(role))
            IconButton(
              icon: Badge(
                isLabelVisible: pendingReqs.isNotEmpty,
                label: Text('${pendingReqs.length}'),
                child: const Icon(Icons.admin_panel_settings_outlined),
              ),
              tooltip: 'Admin Dashboard',
              onPressed: () => context.push('/admin'),
            ),
        ],
      ),
      body: AsyncValueWidget<Community?>(
        value: communityAsync,
        onRetry: () => ref.invalidate(activeCommunityProvider),
        data: (community) {
          if (community == null) {
            return EmptyStateWidget(
              icon: Icons.apartment_outlined,
              secondaryIcon: Icons.sports_cricket_rounded,
              accentColor: context.palette.blue,
              title: 'No Active Community',
              subtitle: 'Join or create a society or play club to get started.',
              actionLabel: 'Discover Communities',
              onAction: () => context.go('/discover'),
            );
          }

          final palette = context.palette;
          final theme = Theme.of(context);

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(activeCommunityProvider);
              ref.invalidate(matchesProvider);
              ref.invalidate(purchasesProvider);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AnimatedFadeSlide(
                  child: GradientBannerCard(
                    colors: [palette.blue, palette.teal],
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.apartment_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    community.name,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    community.city,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          Colors.white.withValues(alpha: 0.88),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                role.label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _BannerPill(
                              icon: Icons.tag_rounded,
                              label: 'Code: ${community.code}',
                            ),
                            _BannerPill(
                              icon: Icons.people_alt_rounded,
                              label: '${community.memberCount} Members',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _StatCard(
                      label: 'Groups',
                      value: '${groups.length}',
                      icon: Icons.groups_2_rounded,
                      accentColor: palette.purple,
                      pastelColor: palette.purplePastel,
                      foregroundColor: palette.purpleText,
                      onTap: () => context.go('/groups'),
                    ),
                    const SizedBox(width: 10),
                    _StatCard(
                      label: 'Matches',
                      value: '${matches.length}',
                      icon: Icons.sports_cricket_rounded,
                      accentColor: palette.green,
                      pastelColor: palette.greenPastel,
                      foregroundColor: palette.greenText,
                      onTap: () => context.go('/games'),
                    ),
                    const SizedBox(width: 10),
                    _StatCard(
                      label: 'Purchases',
                      value: '${purchases.length}',
                      icon: Icons.savings_rounded,
                      accentColor: palette.orange,
                      pastelColor: palette.orangePastel,
                      foregroundColor: palette.orangeText,
                      onTap: () => context.go('/pooling'),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                SectionHeader(
                  title: 'Quick Actions',
                  icon: Icons.bolt_rounded,
                  color: palette.blueText,
                  backgroundColor: palette.bluePastel,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _QuickActionTile(
                        icon: Icons.inventory_2_rounded,
                        label: 'GearHub',
                        color: palette.tealText,
                        pastel: palette.tealPastel,
                        onTap: () => context.push('/equipment'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickActionTile(
                        icon: Icons.qr_code_scanner_rounded,
                        label: 'GearTrack',
                        color: palette.purpleText,
                        pastel: palette.purplePastel,
                        onTap: () => context.push('/circulation'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickActionTile(
                        icon: Icons.people_rounded,
                        label: 'Members',
                        color: palette.blueText,
                        pastel: palette.bluePastel,
                        onTap: () => context.push('/members'),
                      ),
                    ),
                    if (RolePermissions.canManageInvitations(role)) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickActionTile(
                          icon: Icons.qr_code_2_rounded,
                          label: 'Invite',
                          color: palette.pinkText,
                          pastel: palette.pinkPastel,
                          onTap: () => context.push('/invitations'),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 22),
                SectionHeader(
                  title: 'Upcoming Matches',
                  icon: Icons.emoji_events_rounded,
                  color: palette.greenText,
                  backgroundColor: palette.greenPastel,
                  trailing: TextButton(
                    onPressed: () => context.go('/games'),
                    child: const Text('See All'),
                  ),
                ),
                const SizedBox(height: 10),
                if (matches.where((m) => m.isUpcoming()).isEmpty)
                  SoftCard(
                    backgroundColor: palette.greenPastel.withValues(alpha: 0.6),
                    borderColor: palette.green.withValues(alpha: 0.25),
                    child: Row(
                      children: [
                        TintedIconBadge(
                          icon: Icons.sports_cricket_rounded,
                          color: palette.greenText,
                          backgroundColor: palette.green.withValues(alpha: 0.14),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'No matches scheduled yet. Tap Games to organize one!',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: palette.greenText,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...matches.where((m) => m.isUpcoming()).take(3).map((m) {
                    final tone = AppTheme.toneForSport(context, m.sportType);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SoftCard(
                        onTap: () => context.push('/games/${m.matchId}'),
                        child: Row(
                          children: [
                            TintedIconBadge(
                              icon: AppTheme.iconForSport(m.sportType),
                              color: tone.foreground,
                              backgroundColor: tone.pastel,
                              size: 46,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.matchName,
                                    style:
                                        theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${m.sportType} • ${m.location}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            StatusChip(
                              label:
                                  '${m.participants.length}/${m.participantLimit}',
                              icon: Icons.people_outline,
                              color: tone.accent,
                              backgroundColor: tone.pastel,
                              textColor: tone.foreground,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BannerPill extends StatelessWidget {
  const _BannerPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.pastel,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color pastel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      backgroundColor: pastel.withValues(alpha: 0.7),
      borderColor: color.withValues(alpha: 0.2),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      onTap: onTap,
      elevated: false,
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    required this.pastelColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final Color pastelColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SoftCard(
        backgroundColor: pastelColor.withValues(alpha: 0.85),
        borderColor: accentColor.withValues(alpha: 0.24),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        onTap: onTap,
        child: Column(
          children: [
            TintedIconBadge(
              icon: icon,
              color: foregroundColor,
              backgroundColor: accentColor.withValues(alpha: 0.16),
              size: 38,
              iconSize: 20,
              circular: true,
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: foregroundColor,
                  ),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: foregroundColor.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class SocietyAdminDashboardScreen extends ConsumerWidget {
  const SocietyAdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final community = ref.watch(activeCommunityProvider).valueOrNull;
    final pendingReqs =
        ref.watch(pendingJoinRequestsProvider).valueOrNull ?? const [];
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(title: const Text('Society Admin Dashboard')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            onTap: () => context.push('/admin/requests'),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: TintedIconBadge(
                icon: Icons.person_add_alt_1_rounded,
                color: palette.blueText,
                backgroundColor: palette.bluePastel,
              ),
              title: const Text('Pending Join Requests'),
              trailing: Badge(
                isLabelVisible: pendingReqs.isNotEmpty,
                label: Text('${pendingReqs.length}'),
                child: const Icon(Icons.chevron_right),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            onTap: () => context.push('/members'),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: TintedIconBadge(
                icon: Icons.people_rounded,
                color: palette.greenText,
                backgroundColor: palette.greenPastel,
              ),
              title: const Text('Member Management'),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            onTap: () => context.push('/invitations'),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: TintedIconBadge(
                icon: Icons.qr_code_2_rounded,
                color: palette.purpleText,
                backgroundColor: palette.purplePastel,
              ),
              title: const Text('Invitation Management & QR'),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
          if (!(community?.isPrivatePlay ?? false)) ...[
            const SizedBox(height: 10),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              onTap: () => context.push('/admin/blocks'),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: TintedIconBadge(
                  icon: Icons.apartment_rounded,
                  color: palette.orangeText,
                  backgroundColor: palette.orangePastel,
                ),
                title: const Text('Blocks and Flats'),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
          ],
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            onTap: () => context.push('/admin/settings'),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: TintedIconBadge(
                icon: Icons.settings_rounded,
                color: palette.tealText,
                backgroundColor: palette.tealPastel,
              ),
              title: const Text('Society Settings'),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        ],
      ),
    );
  }
}

class SocietySettingsScreen extends ConsumerStatefulWidget {
  const SocietySettingsScreen({super.key});

  @override
  ConsumerState<SocietySettingsScreen> createState() =>
      _SocietySettingsScreenState();
}

class _SocietySettingsScreenState extends ConsumerState<SocietySettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _initialized = false;
  bool _saving = false;
  String _approvalMode = 'adminApproval';
  CommunitySettings _settings = const CommunitySettings();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(Community c) async {
    setState(() => _saving = true);
    try {
      await ref.read(societyRepositoryProvider).updateCommunitySettings(
            communityId: c.communityId,
            name: _nameCtrl.text,
            description: _descCtrl.text,
            address: _addressCtrl.text,
            approvalMode: _approvalMode,
            settings: _settings,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings saved.')),
        );
        context.pop();
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final community = ref.watch(activeCommunityProvider).valueOrNull;
    if (community == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_initialized) {
      _nameCtrl.text = community.name;
      _descCtrl.text = community.description;
      _addressCtrl.text = community.address;
      _approvalMode = community.approvalMode;
      _settings = community.settings;
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Society Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Community Name'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _addressCtrl,
            decoration: const InputDecoration(labelText: 'Address'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _descCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _approvalMode,
            decoration: const InputDecoration(labelText: 'Joining Policy'),
            items: const [
              DropdownMenuItem(
                  value: 'adminApproval', child: Text('Admin Approval Required')),
              DropdownMenuItem(value: 'inviteOnly', child: Text('Invite Only')),
              DropdownMenuItem(value: 'open', child: Text('Open Joining')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _approvalMode = v);
            },
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('Members can create Play Groups'),
            value: _settings.membersCanCreateGroups,
            onChanged: (v) => setState(
              () => _settings = _settings.copyWith(membersCanCreateGroups: v),
            ),
          ),
          SwitchListTile(
            title: const Text('Members can create Group Purchases'),
            value: _settings.membersCanCreatePurchases,
            onChanged: (v) => setState(
              () =>
                  _settings = _settings.copyWith(membersCanCreatePurchases: v),
            ),
          ),
          SwitchListTile(
            title: const Text('Activities require approval'),
            value: _settings.activitiesRequireApproval,
            onChanged: (v) => setState(
              () =>
                  _settings = _settings.copyWith(activitiesRequireApproval: v),
            ),
          ),
          SwitchListTile(
            title: const Text('Guests can participate'),
            value: _settings.guestsAllowed,
            onChanged: (v) => setState(
              () => _settings = _settings.copyWith(guestsAllowed: v),
            ),
          ),
          SwitchListTile(
            title: const Text('Show member count in public search'),
            value: _settings.memberCountPublic,
            onChanged: (v) => setState(
              () => _settings = _settings.copyWith(memberCountPublic: v),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : () => _save(community),
            child: const Text('Save Settings'),
          ),
        ],
      ),
    );
  }
}

class BlocksAndFlatsScreen extends ConsumerStatefulWidget {
  const BlocksAndFlatsScreen({super.key});

  @override
  ConsumerState<BlocksAndFlatsScreen> createState() =>
      _BlocksAndFlatsScreenState();
}

class _BlocksAndFlatsScreenState extends ConsumerState<BlocksAndFlatsScreen> {
  final _blockCtrl = TextEditingController();

  @override
  void dispose() {
    _blockCtrl.dispose();
    super.dispose();
  }

  Future<void> _addBlock(Community c) async {
    final name = _blockCtrl.text.trim();
    if (name.isEmpty) return;
    final updated = [...c.blocks, name];
    await ref.read(societyRepositoryProvider).updateCommunitySettings(
          communityId: c.communityId,
          blocks: updated,
        );
    _blockCtrl.clear();
  }

  Future<void> _removeBlock(Community c, String block) async {
    final updated = c.blocks.where((b) => b != block).toList();
    await ref.read(societyRepositoryProvider).updateCommunitySettings(
          communityId: c.communityId,
          blocks: updated,
        );
  }

  @override
  Widget build(BuildContext context) {
    final community = ref.watch(activeCommunityProvider).valueOrNull;
    if (community == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Blocks & Towers')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _blockCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Add Block / Tower (e.g. Tower A)',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _addBlock(community),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: community.blocks.isEmpty
                  ? const EmptyStateWidget(
                      icon: Icons.apartment,
                      title: 'No Blocks Added',
                      subtitle: 'Add blocks or towers for resident filtering.',
                    )
                  : ListView.builder(
                      itemCount: community.blocks.length,
                      itemBuilder: (ctx, i) {
                        final block = community.blocks[i];
                        return ListTile(
                          leading: const Icon(Icons.domain),
                          title: Text(block),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _removeBlock(community, block),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
