import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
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

Future<void> _shareMatch(MatchEvent match) async {
  final dateLabel = DateFormat('dd MMM yyyy').format(match.scheduledDate);
  await SharePlus.instance.share(
    ShareParams(
      text: match.shareText(dateLabel: dateLabel),
      subject: '${match.matchName} • Match ID: ${match.matchId}',
    ),
  );
}

Future<void> _copyMatchId(BuildContext context, String matchId) async {
  await Clipboard.setData(ClipboardData(text: matchId));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Match ID copied: $matchId')),
    );
  }
}

class MatchListScreen extends ConsumerStatefulWidget {
  const MatchListScreen({super.key});

  @override
  ConsumerState<MatchListScreen> createState() => _MatchListScreenState();
}

class _MatchListScreenState extends ConsumerState<MatchListScreen> {
  static const List<int> _filterOptions = [7, 30, 90, 365];
  int _selectedDays = 30;

  @override
  Widget build(BuildContext context) {
    final matchesAsync = ref.watch(matchesProvider);
    final role = ref.watch(currentCommunityRoleProvider);
    final playGroups = ref.watch(playGroupsProvider).valueOrNull ?? const [];
    final groupNames = {for (final g in playGroups) g.groupId: g.groupName};
    final canCreate = RolePermissions.canOrganizeMatch(role);

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => showCommunitySwitcherSheet(context, ref),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text('Matches & Games'),
              Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/games/create'),
              icon: const Icon(Icons.add),
              label: const Text('Schedule Match'),
            )
          : null,
      body: AsyncValueWidget<List<MatchEvent>>(
        value: matchesAsync,
        onRetry: () => ref.invalidate(matchesProvider),
        data: (list) {
          final now = DateTime.now();
          final filtered = list
              .where((m) => m.isWithinNextDays(_selectedDays, now: now))
              .toList();
          final palette = context.palette;
          final theme = Theme.of(context);

          return Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: _filterOptions.map((days) {
                    final selected = _selectedDays == days;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('Next $days days'),
                        selected: selected,
                        onSelected: (_) => setState(() => _selectedDays = days),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateWidget(
                        icon: Icons.sports_cricket_rounded,
                        secondaryIcon: Icons.emoji_events_rounded,
                        accentColor: palette.green,
                        title: 'No Matches in Next $_selectedDays Days',
                        subtitle:
                            'Try a wider date range or schedule a match for your society or play group.',
                        actionLabel: canCreate ? 'Schedule Match' : null,
                        onAction: canCreate
                            ? () => context.push('/games/create')
                            : null,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, i) {
                          final m = filtered[i];
              final isOpenToAll = m.groupId.isEmpty || m.groupId == 'general';
              final scopeText = isOpenToAll
                  ? 'Open to All'
                  : (groupNames[m.groupId] ?? 'Play Group');
              final tone = AppTheme.toneForSport(ctx, m.sportType);
              final isCancelled = m.status == 'cancelled';
              final statusColor = isCancelled
                  ? palette.danger
                  : (m.isFull ? palette.orange : palette.green);
              final statusBg = isCancelled
                  ? palette.dangerPastel
                  : (m.isFull ? palette.orangePastel : palette.greenPastel);
              final statusFg = isCancelled
                  ? palette.dangerText
                  : (m.isFull ? palette.orangeText : palette.greenText);

              return SoftCard(
                onTap: () => context.push('/games/${m.matchId}'),
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TintedIconBadge(
                      icon: isCancelled
                          ? Icons.cancel_rounded
                          : AppTheme.iconForSport(m.sportType),
                      color: isCancelled ? palette.dangerText : tone.foreground,
                      backgroundColor:
                          isCancelled ? palette.dangerPastel : tone.pastel,
                      size: 48,
                      iconSize: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  m.matchName,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusChip(
                                label: m.status.toUpperCase(),
                                color: statusColor,
                                backgroundColor: statusBg,
                                textColor: statusFg,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              StatusChip(
                                label: m.sportType,
                                color: tone.accent,
                                backgroundColor: tone.pastel,
                                textColor: tone.foreground,
                              ),
                              StatusChip(
                                label: scopeText,
                                color: palette.purple,
                                backgroundColor: palette.purplePastel,
                                textColor: palette.purpleText,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${DateFormat('dd MMM').format(m.scheduledDate)} • ${m.startTime} • ${m.location}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${m.participants.length}/${m.participantLimit} players joined',
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: tone.foreground,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'ID: ${m.matchId}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: theme.colorScheme.onSurfaceVariant,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Share Match',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _shareMatch(m),
                                icon: const Icon(Icons.share_outlined, size: 20),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class CreateMatchScreen extends ConsumerStatefulWidget {
  const CreateMatchScreen({super.key, this.initialGroupId});

  final String? initialGroupId;

  @override
  ConsumerState<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _CreateMatchScreenState extends ConsumerState<CreateMatchScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _startCtrl = TextEditingController(text: '07:00 AM');
  final _endCtrl = TextEditingController(text: '09:00 AM');
  final _limitCtrl = TextEditingController(text: '14');
  String _sportType = AppConstants.sportTypes.first;
  late String _selectedGroupId;
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.initialGroupId ?? 'general';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _limitCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final communityId = ref.read(activeCommunityIdProvider);
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (communityId == null || uid == null) return;

    setState(() => _loading = true);
    try {
      await ref.read(sportsRepositoryProvider).createMatch(
            communityId: communityId,
            groupId: _selectedGroupId,
            matchName: _nameCtrl.text,
            sportType: _sportType,
            location: _locationCtrl.text,
            scheduledDate: _date,
            startTime: _startCtrl.text,
            endTime: _endCtrl.text,
            organizerId: uid,
            participantLimit: int.tryParse(_limitCtrl.text) ?? 12,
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
    final playGroups = ref.watch(playGroupsProvider).valueOrNull ?? const [];
    final myGroupIds = ref.watch(myActivePlayGroupIdsProvider);
    final eligibleGroups =
        playGroups.where((g) => myGroupIds.contains(g.groupId)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Schedule Match')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              DropdownButtonFormField<String>(
                initialValue: eligibleGroups
                        .any((g) => g.groupId == _selectedGroupId)
                    ? _selectedGroupId
                    : 'general',
                decoration: const InputDecoration(
                  labelText: 'Open To (All or Play Group)',
                ),
                items: [
                  const DropdownMenuItem(
                    value: 'general',
                    child: Text('Open to All (Entire Community)'),
                  ),
                  ...eligibleGroups.map(
                    (g) => DropdownMenuItem(
                      value: g.groupId,
                      child: Text('Play Group: ${g.groupName}'),
                    ),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selectedGroupId = v);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Match Name (e.g. Sunday Morning Cricket)',
                ),
                validator: (v) =>
                    Validators.requiredText(v, 'Match name', minLength: 3),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _sportType,
                decoration: const InputDecoration(labelText: 'Sport'),
                items: AppConstants.sportTypes
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _sportType = v);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _locationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Location / Court / Turf',
                ),
                validator: (v) => Validators.requiredText(v, 'Location'),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Date: ${DateFormat('EEE, dd MMM yyyy').format(_date)}',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null && mounted) setState(() => _date = picked);
                },
              ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _startCtrl,
                      decoration: const InputDecoration(labelText: 'Start Time'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _endCtrl,
                      decoration: const InputDecoration(labelText: 'End Time'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _limitCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Player Limit'),
                validator: (v) => Validators.positiveNumber(v, 'player limit'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: const Text('Create Match'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MatchDetailsScreen extends ConsumerWidget {
  const MatchDetailsScreen({
    super.key,
    required this.matchId,
    this.communityId,
  });

  final String matchId;
  final String? communityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effectiveCommunityId =
        (communityId != null && communityId!.isNotEmpty)
            ? communityId
            : ref.watch(activeCommunityIdProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final role = ref.watch(currentCommunityRoleProvider);
    if (effectiveCommunityId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final matchAsync = ref.watch(
      matchByIdProvider((communityId: effectiveCommunityId, itemId: matchId)),
    );
    final loadedMatch = matchAsync.valueOrNull;
    final myGroupIdsForAppBar = ref.watch(myActivePlayGroupIdsProvider);
    final canShareFromAppBar = loadedMatch != null &&
        (loadedMatch.groupId.isEmpty ||
            loadedMatch.groupId == 'general' ||
            myGroupIdsForAppBar.contains(loadedMatch.groupId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Match Details'),
        actions: [
          if (canShareFromAppBar)
            IconButton(
              tooltip: 'Share Match',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => _shareMatch(loadedMatch),
            ),
        ],
      ),
      body: AsyncValueWidget<MatchEvent?>(
        value: matchAsync,
        data: (match) {
          if (match == null) {
            return const EmptyStateWidget(
              icon: Icons.sports_outlined,
              title: 'Match Not Found',
              subtitle: 'This match may have been removed.',
            );
          }

          final isOpenToAll =
              match.groupId.isEmpty || match.groupId == 'general';
          final playGroups =
              ref.watch(playGroupsProvider).valueOrNull ?? const [];
          final groupMatch = isOpenToAll
              ? null
              : playGroups
                  .where((g) => g.groupId == match.groupId)
                  .firstOrNull;
          final myGroupIds = ref.watch(myActivePlayGroupIdsProvider);
          if (!isOpenToAll && !myGroupIds.contains(match.groupId)) {
            return EmptyStateWidget(
              icon: Icons.lock_outline,
              title: 'Access Restricted',
              subtitle: groupMatch != null
                  ? 'Only active members of "${groupMatch.groupName}" can view or join this match.'
                  : 'Only active members of the associated Play Group can view or join this match.',
              actionLabel: 'Browse Play Groups',
              onAction: () => context.go('/groups'),
            );
          }

          final isJoined = uid != null && match.participants.contains(uid);
          final isSub = uid != null && match.substitutes.contains(uid);
          final canManage = match.organizerId == uid ||
              RolePermissions.canOrganizeMatch(role);

          final palette = context.palette;
          final tone = AppTheme.toneForSport(context, match.sportType);
          final isCancelled = match.status == 'cancelled';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SoftCard(
                backgroundColor: tone.pastel.withValues(alpha: 0.5),
                borderColor: tone.accent.withValues(alpha: 0.25),
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TintedIconBadge(
                          icon: AppTheme.iconForSport(match.sportType),
                          color: tone.foreground,
                          backgroundColor: tone.accent.withValues(alpha: 0.16),
                          size: 46,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            match.matchName,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        StatusChip(
                          label: match.status.toUpperCase(),
                          color: isCancelled ? palette.danger : palette.green,
                          backgroundColor: isCancelled
                              ? palette.dangerPastel
                              : palette.greenPastel,
                          textColor: isCancelled
                              ? palette.dangerText
                              : palette.greenText,
                        ),
                        StatusChip(
                          label: match.sportType,
                          color: tone.accent,
                          backgroundColor: tone.pastel,
                          textColor: tone.foreground,
                        ),
                        StatusChip(
                          label: isOpenToAll
                              ? 'Open to All'
                              : 'Play Group: ${groupMatch?.groupName ?? 'Group'}',
                          icon: isOpenToAll
                              ? Icons.public_outlined
                              : Icons.groups_2_outlined,
                          color: palette.purple,
                          backgroundColor: palette.purplePastel,
                          textColor: palette.purpleText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Location: ${match.location}'),
                    const SizedBox(height: 4),
                    Text(
                      'When: ${DateFormat('dd MMM yyyy').format(match.scheduledDate)} • ${match.startTime} - ${match.endTime}',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Players: ${match.participants.length} / ${match.participantLimit} (Subs: ${match.substitutes.length})',
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Match ID: ${match.matchId}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontFamily: 'monospace',
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy Match ID',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _copyMatchId(context, match.matchId),
                          icon: const Icon(Icons.copy_rounded, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Share Match',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _shareMatch(match),
                          icon: const Icon(Icons.share_outlined, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (match.status != 'cancelled' && uid != null) ...[
                if (!isJoined && !isSub)
                  FilledButton(
                    onPressed: () async {
                      try {
                        await ref.read(sportsRepositoryProvider).joinMatch(
                              communityId: effectiveCommunityId,
                              matchId: matchId,
                              userId: uid,
                              asSubstitute: match.isFull,
                            );
                      } on AppException catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(e.message)));
                        }
                      }
                    },
                    child: Text(
                      match.isFull ? 'Join as Substitute' : 'Join Match',
                    ),
                  )
                else
                  OutlinedButton(
                    onPressed: () => ref.read(sportsRepositoryProvider).leaveMatch(
                          communityId: effectiveCommunityId,
                          matchId: matchId,
                          userId: uid,
                        ),
                    child: const Text('Leave Match'),
                  ),
              ],
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.people_outline),
                title: Text(
                  'Participants (${match.participants.length}) & Attendance',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/games/$matchId/participants'),
              ),
              if (canManage && match.status != 'cancelled')
                ListTile(
                  leading: Icon(Icons.cancel_outlined,
                      color: Theme.of(context).colorScheme.error),
                  title: Text(
                    'Cancel Match',
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  onTap: () => ref.read(sportsRepositoryProvider).updateMatchStatus(
                        communityId: effectiveCommunityId,
                        matchId: matchId,
                        status: 'cancelled',
                      ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class ParticipantListScreen extends ConsumerWidget {
  const ParticipantListScreen({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final members = ref.watch(communityMembersProvider).valueOrNull ?? const [];
    if (communityId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final matchAsync = ref.watch(
      matchByIdProvider((communityId: communityId, itemId: matchId)),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Match Participants')),
      body: AsyncValueWidget<MatchEvent?>(
        value: matchAsync,
        data: (match) {
          if (match == null) return const SizedBox.shrink();
          final isOrganizer = match.organizerId == uid;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Players (${match.participants.length})',
                  style: Theme.of(context).textTheme.titleMedium),
              ...match.participants.map((pid) {
                final m = members.where((x) => x.userId == pid).firstOrNull;
                final present = match.attendance[pid] ?? false;
                return CheckboxListTile(
                  value: present,
                  title: Text(m?.displayName ?? pid),
                  subtitle: Text(m != null ? '@${m.username}' : 'Player'),
                  onChanged: isOrganizer
                      ? (v) => ref.read(sportsRepositoryProvider).markAttendance(
                            communityId: communityId,
                            matchId: matchId,
                            userId: pid,
                            present: v ?? false,
                          )
                      : null,
                );
              }),
              if (match.substitutes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Substitutes (${match.substitutes.length})',
                    style: Theme.of(context).textTheme.titleMedium),
                ...match.substitutes.map((sid) {
                  final m = members.where((x) => x.userId == sid).firstOrNull;
                  return ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(m?.displayName ?? sid),
                    subtitle: const Text('Substitute'),
                  );
                }),
              ],
            ],
          );
        },
      ),
    );
  }
}
