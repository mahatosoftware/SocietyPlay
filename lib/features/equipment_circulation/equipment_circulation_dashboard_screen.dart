import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/equipment_circulation_models.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/data/services/equipment_circulation_engine.dart';
import 'package:societyplay/features/equipment_circulation/circulation_ui_helpers.dart';

class EquipmentCirculationHubScreen extends ConsumerStatefulWidget {
  const EquipmentCirculationHubScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<EquipmentCirculationHubScreen> createState() =>
      _EquipmentCirculationHubScreenState();
}

class _EquipmentCirculationHubScreenState
    extends ConsumerState<EquipmentCirculationHubScreen> {
  String _searchQuery = '';
  String? _selectedCategoryId;
  TrackedEquipmentStatus? _selectedStatus;
  EquipmentCondition? _selectedCondition;
  bool _showRetiredOnly = false;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentCommunityRoleProvider);
    final isSecurity = RolePermissions.canOperateSecurityDesk(role);
    final isAdmin = RolePermissions.canManageEquipment(role);
    final itemsAsync = ref.watch(trackedEquipmentItemsProvider);
    final categories =
        ref.watch(equipmentCategoriesProvider).valueOrNull ?? const [];
    final uid = ref.watch(authStateProvider).valueOrNull?.uid ?? '';
    final communityId = ref.watch(activeCommunityIdProvider) ?? '';
    final retirementRequests =
        ref.watch(equipmentRetirementRequestsProvider).valueOrNull ?? const [];

    final tabs = <Tab>[
      const Tab(text: 'My Custody'),
      if (isSecurity) const Tab(text: 'Security Desk'),
      const Tab(text: 'Inventory'),
    ];

    final safeInitial = widget.initialTabIndex.clamp(0, tabs.length - 1);

    return DefaultTabController(
      length: tabs.length,
      initialIndex: safeInitial,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Equipment Circulation'),
          actions: [
            IconButton(
              tooltip: 'Scan QR Code',
              icon: const Icon(Icons.qr_code_scanner_rounded),
              onPressed: () => context.push('/circulation/scan'),
            ),
            IconButton(
              tooltip: 'Playing Sessions',
              icon: const Icon(Icons.sports_tennis_rounded),
              onPressed: () => context.push('/circulation/sessions'),
            ),
            if (isAdmin)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (v) {
                  switch (v) {
                    case 'register':
                      context.push('/circulation/register');
                    case 'categories':
                      context.push('/circulation/categories');
                    case 'reports':
                      context.push('/circulation/reports');
                    case 'qr_labels':
                      context.push('/circulation/qr-labels');
                    case 'handover':
                      context.push('/circulation/handover');
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'register',
                    child: Text('Register Equipment Item'),
                  ),
                  PopupMenuItem(
                    value: 'categories',
                    child: Text('Manage Categories'),
                  ),
                  PopupMenuItem(
                    value: 'reports',
                    child: Text('Inventory Reports & CSV'),
                  ),
                  PopupMenuItem(
                    value: 'qr_labels',
                    child: Text('Print All QR Labels'),
                  ),
                  PopupMenuItem(
                    value: 'handover',
                    child: Text('Security Shift Handover'),
                  ),
                ],
              ),
          ],
          bottom: TabBar(tabs: tabs),
        ),
        floatingActionButton: isAdmin
            ? FloatingActionButton.extended(
                onPressed: () => context.push('/circulation/register'),
                icon: const Icon(Icons.add),
                label: const Text('Register Item'),
              )
            : FloatingActionButton.extended(
                onPressed: () => context.push('/circulation/scan'),
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Scan QR'),
              ),
        body: AsyncValueWidget<List<TrackedEquipmentItem>>(
          value: itemsAsync,
          onRetry: () => ref.invalidate(trackedEquipmentItemsProvider),
          data: (items) {
            return TabBarView(
              children: [
                _MyCustodyTab(
                  items: items,
                  uid: uid,
                  communityId: communityId,
                ),
                if (isSecurity)
                  _SecurityDeskTab(
                    items: items,
                    retirementRequests: retirementRequests,
                    communityId: communityId,
                  ),
                _InventoryDashboardTab(
                  items: items,
                  categories: categories,
                  isAdmin: isAdmin,
                  searchQuery: _searchQuery,
                  selectedCategoryId: _selectedCategoryId,
                  selectedStatus: _selectedStatus,
                  selectedCondition: _selectedCondition,
                  showRetiredOnly: _showRetiredOnly,
                  onSearchChanged: (v) => setState(() => _searchQuery = v),
                  onCategoryChanged: (v) =>
                      setState(() => _selectedCategoryId = v),
                  onStatusChanged: (v) => setState(() => _selectedStatus = v),
                  onConditionChanged: (v) =>
                      setState(() => _selectedCondition = v),
                  onShowRetiredChanged: (v) =>
                      setState(() => _showRetiredOnly = v),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MyCustodyTab extends ConsumerWidget {
  const _MyCustodyTab({
    required this.items,
    required this.uid,
    required this.communityId,
  });

  final List<TrackedEquipmentItem> items;
  final String uid;
  final String communityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final inMyCustody = items
        .where((i) => !i.isRetired && i.currentCustodianId == uid)
        .toList();
    final incomingTransfers = items
        .where(
          (i) =>
              i.status == TrackedEquipmentStatus.pendingTransfer &&
              i.pendingTransferToUserId == uid,
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (incomingTransfers.isNotEmpty) ...[
          SectionHeader(
            title: 'Incoming Custody Transfers (${incomingTransfers.length})',
            icon: Icons.swap_horiz_rounded,
            color: palette.orangeText,
            backgroundColor: palette.orangePastel,
          ),
          const SizedBox(height: 10),
          ...incomingTransfers.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                backgroundColor: palette.orangePastel.withValues(alpha: 0.4),
                borderColor: palette.orange,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.itemNumber} • ${item.name}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'From: ${item.currentCustodianName ?? "Current Custodian"}',
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              try {
                                await ref
                                    .read(
                                        equipmentCirculationRepositoryProvider)
                                    .rejectCustodyTransfer(
                                      societyId: communityId,
                                      itemId: item.id,
                                    );
                                if (context.mounted) {
                                  showCirculationMessage(
                                    context,
                                    'Transfer rejected. Previous custodian remains responsible.',
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  showCirculationMessage(
                                    context,
                                    e.toString(),
                                    isError: true,
                                  );
                                }
                              }
                            },
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () async {
                              try {
                                await ref
                                    .read(
                                        equipmentCirculationRepositoryProvider)
                                    .acceptCustodyTransfer(
                                      societyId: communityId,
                                      itemId: item.id,
                                    );
                                if (context.mounted) {
                                  showCirculationMessage(
                                    context,
                                    'Custody accepted. You are now responsible for ${item.itemNumber}.',
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  showCirculationMessage(
                                    context,
                                    e.toString(),
                                    isError: true,
                                  );
                                }
                              }
                            },
                            child: const Text('Accept Handover'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        SectionHeader(
          title: 'Currently in My Custody (${inMyCustody.length})',
          icon: Icons.assignment_ind_rounded,
          color: palette.blueText,
          backgroundColor: palette.bluePastel,
        ),
        const SizedBox(height: 10),
        if (inMyCustody.isEmpty)
          SoftCard(
            child: Column(
              children: [
                const Text(
                  'No equipment currently in your custody.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Collect equipment from the security desk or accept a custody transfer from another resident.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          ...inMyCustody.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TrackedEquipmentItemCard(
                item: item,
                onTap: () => context.push('/circulation/item/${item.id}'),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.push('/circulation/sessions'),
                icon: const Icon(Icons.sports_tennis_rounded),
                label: const Text('Playing Sessions'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.push('/circulation/scan'),
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Scan Item QR'),
              ),
            ),
          ],
        ),
      ],
    );
  }

}

class _SecurityDeskTab extends ConsumerWidget {
  const _SecurityDeskTab({
    required this.items,
    required this.retirementRequests,
    required this.communityId,
  });

  final List<TrackedEquipmentItem> items;
  final List<EquipmentRetirementRequest> retirementRequests;
  final String communityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final members =
        ref.watch(communityMembersProvider).valueOrNull ?? const [];
    final now = DateTime.now();
    final available = items
        .where((i) => i.status == TrackedEquipmentStatus.available)
        .toList();
    final issued = items
        .where(
          (i) =>
              i.status == TrackedEquipmentStatus.issued ||
              i.status == TrackedEquipmentStatus.inUse ||
              i.status == TrackedEquipmentStatus.keptOvernight,
        )
        .toList();
    final pendingReturns = items
        .where((i) => i.returnRequestedBy != null && !i.isRetired)
        .toList();
    final pendingTransfers = items
        .where((i) => i.status == TrackedEquipmentStatus.pendingTransfer)
        .toList();
    final overdue = items
        .where((i) => EquipmentCirculationEngine.isItemOverdue(i, now: now))
        .toList();
    final damagedOrMaint = items
        .where(
          (i) =>
              i.status == TrackedEquipmentStatus.maintenance ||
              (!i.isRetired && i.condition != EquipmentCondition.good),
        )
        .toList();
    final pendingRetirements =
        retirementRequests.where((r) => r.isPending).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => context.push('/circulation/scan'),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('Scan & Issue / Return'),
            ),
            if (available.isNotEmpty)
              FilledButton.tonalIcon(
                onPressed: () => _showBatchIssueDialog(
                  context,
                  ref,
                  communityId,
                  available,
                  members,
                ),
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: const Text('Batch Issue'),
              ),
            OutlinedButton.icon(
              onPressed: () => context.push('/circulation/handover'),
              icon: const Icon(Icons.assignment_turned_in_outlined),
              label: const Text('Shift Handover'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (overdue.isNotEmpty) ...[
          SectionHeader(
            title: 'Overdue Returns (${overdue.length})',
            icon: Icons.warning_amber_rounded,
            color: palette.dangerText,
            backgroundColor: palette.dangerPastel,
          ),
          const SizedBox(height: 8),
          ...overdue.map(
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TrackedEquipmentItemCard(
                item: i,
                onTap: () => context.push('/circulation/item/${i.id}'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (pendingReturns.isNotEmpty) ...[
          SectionHeader(
            title: 'Pending Return Requests (${pendingReturns.length})',
            icon: Icons.assignment_return_rounded,
            color: palette.blueText,
            backgroundColor: palette.bluePastel,
          ),
          const SizedBox(height: 8),
          ...pendingReturns.map(
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TrackedEquipmentItemCard(
                item: i,
                onTap: () => context.push('/circulation/item/${i.id}'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (pendingTransfers.isNotEmpty) ...[
          SectionHeader(
            title: 'Pending Transfers (${pendingTransfers.length})',
            icon: Icons.swap_horiz_rounded,
            color: palette.orangeText,
            backgroundColor: palette.orangePastel,
          ),
          const SizedBox(height: 8),
          ...pendingTransfers.map(
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TrackedEquipmentItemCard(
                item: i,
                onTap: () => context.push('/circulation/item/${i.id}'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        SectionHeader(
          title: 'Available at Security Desk (${available.length})',
          icon: Icons.check_circle_outline_rounded,
          color: palette.greenText,
          backgroundColor: palette.greenPastel,
        ),
        const SizedBox(height: 8),
        if (available.isEmpty)
          const SoftCard(child: Text('No items currently at security desk.'))
        else
          ...available.map(
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TrackedEquipmentItemCard(
                item: i,
                onTap: () => context.push('/circulation/item/${i.id}'),
              ),
            ),
          ),
        const SizedBox(height: 12),
        SectionHeader(
          title: 'Issued to Residents (${issued.length})',
          icon: Icons.people_outline_rounded,
          color: palette.blueText,
          backgroundColor: palette.bluePastel,
        ),
        const SizedBox(height: 8),
        if (issued.isEmpty)
          const SoftCard(child: Text('No items currently issued.'))
        else
          ...issued.map(
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TrackedEquipmentItemCard(
                item: i,
                onTap: () => context.push('/circulation/item/${i.id}'),
              ),
            ),
          ),
        if (damagedOrMaint.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionHeader(
            title: 'Damaged / Maintenance (${damagedOrMaint.length})',
            icon: Icons.build_outlined,
            color: palette.orangeText,
            backgroundColor: palette.orangePastel,
          ),
          const SizedBox(height: 8),
          ...damagedOrMaint.map(
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TrackedEquipmentItemCard(
                item: i,
                onTap: () => context.push('/circulation/item/${i.id}'),
              ),
            ),
          ),
        ],
        if (pendingRetirements.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionHeader(
            title: 'Retirement Requests (${pendingRetirements.length})',
            icon: Icons.delete_sweep_outlined,
            color: palette.dangerText,
            backgroundColor: palette.dangerPastel,
          ),
          const SizedBox(height: 8),
          ...pendingRetirements.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                onTap: () => context.push('/circulation/item/${r.itemId}'),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${r.itemNumber} • ${r.itemName}'),
                  subtitle: Text(
                    'Reason: ${r.reason} • Requested by ${r.requestedByName}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _showBatchIssueDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    List<TrackedEquipmentItem> availableItems,
    List members,
  ) async {
    final activeMembers = members
        .where(
          (m) =>
              m.membershipStatus == 'active' &&
              m.role != CommunityRole.guest.value,
        )
        .toList();
    if (activeMembers.isEmpty) {
      showCirculationMessage(
        context,
        'No eligible residents found.',
        isError: true,
      );
      return;
    }

    var selectedMember = activeMembers.first;
    final selectedItemIds = <String>{};
    var filterQuery = '';
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final visibleItems = availableItems.where((i) {
            if (filterQuery.trim().isEmpty) return true;
            final q = filterQuery.trim().toLowerCase();
            return i.itemNumber.toLowerCase().contains(q) ||
                i.name.toLowerCase().contains(q) ||
                i.categoryName.toLowerCase().contains(q);
          }).toList();

          return AlertDialog(
            title: Text('Batch Issue (${selectedItemIds.length} selected)'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField(
                      initialValue: selectedMember,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Receiving Resident',
                      ),
                      items: activeMembers
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                '${m.displayName} (@${m.username})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => selectedMember = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Filter by cricket, chess, football...',
                      ),
                      onChanged: (v) => setState(() => filterQuery = v),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: visibleItems.length,
                        itemBuilder: (_, idx) {
                          final item = visibleItems[idx];
                          final checked = selectedItemIds.contains(item.id);
                          return CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: checked,
                            title: Text('${item.itemNumber} • ${item.name}'),
                            subtitle: Text(
                              item.isGroupRestricted
                                  ? '${item.categoryName} • Group: ${item.allowedGroupName}'
                                  : item.categoryName,
                            ),
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  selectedItemIds.add(item.id);
                                } else {
                                  selectedItemIds.remove(item.id);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: selectedItemIds.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: Text('Issue (${selectedItemIds.length})'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && selectedItemIds.isNotEmpty) {
      try {
        await ref
            .read(equipmentCirculationRepositoryProvider)
            .issueEquipmentBatch(
              societyId: communityId,
              itemIds: selectedItemIds.toList(),
              residentId: selectedMember.userId as String,
              residentName: selectedMember.displayName as String,
              notes: notesCtrl.text,
            );
        if (context.mounted) {
          showCirculationMessage(
            context,
            'Issued ${selectedItemIds.length} items to ${selectedMember.displayName}.',
          );
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }
}

class _InventoryDashboardTab extends StatelessWidget {
  const _InventoryDashboardTab({
    required this.items,
    required this.categories,
    required this.isAdmin,
    required this.searchQuery,
    required this.selectedCategoryId,
    required this.selectedStatus,
    required this.selectedCondition,
    required this.showRetiredOnly,
    required this.onSearchChanged,
    required this.onCategoryChanged,
    required this.onStatusChanged,
    required this.onConditionChanged,
    required this.onShowRetiredChanged,
  });

  final List<TrackedEquipmentItem> items;
  final List<EquipmentCategory> categories;
  final bool isAdmin;
  final String searchQuery;
  final String? selectedCategoryId;
  final TrackedEquipmentStatus? selectedStatus;
  final EquipmentCondition? selectedCondition;
  final bool showRetiredOnly;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<TrackedEquipmentStatus?> onStatusChanged;
  final ValueChanged<EquipmentCondition?> onConditionChanged;
  final ValueChanged<bool> onShowRetiredChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final categoryScopedItems = selectedCategoryId == null
        ? items
        : items.where((i) => i.categoryId == selectedCategoryId).toList();
    final metrics =
        EquipmentCirculationEngine.computeMetrics(categoryScopedItems);

    final filtered = items.where((item) {
      if (showRetiredOnly && !item.isRetired) return false;
      if (!showRetiredOnly &&
          selectedStatus == null &&
          item.isRetired) {
        return false;
      }
      if (selectedCategoryId != null &&
          item.categoryId != selectedCategoryId) {
        return false;
      }
      if (selectedStatus != null && item.status != selectedStatus) {
        return false;
      }
      if (selectedCondition != null && item.condition != selectedCondition) {
        return false;
      }
      if (searchQuery.trim().isNotEmpty) {
        final q = searchQuery.trim().toLowerCase();
        final matches = item.itemNumber.toLowerCase().contains(q) ||
            item.name.toLowerCase().contains(q) ||
            item.qrCodeValue.toLowerCase().contains(q) ||
            (item.currentCustodianName ?? '').toLowerCase().contains(q);
        if (!matches) return false;
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (categories.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(
                    'All (${items.where((i) => showRetiredOnly ? i.isRetired : !i.isRetired).length})',
                  ),
                  selected: selectedCategoryId == null,
                  onSelected: (_) => onCategoryChanged(null),
                ),
                ...categories.map((cat) {
                  final count = items
                      .where(
                        (i) =>
                            i.categoryId == cat.id &&
                            (showRetiredOnly ? i.isRetired : !i.isRetired),
                      )
                      .length;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text('${cat.name} ($count)'),
                      selected: selectedCategoryId == cat.id,
                      onSelected: (_) => onCategoryChanged(
                        selectedCategoryId == cat.id ? null : cat.id,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.3,
          children: [
            _MetricCard(
              label: 'Active / Total',
              value: '${metrics.activeCount} / ${metrics.totalPurchased}',
              color: palette.tealText,
              bg: palette.tealPastel,
            ),
            _MetricCard(
              label: 'Available at Security',
              value: '${metrics.availableCount}',
              color: palette.greenText,
              bg: palette.greenPastel,
            ),
            _MetricCard(
              label: 'Issued / In Use',
              value: '${metrics.issuedCount + metrics.inUseCount}',
              color: palette.blueText,
              bg: palette.bluePastel,
            ),
            _MetricCard(
              label: 'Kept Overnight',
              value: '${metrics.keptOvernightCount}',
              color: palette.purpleText,
              bg: palette.purplePastel,
            ),
            _MetricCard(
              label: 'Overdue Returns',
              value: '${metrics.overdueCount}',
              color: palette.dangerText,
              bg: palette.dangerPastel,
            ),
            _MetricCard(
              label: 'Pending Transfers',
              value: '${metrics.pendingTransferCount}',
              color: palette.orangeText,
              bg: palette.orangePastel,
            ),
            _MetricCard(
              label: 'Maintenance / Missing',
              value: '${metrics.maintenanceCount} / ${metrics.missingCount}',
              color: palette.orangeText,
              bg: palette.orangePastel,
            ),
            _MetricCard(
              label: 'Retired / Discarded',
              value: '${metrics.retiredCount}',
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              bg: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search by item #, name, resident, or QR...',
          ),
          onChanged: onSearchChanged,
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilterChip(
                label: const Text('Active'),
                selected: !showRetiredOnly,
                onSelected: (_) => onShowRetiredChanged(false),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text('Retired (${metrics.retiredCount})'),
                selected: showRetiredOnly,
                onSelected: (_) => onShowRetiredChanged(true),
              ),
              const SizedBox(width: 8),
              DropdownButton<String?>(
                value: selectedCategoryId,
                hint: const Text('Category'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All Categories')),
                  ...categories.map(
                    (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ),
                ],
                onChanged: onCategoryChanged,
              ),
              const SizedBox(width: 8),
              DropdownButton<TrackedEquipmentStatus?>(
                value: selectedStatus,
                hint: const Text('Status'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All Statuses')),
                  ...TrackedEquipmentStatus.values.map(
                    (s) => DropdownMenuItem(value: s, child: Text(s.label)),
                  ),
                ],
                onChanged: onStatusChanged,
              ),
              const SizedBox(width: 8),
              DropdownButton<EquipmentCondition?>(
                value: selectedCondition,
                hint: const Text('Condition'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All Conditions')),
                  ...EquipmentCondition.values.map(
                    (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                  ),
                ],
                onChanged: onConditionChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (isAdmin) ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/circulation/categories'),
                  icon: const Icon(Icons.category_outlined),
                  label: const Text('Categories'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/circulation/reports'),
                  icon: const Icon(Icons.assessment_outlined),
                  label: const Text('Reports & CSV'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (filtered.isEmpty)
          const SoftCard(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No equipment items match the current filters.'),
            ),
          )
        else
          ...filtered.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TrackedEquipmentItemCard(
                item: item,
                onTap: () => context.push('/circulation/item/${item.id}'),
              ),
            ),
          ),
      ],
    );
  }

}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  final String label;
  final String value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
