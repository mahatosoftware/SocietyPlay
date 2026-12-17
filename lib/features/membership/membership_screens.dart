import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/community.dart';
import 'package:societyplay/data/repositories/providers.dart';

class PendingJoinRequestsScreen extends ConsumerWidget {
  const PendingJoinRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final reqsAsync = ref.watch(pendingJoinRequestsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pending Join Requests')),
      body: communityId == null
          ? const SizedBox.shrink()
          : AsyncValueWidget<List<JoinRequest>>(
              value: reqsAsync,
              onRetry: () => ref.invalidate(pendingJoinRequestsProvider),
              data: (list) {
                if (list.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.inbox_rounded,
                    secondaryIcon: Icons.check_circle_outline,
                    title: 'No Pending Requests',
                    subtitle: 'All membership requests have been reviewed.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final r = list[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${r.displayName} (@${r.username})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Type: ${r.memberType}'
                              '${r.requestedBlock.isNotEmpty ? ' • Block ${r.requestedBlock}' : ''}'
                              '${r.flatNumber.isNotEmpty ? ' • Flat ${r.flatNumber}' : ''}',
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () async {
                                      try {
                                        await ref
                                            .read(societyRepositoryProvider)
                                            .reviewJoinRequest(
                                              communityId: communityId,
                                              requestId: r.requestId,
                                              decision: 'rejected',
                                            );
                                      } on AppException catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(content: Text(e.message)),
                                          );
                                        }
                                      }
                                    },
                                    child: const Text('Reject'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () async {
                                      try {
                                        await ref
                                            .read(societyRepositoryProvider)
                                            .reviewJoinRequest(
                                              communityId: communityId,
                                              requestId: r.requestId,
                                              decision: 'approved',
                                            );
                                      } on AppException catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(content: Text(e.message)),
                                          );
                                        }
                                      }
                                    },
                                    child: const Text('Approve'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

class MemberManagementScreen extends ConsumerStatefulWidget {
  const MemberManagementScreen({super.key});

  @override
  ConsumerState<MemberManagementScreen> createState() =>
      _MemberManagementScreenState();
}

class _MemberManagementScreenState
    extends ConsumerState<MemberManagementScreen> {
  String _search = '';
  String _roleFilter = 'all';
  String _statusFilter = 'active';

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(communityMembersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Community Members')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search by name or username',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All Roles'),
                        selected: _roleFilter == 'all',
                        onSelected: (_) => setState(() => _roleFilter = 'all'),
                      ),
                      const SizedBox(width: 6),
                      ...CommunityRole.values.map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(r.label),
                            selected: _roleFilter == r.value,
                            onSelected: (_) =>
                                setState(() => _roleFilter = r.value),
                          ),
                        ),
                      ),
                      FilterChip(
                        label: const Text('Suspended'),
                        selected: _statusFilter == 'suspended',
                        onSelected: (sel) => setState(
                          () => _statusFilter = sel ? 'suspended' : 'active',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: AsyncValueWidget<List<CommunityMember>>(
              value: membersAsync,
              onRetry: () => ref.invalidate(communityMembersProvider),
              data: (list) {
                final filtered = list.where((m) {
                  if (m.membershipStatus != _statusFilter) return false;
                  if (_roleFilter != 'all' && m.role != _roleFilter) return false;
                  if (_search.isNotEmpty) {
                    return m.displayName.toLowerCase().contains(_search) ||
                        m.username.toLowerCase().contains(_search);
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.people_outline,
                    title: 'No Matching Members',
                    subtitle: 'Try adjusting your search or filters.',
                  );
                }

                return ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final m = filtered[i];
                    return ListTile(
                      leading: CircleAvatar(
                        child: Text(
                          m.displayName.isNotEmpty
                              ? m.displayName[0].toUpperCase()
                              : '?',
                        ),
                      ),
                      title: Text(m.displayName),
                      subtitle: Text(
                        '@${m.username} • ${CommunityRole.fromString(m.role).label}'
                        '${m.block.isNotEmpty ? ' • ${m.block}' : ''}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/members/${m.userId}'),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class MemberDetailsScreen extends ConsumerWidget {
  const MemberDetailsScreen({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final actorRole = ref.watch(currentCommunityRoleProvider);
    final members = ref.watch(communityMembersProvider).valueOrNull ?? const [];
    final target = members.where((m) => m.userId == userId).firstOrNull;

    if (target == null || communityId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Member Details')),
        body: const EmptyStateWidget(
          icon: Icons.person_off_outlined,
          title: 'Member Not Found',
          subtitle: 'This member may have left or been removed.',
        ),
      );
    }

    final targetRole = CommunityRole.fromString(target.role);

    return Scaffold(
      appBar: AppBar(title: Text(target.displayName)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(target.displayName,
                      style: Theme.of(context).textTheme.titleLarge),
                  Text('@${target.username}'),
                  const SizedBox(height: 8),
                  Text('Role: ${targetRole.label}'),
                  Text('Status: ${target.membershipStatus}'),
                  if (target.block.isNotEmpty) Text('Block: ${target.block}'),
                  if (target.flatNumber.isNotEmpty)
                    Text('Flat: ${target.flatNumber}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (RolePermissions.canManageMembers(actorRole) &&
              targetRole != CommunityRole.owner) ...[
            Text('Assign Role', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                CommunityRole.admin,
                CommunityRole.sportsCoordinator,
                CommunityRole.security,
                CommunityRole.member,
                CommunityRole.guest,
              ]
                  .where((r) => RolePermissions.canAssignRole(
                        actorRole,
                        targetRole,
                        r,
                      ))
                  .map(
                    (r) => ChoiceChip(
                      label: Text(r.label),
                      selected: targetRole == r,
                      onSelected: (_) async {
                        try {
                          await ref
                              .read(societyRepositoryProvider)
                              .assignMemberRole(
                                communityId: communityId,
                                targetUserId: target.userId,
                                role: r.value,
                              );
                        } on AppException catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.message)),
                            );
                          }
                        }
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 24),
          ],
          if (RolePermissions.canTransferOwnership(actorRole) &&
              targetRole != CommunityRole.owner)
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  await ref.read(societyRepositoryProvider).transferOwnership(
                        communityId: communityId,
                        newOwnerId: target.userId,
                      );
                  if (context.mounted) context.pop();
                } on AppException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.message)),
                    );
                  }
                }
              },
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Transfer Ownership'),
            ),
          if (RolePermissions.canRemoveTarget(actorRole, targetRole)) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  await ref
                      .read(societyRepositoryProvider)
                      .removeOrSuspendMember(
                        communityId: communityId,
                        targetUserId: target.userId,
                        action: 'remove',
                      );
                  if (context.mounted) context.pop();
                } on AppException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.message)),
                    );
                  }
                }
              },
              icon: Icon(Icons.person_remove_outlined,
                  color: Theme.of(context).colorScheme.error),
              label: Text(
                'Remove Member',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
