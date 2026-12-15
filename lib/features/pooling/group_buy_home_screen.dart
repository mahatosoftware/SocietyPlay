import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/utils/validators.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/features/society/community_discovery_screens.dart';

enum GroupBuyCategory {
  cricket('cricket', 'Cricket Gear', Icons.sports_cricket_rounded),
  football('football', 'Football Gear', Icons.sports_soccer_rounded),
  badminton('badminton', 'Badminton & Tennis', Icons.sports_tennis_rounded),
  basketball(
      'basketball', 'Basketball & Volleyball', Icons.sports_basketball_rounded),
  indoorGames('indoor_games', 'Indoor Games & Chess', Icons.extension_rounded),
  fitness('fitness', 'Fitness & Running', Icons.fitness_center_rounded),
  jerseys('jerseys', 'Jerseys & Kits', Icons.checkroom_rounded),
  otherSports(
      'sports_gear', 'Other Sports Gear', Icons.sports_handball_rounded);

  const GroupBuyCategory(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;

  static GroupBuyCategory fromId(String? id) {
    return GroupBuyCategory.values.firstWhere(
      (c) => c.id == id,
      orElse: () => GroupBuyCategory.otherSports,
    );
  }
}

class PurchaseListScreen extends ConsumerStatefulWidget {
  const PurchaseListScreen({super.key});

  @override
  ConsumerState<PurchaseListScreen> createState() => _PurchaseListScreenState();
}

class _PurchaseListScreenState extends ConsumerState<PurchaseListScreen> {
  final _searchCtrl = TextEditingController();
  GroupBuyCategory? _category;
  String _tab = 'active'; // active | mine | completed

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final community = ref.watch(activeCommunityProvider).valueOrNull;
    final role = ref.watch(currentCommunityRoleProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final purchasesAsync = ref.watch(purchasesProvider);
    final playGroups = ref.watch(playGroupsProvider).valueOrNull ?? const [];
    final groupNames = {for (final g in playGroups) g.groupId: g.groupName};
    final canCreate = community != null &&
        RolePermissions.canCreatePurchase(
          role,
          membersCanCreatePurchases:
              community.settings.membersCanCreatePurchases,
        );

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => showCommunitySwitcherSheet(context, ref),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text('Group Buy'),
              Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.inventory_2_outlined),
            tooltip: 'Shared Equipment',
            onPressed: () => context.push('/equipment'),
          ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => _showCreateGroupBuySheet(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Start Group Buy'),
            )
          : null,
      body: AsyncValueWidget<List<GroupPurchase>>(
        value: purchasesAsync,
        onRetry: () => ref.invalidate(purchasesProvider),
        data: (campaigns) {
          final q = _searchCtrl.text.trim().toLowerCase();
          final filtered = campaigns.where((c) {
            final isTerminal = c.status == 'completed' ||
                c.status == 'closed' ||
                c.status == 'cancelled';
            if (_tab == 'active' && isTerminal) return false;
            if (_tab == 'completed' && !isTerminal) return false;
            if (_tab == 'mine' && c.createdBy != uid && !c.participants.contains(uid)) {
              return false;
            }
            if (_category != null && c.category != _category!.id) return false;
            if (q.isNotEmpty) {
              return c.title.toLowerCase().contains(q) ||
                  c.description.toLowerCase().contains(q) ||
                  c.purchaseId.toLowerCase().contains(q);
            }
            return true;
          }).toList();

          return ListView(
            padding: EdgeInsets.fromLTRB(16, 12, 16, canCreate ? 88 : 24),
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search cricket gear, kits, water purifiers...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'active', label: Text('Active')),
                  ButtonSegment(value: 'mine', label: Text('My Requests')),
                  ButtonSegment(value: 'completed', label: Text('Completed')),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('All Categories'),
                      selected: _category == null,
                      onSelected: (_) => setState(() => _category = null),
                    ),
                    const SizedBox(width: 8),
                    for (final cat in GroupBuyCategory.values) ...[
                      FilterChip(
                        avatar: Icon(cat.icon, size: 16),
                        label: Text(cat.label),
                        selected: _category == cat,
                        onSelected: (_) => setState(
                          () => _category = _category == cat ? null : cat,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SoftCard(
                backgroundColor: context.palette.tealPastel,
                borderColor: context.palette.teal.withValues(alpha: 0.28),
                padding: const EdgeInsets.all(12),
                elevated: false,
                child: Row(
                  children: [
                    TintedIconBadge(
                      icon: Icons.info_outline_rounded,
                      color: context.palette.tealText,
                      backgroundColor:
                          context.palette.teal.withValues(alpha: 0.16),
                      size: 36,
                      iconSize: 18,
                      circular: true,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'SocietyPlay tracks group buy demand, vendor bids, and contributions only — it does not hold user funds.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: context.palette.tealText,
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (filtered.isEmpty)
                EmptyStateWidget(
                  icon: Icons.gavel_rounded,
                  secondaryIcon: Icons.savings_rounded,
                  accentColor: context.palette.orange,
                  title: 'No Group Buys',
                  subtitle:
                      'Start a collective request and let vendors compete with bulk quotes.',
                  actionLabel: canCreate ? 'Start Group Buy' : null,
                  onAction: canCreate
                      ? () => _showCreateGroupBuySheet(context, ref)
                      : null,
                )
              else
                ...filtered.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _GroupBuyCard(
                      campaign: c,
                      scopeLabel: c.groupId.isEmpty
                          ? 'Entire Community'
                          : 'Play Group: ${groupNames[c.groupId] ?? 'Group'}',
                      isJoined: uid != null && c.participants.contains(uid),
                      onTap: () => context.push('/pooling/${c.purchaseId}'),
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

class _GroupBuyCard extends StatelessWidget {
  const _GroupBuyCard({
    required this.campaign,
    required this.scopeLabel,
    required this.isJoined,
    required this.onTap,
  });

  final GroupPurchase campaign;
  final String scopeLabel;
  final bool isJoined;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cat = GroupBuyCategory.fromId(campaign.category);
    final pending =
        (campaign.targetAmount - campaign.collectedAmount).clamp(0.0, 1e9);
    final palette = context.palette;
    final tone = AppTheme.toneForCategory(context, cat.id);
    final isCancelled = campaign.status == 'cancelled';
    final isClosed =
        campaign.status == 'completed' || campaign.status == 'closed';
    final statusColor = isCancelled
        ? palette.danger
        : (isClosed ? Theme.of(context).colorScheme.outline : palette.green);
    final statusBg = isCancelled
        ? palette.dangerPastel
        : (isClosed
            ? Theme.of(context).colorScheme.surfaceContainerHigh
            : palette.greenPastel);
    final statusFg = isCancelled
        ? palette.dangerText
        : (isClosed
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : palette.greenText);

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TintedIconBadge(
                icon: cat.icon,
                color: tone.foreground,
                backgroundColor: tone.pastel,
                size: 46,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${cat.label} • #${campaign.purchaseId}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: tone.foreground,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    Text(
                      campaign.title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              StatusChip(
                label: campaign.status.toUpperCase(),
                color: statusColor,
                backgroundColor: statusBg,
                textColor: statusFg,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusChip(
                label: scopeLabel,
                color: palette.teal,
                backgroundColor: palette.tealPastel,
                textColor: palette.tealText,
              ),
              StatusChip(
                label: '${campaign.participants.length} joined',
                color: palette.blue,
                backgroundColor: palette.bluePastel,
                textColor: palette.blueText,
              ),
              StatusChip(
                label: campaign.selectedQuotationPrice != null
                    ? 'Winning Bid: ₹${campaign.selectedQuotationPrice!.toStringAsFixed(0)}'
                    : 'Target: ₹${campaign.targetAmount.toStringAsFixed(0)}',
                color: palette.orange,
                backgroundColor: palette.orangePastel,
                textColor: palette.orangeText,
              ),
              if (campaign.deadline != null)
                StatusChip(
                  label: 'Ends ${DateFormat('dd MMM').format(campaign.deadline!)}',
                  color: palette.purple,
                  backgroundColor: palette.purplePastel,
                  textColor: palette.purpleText,
                ),
              if (isJoined)
                StatusChip(
                  label: 'Joined',
                  icon: Icons.check_circle_rounded,
                  color: palette.green,
                  backgroundColor: palette.greenPastel,
                  textColor: palette.greenText,
                ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: campaign.progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(6),
            color: palette.green,
            backgroundColor: palette.greenPastel,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Collected ₹${campaign.collectedAmount.toStringAsFixed(0)}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.greenText,
                ),
              ),
              Text(
                'Pending ₹${pending.toStringAsFixed(0)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.orangeText,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showCreateGroupBuySheet(
  BuildContext context,
  WidgetRef ref, {
  String? initialGroupId,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _CreateGroupBuySheet(initialGroupId: initialGroupId),
  );
}

class _CreateGroupBuySheet extends ConsumerStatefulWidget {
  const _CreateGroupBuySheet({this.initialGroupId});

  final String? initialGroupId;

  @override
  ConsumerState<_CreateGroupBuySheet> createState() =>
      _CreateGroupBuySheetState();
}

class _CreateGroupBuySheetState extends ConsumerState<_CreateGroupBuySheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  GroupBuyCategory _category = GroupBuyCategory.cricket;
  late String _selectedGroupId; // '' = Entire Community
  String _mode = 'equalSplit';
  DateTime _deadline = DateTime.now().add(const Duration(days: 7));
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.initialGroupId ?? '';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final communityId = ref.read(activeCommunityIdProvider);
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (communityId == null || uid == null) return;

    setState(() => _loading = true);
    try {
      await ref.read(poolingEquipmentRepositoryProvider).createPurchase(
            communityId: communityId,
            groupId: _selectedGroupId,
            category: _category.id,
            title: _titleCtrl.text,
            description: _descCtrl.text,
            createdBy: uid,
            targetAmount: double.parse(_amountCtrl.text.trim()),
            contributionMode: _mode,
            deadline: _deadline,
          );
      if (mounted) Navigator.pop(context);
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

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Start a Group Buy',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue:
                    eligibleGroups.any((g) => g.groupId == _selectedGroupId)
                        ? _selectedGroupId
                        : '',
                decoration: const InputDecoration(
                  labelText: 'Restrict To (Community or Play Group)',
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Entire Community'),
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
              const SizedBox(height: 12),
              DropdownButtonFormField<GroupBuyCategory>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: GroupBuyCategory.values
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Item / Campaign Title',
                ),
                validator: (v) =>
                    Validators.requiredText(v, 'Title', minLength: 3),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Estimated Target / Market Total (₹)',
                ),
                validator: (v) => Validators.positiveNumber(v, 'amount'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _mode,
                decoration:
                    const InputDecoration(labelText: 'Contribution Mode'),
                items: const [
                  DropdownMenuItem(
                      value: 'equalSplit', child: Text('Equal Split')),
                  DropdownMenuItem(
                      value: 'customContribution',
                      child: Text('Custom Contribution')),
                  DropdownMenuItem(
                      value: 'voluntaryContribution',
                      child: Text('Voluntary Contribution')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _mode = v);
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Bidding / Pool Deadline: ${DateFormat('dd MMM yyyy').format(_deadline)}',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _deadline,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 180)),
                  );
                  if (picked != null && mounted) {
                    setState(() => _deadline = picked);
                  }
                },
              ),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Specifications & Description',
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: const Text('Launch Group Buy'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CreateGroupPurchaseScreen extends ConsumerWidget {
  const CreateGroupPurchaseScreen({super.key, this.initialGroupId});

  final String? initialGroupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Start a Group Buy')),
      body: SingleChildScrollView(
        child: _CreateGroupBuySheet(initialGroupId: initialGroupId),
      ),
    );
  }
}
