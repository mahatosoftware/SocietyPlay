import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/utils/validators.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/sports_models.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/features/society/community_discovery_screens.dart';

class PlayGroupListScreen extends ConsumerWidget {
  const PlayGroupListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final community = ref.watch(activeCommunityProvider).valueOrNull;
    final role = ref.watch(currentCommunityRoleProvider);
    final groupsAsync = ref.watch(playGroupsProvider);
    final canCreate = community != null &&
        RolePermissions.canCreatePlayGroup(
          role,
          membersCanCreateGroups: community.settings.membersCanCreateGroups,
        );

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => showCommunitySwitcherSheet(context, ref),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text('Play Groups'),
              Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/groups/create'),
              icon: const Icon(Icons.add),
              label: const Text('New Group'),
            )
          : null,
      body: AsyncValueWidget<List<PlayGroup>>(
        value: groupsAsync,
        onRetry: () => ref.invalidate(playGroupsProvider),
        data: (list) {
          if (list.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.groups_2_rounded,
              secondaryIcon: Icons.sports_soccer_rounded,
              accentColor: context.palette.purple,
              title: 'No Play Groups Yet',
              subtitle:
                  'Create a sports group like Evening Cricket or Kids Badminton.',
              actionLabel: canCreate ? 'Create Play Group' : null,
              onAction: canCreate ? () => context.push('/groups/create') : null,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (ctx, i) {
              final g = list[i];
              final tone = AppTheme.toneForSport(ctx, g.sportType);
              return SoftCard(
                onTap: () => context.push('/groups/${g.groupId}'),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    TintedIconBadge(
                      icon: AppTheme.iconForSport(g.sportType),
                      color: tone.foreground,
                      backgroundColor: tone.pastel,
                      size: 48,
                      iconSize: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.groupName,
                            style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              StatusChip(
                                label: g.sportType,
                                color: tone.accent,
                                backgroundColor: tone.pastel,
                                textColor: tone.foreground,
                              ),
                              StatusChip(
                                label: g.approvalMode,
                                color: ctx.palette.blue,
                                backgroundColor: ctx.palette.bluePastel,
                                textColor: ctx.palette.blueText,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
class CreatePlayGroupScreen extends ConsumerStatefulWidget {
  const CreatePlayGroupScreen({super.key});

  @override
  ConsumerState<CreatePlayGroupScreen> createState() =>
      _CreatePlayGroupScreenState();
}

class _CreatePlayGroupScreenState extends ConsumerState<CreatePlayGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _sportType = AppConstants.sportTypes.first;
  String _visibility = 'societyMembersOnly';
  String _approvalMode = 'openJoin';
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final communityId = ref.read(activeCommunityIdProvider);
    final profile = ref.read(userProfileProvider).valueOrNull;
    if (communityId == null || profile == null) return;

    setState(() => _loading = true);
    try {
      await ref.read(sportsRepositoryProvider).createPlayGroup(
            communityId: communityId,
            groupName: _nameCtrl.text,
            sportType: _sportType,
            description: _descCtrl.text,
            createdBy: profile.userId,
            creatorDisplayName: profile.displayName,
            creatorUsername: profile.username,
            creatorPhotoUrl: profile.photoUrl,
            visibility: _visibility,
            approvalMode: _approvalMode,
          );
      if (mounted) context.pop();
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
      appBar: AppBar(title: const Text('Create Play Group')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Group Name (e.g. Evening Cricket)',
                ),
                validator: (v) =>
                    Validators.requiredText(v, 'Group name', minLength: 3),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _sportType,
                decoration: const InputDecoration(labelText: 'Sport / Activity'),
                items: AppConstants.sportTypes
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _sportType = v);
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _visibility,
                decoration: const InputDecoration(labelText: 'Visibility'),
                items: const [
                  DropdownMenuItem(
                      value: 'societyMembersOnly',
                      child: Text('Society Members Only')),
                  DropdownMenuItem(value: 'inviteOnly', child: Text('Invite Only')),
                  DropdownMenuItem(
                      value: 'publicCommunity', child: Text('Public Community')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _visibility = v);
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _approvalMode,
                decoration: const InputDecoration(labelText: 'Joining Mode'),
                items: const [
                  DropdownMenuItem(value: 'openJoin', child: Text('Open Join')),
                  DropdownMenuItem(
                      value: 'adminApproval', child: Text('Organizer Approval')),
                  DropdownMenuItem(value: 'inviteOnly', child: Text('Invite Only')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _approvalMode = v);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: const Text('Create Play Group'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
class PlayGroupDetailsScreen extends ConsumerWidget {
  const PlayGroupDetailsScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final profile = ref.watch(userProfileProvider).valueOrNull;
    if (communityId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Play Group')),
        body: EmptyStateWidget(
          icon: Icons.apartment_outlined,
          title: 'No Active Community',
          subtitle: 'Join or create a community to view play groups.',
          actionLabel: 'Discover Communities',
          onAction: () => context.go('/discover'),
        ),
      );
    }

    final key = (communityId: communityId, itemId: groupId);
    final groupAsync = ref.watch(playGroupByIdProvider(key));
    final membersAsync = ref.watch(groupMembersProvider(key));

    return Scaffold(
      appBar: AppBar(title: const Text('Play Group')),
      body: AsyncValueWidget<PlayGroup?>(
        value: groupAsync,
        data: (group) {
          if (group == null) {
            return const EmptyStateWidget(
              icon: Icons.group_off,
              title: 'Group Not Found',
              subtitle: 'This play group is no longer available.',
            );
          }
          final members = membersAsync.valueOrNull ?? const <GroupMember>[];
          final myMember = members
              .where((m) => m.userId == profile?.userId && m.status != 'removed')
              .firstOrNull;
          final isOrganizer = group.organizerId == profile?.userId;
          final role = ref.watch(currentCommunityRoleProvider);
          final canManageGroup =
              isOrganizer || RolePermissions.canManageSocietySettings(role);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.groupName,
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 6),
                      Text('${group.sportType} • ${group.visibility}'),
                      if (group.description.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(group.description),
                      ],
                      const SizedBox(height: 16),
                      if (myMember == null && profile != null) ...[
                        if (group.approvalMode == 'inviteOnly')
                          Text(
                            'Invite-only group. Ask the organizer to add you.',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontStyle: FontStyle.italic,
                            ),
                          )
                        else
                          FilledButton(
                            onPressed: () async {
                              try {
                                await ref
                                    .read(sportsRepositoryProvider)
                                    .joinPlayGroup(
                                      communityId: communityId,
                                      groupId: groupId,
                                      userId: profile.userId,
                                      displayName: profile.displayName,
                                      username: profile.username,
                                      photoUrl: profile.photoUrl,
                                      approvalMode: group.approvalMode,
                                    );
                                if (group.approvalMode == 'adminApproval' &&
                                    group.organizerId.isNotEmpty &&
                                    group.organizerId != profile.userId) {
                                  try {
                                    await ref
                                        .read(notificationRepositoryProvider)
                                        .saveNotification(
                                          userId: group.organizerId,
                                          title:
                                              'Group Join Request: ${group.groupName}',
                                          body:
                                              '${profile.displayName} requested to join ${group.groupName}.',
                                          type: 'group_join_request',
                                          data: {
                                            'route': '/groups/$groupId/members',
                                          },
                                        );
                                  } catch (_) {}
                                }
                              } on AppException catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(e.message)),
                                  );
                                }
                              }
                            },
                            child: Text(
                              group.approvalMode == 'openJoin'
                                  ? 'Join Group'
                                  : 'Request to Join Group',
                            ),
                          ),
                      ]
                      else if (myMember != null && !isOrganizer)
                        OutlinedButton(
                          onPressed: () => ref
                              .read(sportsRepositoryProvider)
                              .leavePlayGroup(
                                communityId: communityId,
                                groupId: groupId,
                                userId: profile!.userId,
                              ),
                          child: Text(
                            myMember.status == 'pending'
                                ? 'Pending Approval (Cancel)'
                                : 'Leave Group',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.people_outline),
                title: Text(
                  'Group Members (${members.where((m) => m.status == 'active').length})',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/groups/$groupId/members'),
              ),
              if (canManageGroup)
                ListTile(
                  leading: const Icon(Icons.person_add_alt_1_outlined),
                  title: const Text('Invite / Add Members'),
                  subtitle: const Text('Add society members or share group link'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showAddGroupMembersDialog(
                    context,
                    ref,
                    communityId: communityId,
                    group: group,
                    currentMembers: members,
                  ),
                ),
              ListTile(
                leading: const Icon(Icons.sports_cricket_outlined),
                title: const Text('Schedule a Match for this Group'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/games/create?groupId=$groupId'),
              ),
              if (myMember?.status == 'active') ...[
                ListTile(
                  leading: const Icon(Icons.savings_outlined),
                  title: const Text('Start a Group Buy for this Group'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/pooling/create?groupId=$groupId'),
                ),
                ListTile(
                  leading: const Icon(Icons.shopping_bag_outlined),
                  title: const Text('View Group Buys'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/pooling'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
class GroupMembersScreen extends ConsumerWidget {
  const GroupMembersScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    if (communityId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Play Group')),
        body: EmptyStateWidget(
          icon: Icons.apartment_outlined,
          title: 'No Active Community',
          subtitle: 'Join or create a community to view play groups.',
          actionLabel: 'Discover Communities',
          onAction: () => context.go('/discover'),
        ),
      );
    }

    final key = (communityId: communityId, itemId: groupId);
    final group = ref.watch(playGroupByIdProvider(key)).valueOrNull;
    final membersAsync = ref.watch(groupMembersProvider(key));
    final isOrganizer = group?.organizerId == uid;
    final role = ref.watch(currentCommunityRoleProvider);
    final canManageGroup =
        isOrganizer || RolePermissions.canManageSocietySettings(role);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Group Members'),
        actions: [
          if (canManageGroup && group != null)
            IconButton(
              tooltip: 'Invite / Add Members',
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: () => _showAddGroupMembersDialog(
                context,
                ref,
                communityId: communityId,
                group: group,
                currentMembers: membersAsync.valueOrNull ?? const [],
              ),
            ),
        ],
      ),
      body: AsyncValueWidget<List<GroupMember>>(
        value: membersAsync,
        data: (list) {
          final visible = list.where((m) => m.status != 'removed').toList();
          if (visible.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.people_outline,
              title: 'No Members',
              subtitle: 'No members in this play group yet.',
            );
          }
          return ListView.builder(
            itemCount: visible.length,
            itemBuilder: (ctx, i) {
              final m = visible[i];
              return ListTile(
                leading: CircleAvatar(
                  child: Text(
                    m.displayName.isNotEmpty ? m.displayName[0] : '?',
                  ),
                ),
                title: Text(m.displayName),
                subtitle: Text('@${m.username} • ${m.role} • ${m.status}'),
                trailing: (canManageGroup && m.status == 'pending')
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(sportsRepositoryProvider)
                                  .updateGroupMemberStatus(
                                    communityId: communityId,
                                    groupId: groupId,
                                    userId: m.userId,
                                    status: 'removed',
                                  );
                              try {
                                await ref
                                    .read(notificationRepositoryProvider)
                                    .saveNotification(
                                      userId: m.userId,
                                      title:
                                          'Group Request Declined: ${group?.groupName ?? "Play Group"}',
                                      body:
                                          'Your request to join ${group?.groupName ?? "the play group"} was declined.',
                                      type: 'group_join_rejected',
                                      data: {'route': '/groups/$groupId'},
                                    );
                              } catch (_) {}
                            },
                            child: const Text('Reject'),
                          ),
                          FilledButton(
                            onPressed: () async {
                              await ref
                                  .read(sportsRepositoryProvider)
                                  .updateGroupMemberStatus(
                                    communityId: communityId,
                                    groupId: groupId,
                                    userId: m.userId,
                                    status: 'active',
                                  );
                              try {
                                await ref
                                    .read(notificationRepositoryProvider)
                                    .saveNotification(
                                      userId: m.userId,
                                      title:
                                          'Approved: ${group?.groupName ?? "Play Group"}',
                                      body:
                                          'You are now an active member of ${group?.groupName ?? "the play group"}.',
                                      type: 'group_join_approved',
                                      data: {'route': '/groups/$groupId'},
                                    );
                              } catch (_) {}
                            },
                            child: const Text('Approve'),
                          ),
                        ],
                      )
                    : null,
              );
            },
          );
        },
      ),
    );
  }
}

Future<void> _showAddGroupMembersDialog(
  BuildContext context,
  WidgetRef ref, {
  required String communityId,
  required PlayGroup group,
  required List<GroupMember> currentMembers,
}) async {
  final societyMembers =
      ref.read(communityMembersProvider).valueOrNull ?? const [];
  final activeIds = currentMembers
      .where((m) => m.status == 'active')
      .map((m) => m.userId)
      .toSet();

  final candidates = societyMembers
      .where(
        (m) =>
            m.membershipStatus == 'active' &&
            m.role != CommunityRole.guest.value &&
            !activeIds.contains(m.userId),
      )
      .toList();

  final selectedIds = <String>{};
  var query = '';

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final visible = candidates.where((m) {
          if (query.trim().isEmpty) return true;
          final q = query.trim().toLowerCase();
          return m.displayName.toLowerCase().contains(q) ||
              m.username.toLowerCase().contains(q);
        }).toList();

        return AlertDialog(
          title: Text('Add Members to ${group.groupName}'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    SharePlus.instance.share(
                      ShareParams(
                        text:
                            'Join "${group.groupName}" (${group.sportType}) on SocietyPlay: ${AppConstants.baseUrl}/groups/${group.groupId}?c=$communityId',
                      ),
                    );
                  },
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share Group Link'),
                ),
                const SizedBox(height: 10),
                if (candidates.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'All active society members are already in this group.',
                    ),
                  )
                else ...[
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search society members...',
                    ),
                    onChanged: (v) => setState(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: visible.length,
                      itemBuilder: (_, i) {
                        final m = visible[i];
                        return CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: selectedIds.contains(m.userId),
                          title: Text(m.displayName),
                          subtitle: Text('@${m.username}'),
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                selectedIds.add(m.userId);
                              } else {
                                selectedIds.remove(m.userId);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Close'),
            ),
            if (candidates.isNotEmpty)
              FilledButton(
                onPressed:
                    selectedIds.isEmpty ? null : () => Navigator.pop(ctx, true),
                child: Text('Add (${selectedIds.length})'),
              ),
          ],
        );
      },
    ),
  );

  if (confirmed == true && selectedIds.isNotEmpty) {
    try {
      final repo = ref.read(sportsRepositoryProvider);
      final notifRepo = ref.read(notificationRepositoryProvider);
      for (final m in candidates.where((c) => selectedIds.contains(c.userId))) {
        await repo.addGroupMember(
          communityId: communityId,
          groupId: group.groupId,
          userId: m.userId,
          displayName: m.displayName,
          username: m.username,
          photoUrl: m.photoUrl,
        );
        try {
          await notifRepo.saveNotification(
            userId: m.userId,
            title: 'Added to ${group.groupName}',
            body: 'You were added to the ${group.sportType} play group.',
            type: 'group_added',
            data: {'route': '/groups/${group.groupId}'},
          );
        } catch (_) {}
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added ${selectedIds.length} member(s).')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }
}
