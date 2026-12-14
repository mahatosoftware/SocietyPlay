import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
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
              title: 'No Active Community',
              subtitle: 'Join or create a society or play club to get started.',
              actionLabel: 'Discover Communities',
              onAction: () => context.go('/discover'),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(activeCommunityProvider);
              ref.invalidate(matchesProvider);
              ref.invalidate(purchasesProvider);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                community.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            StatusChip(
                              label: role.label,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Code: ${community.code} • ${community.city} • ${community.memberCount} Members',
                          style: Theme.of(context).textTheme.bodySmall,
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
                      icon: Icons.groups_2_outlined,
                      onTap: () => context.go('/groups'),
                    ),
                    const SizedBox(width: 10),
                    _StatCard(
                      label: 'Matches',
                      value: '${matches.length}',
                      icon: Icons.sports_cricket_outlined,
                      onTap: () => context.go('/games'),
                    ),
                    const SizedBox(width: 10),
                    _StatCard(
                      label: 'Purchases',
                      value: '${purchases.length}',
                      icon: Icons.savings_outlined,
                      onTap: () => context.go('/pooling'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Quick Actions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.inventory_2_outlined, size: 18),
                      label: const Text('Shared Equipment'),
                      onPressed: () => context.push('/equipment'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.people_outline, size: 18),
                      label: const Text('Members'),
                      onPressed: () => context.push('/members'),
                    ),
                    if (RolePermissions.canManageInvitations(role))
                      ActionChip(
                        avatar: const Icon(Icons.qr_code, size: 18),
                        label: const Text('Invite'),
                        onPressed: () => context.push('/invitations'),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Upcoming Matches',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (matches.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No matches scheduled yet.'),
                    ),
                  )
                else
                  ...matches.take(3).map(
                        (m) => Card(
                          child: ListTile(
                            leading: const Icon(Icons.sports_outlined),
                            title: Text(m.matchName),
                            subtitle: Text(
                              '${m.sportType} • ${m.location} • ${m.participants.length}/${m.participantLimit}',
                            ),
                            onTap: () => context.push('/games/${m.matchId}'),
                          ),
                        ),
                      ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Column(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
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

    return Scaffold(
      appBar: AppBar(title: const Text('Society Admin Dashboard')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.person_add_alt_1_outlined),
            title: const Text('Pending Join Requests'),
            trailing: Badge(
              isLabelVisible: pendingReqs.isNotEmpty,
              label: Text('${pendingReqs.length}'),
              child: const Icon(Icons.chevron_right),
            ),
            onTap: () => context.push('/admin/requests'),
          ),
          ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('Member Management'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/members'),
          ),
          ListTile(
            leading: const Icon(Icons.qr_code_2_outlined),
            title: const Text('Invitation Management & QR'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/invitations'),
          ),
          if (!(community?.isPrivatePlay ?? false))
            ListTile(
              leading: const Icon(Icons.apartment_outlined),
              title: const Text('Blocks and Flats'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/admin/blocks'),
            ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Society Settings'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/admin/settings'),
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
