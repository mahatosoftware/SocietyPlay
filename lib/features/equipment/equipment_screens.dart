import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/utils/validators.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/data/services/equipment_analytics_engine.dart';
import 'package:societyplay/data/services/equipment_availability_engine.dart';

String _formatLocalDateTime(DateTime dt) =>
    DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());

String _formatLocalTime(DateTime dt) =>
    DateFormat('hh:mm a').format(dt.toLocal());

class EquipmentListScreen extends ConsumerWidget {
  const EquipmentListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipAsync = ref.watch(equipmentListProvider);
    final allTxs =
        ref.watch(communityEquipmentTransactionsProvider).valueOrNull ??
            const <EquipmentTransaction>[];
    final role = ref.watch(currentCommunityRoleProvider);
    final canAdd = RolePermissions.canManageEquipment(role);

    return Scaffold(
      appBar: AppBar(
        title: const Text('GearHub'),
        actions: [
          IconButton(
            tooltip: 'GearTrack (Custody)',
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: () => context.push('/circulation'),
          ),
          IconButton(
            tooltip: 'My GearHub',
            icon: const Icon(Icons.assignment_ind_outlined),
            onPressed: () => context.push('/equipment/my'),
          ),
          if (canAdd)
            IconButton(
              tooltip: 'GearHub Admin',
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: () => context.push('/equipment/admin'),
            ),
        ],
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/equipment/add'),
              icon: const Icon(Icons.add),
              label: const Text('Add Equipment'),
            )
          : null,
      body: AsyncValueWidget<List<EquipmentItem>>(
        value: equipAsync,
        onRetry: () => ref.invalidate(equipmentListProvider),
        data: (list) {
          if (list.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.inventory_2_rounded,
              secondaryIcon: Icons.sports_cricket_rounded,
              accentColor: context.palette.teal,
              title: 'No Equipment Added',
              subtitle:
                  'Track shared bats, footballs, badminton rackets, and more.',
              actionLabel: canAdd ? 'Add Equipment' : null,
              onAction: canAdd ? () => context.push('/equipment/add') : null,
            );
          }
          final palette = context.palette;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              final item = list[i];
              final itemTxs = allTxs
                  .where((t) => t.equipmentId == item.equipmentId)
                  .toList();
              final currentAvail =
                  EquipmentAvailabilityEngine.currentAvailableQuantity(
                equipment: item,
                transactions: itemTxs,
              );
              final available = currentAvail > 0 && !item.isUnderMaintenance;
              return SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                onTap: () => context.push('/equipment/${item.equipmentId}'),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: TintedIconBadge(
                    icon: Icons.sports_handball_rounded,
                    color: palette.tealText,
                    backgroundColor: palette.tealPastel,
                  ),
                  title: Text(
                    item.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${item.category} • Available now: $currentAvail/${item.totalQuantity} • ${item.condition}',
                  ),
                  trailing: StatusChip(
                    label: item.isUnderMaintenance
                        ? 'MAINTENANCE'
                        : (available ? 'AVAILABLE' : 'IN USE'),
                    color: available ? palette.green : palette.orange,
                    backgroundColor:
                        available ? palette.greenPastel : palette.orangePastel,
                    textColor:
                        available ? palette.greenText : palette.orangeText,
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

class AddEquipmentScreen extends ConsumerStatefulWidget {
  const AddEquipmentScreen({super.key});

  @override
  ConsumerState<AddEquipmentScreen> createState() => _AddEquipmentScreenState();
}

class _AddEquipmentScreenState extends ConsumerState<AddEquipmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _graceCtrl = TextEditingController(text: '30');
  String _category = AppConstants.equipmentCategories.first;
  String _ownership = 'society';
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _qtyCtrl.dispose();
    _graceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final communityId = ref.read(activeCommunityIdProvider);
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (communityId == null || uid == null) return;

    setState(() => _loading = true);
    try {
      await ref.read(poolingEquipmentRepositoryProvider).addEquipment(
            communityId: communityId,
            name: _nameCtrl.text,
            category: _category,
            description: _descCtrl.text,
            quantity: int.tryParse(_qtyCtrl.text) ?? 1,
            ownershipType: _ownership,
            collectionGraceMinutes: int.tryParse(_graceCtrl.text) ?? 30,
            createdBy: uid,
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
      appBar: AppBar(title: const Text('Add Equipment')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Equipment Name (e.g. English Willow Bat)',
                ),
                validator: (v) => Validators.requiredText(v, 'Name'),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: AppConstants.equipmentCategories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Total Quantity'),
                validator: (v) => Validators.positiveNumber(v, 'quantity'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _graceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Collection Grace Period (minutes)',
                ),
                validator: (v) =>
                    Validators.positiveNumber(v, 'collection grace period'),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _ownership,
                decoration: const InputDecoration(labelText: 'Ownership'),
                items: const [
                  DropdownMenuItem(value: 'society', child: Text('Society')),
                  DropdownMenuItem(value: 'group', child: Text('Play Group')),
                  DropdownMenuItem(
                      value: 'sharedPurchase', child: Text('Shared Purchase')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _ownership = v);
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
                child: const Text('Save Equipment'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EquipmentDetailsScreen extends ConsumerWidget {
  const EquipmentDetailsScreen({super.key, required this.equipmentId});

  final String equipmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final role = ref.watch(currentCommunityRoleProvider);
    if (communityId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final key = (communityId: communityId, itemId: equipmentId);
    final itemAsync = ref.watch(equipmentByIdProvider(key));
    final txAsync = ref.watch(equipmentTransactionsProvider(key));
    final members =
        ref.watch(communityMembersProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Equipment Details')),
      body: AsyncValueWidget<EquipmentItem?>(
        value: itemAsync,
        data: (item) {
          if (item == null) {
            return const EmptyStateWidget(
              icon: Icons.inventory_2_outlined,
              title: 'Item Not Found',
              subtitle: 'Equipment item was not found.',
            );
          }

          final txs = txAsync.valueOrNull ?? const <EquipmentTransaction>[];
          final canBorrow = RolePermissions.canBorrowEquipment(role);
          final isStaff = RolePermissions.canManageEquipment(role);
          final currentAvailable =
              EquipmentAvailabilityEngine.currentAvailableQuantity(
            equipment: item,
            transactions: txs,
          );
          final addedByName = members
              .where((m) => m.userId == item.createdBy)
              .map((m) => m.displayName.trim())
              .firstWhere((n) => n.isNotEmpty, orElse: () => '');

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name,
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 6),
                      Text(
                        '${item.category} • Condition: ${item.condition} • Available now: $currentAvailable/${item.totalQuantity}',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Status: ${item.status.toUpperCase()} • Collection grace: ${item.collectionGraceMinutes} min',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (addedByName.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Added to inventory by: $addedByName',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (item.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(item.description),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (canBorrow && !item.isUnderMaintenance)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            context.push('/equipment/$equipmentId/reserve'),
                        icon: const Icon(Icons.event_available_outlined),
                        label: const Text('Reserve for Later'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: currentAvailable > 0
                            ? () =>
                                context.push('/equipment/$equipmentId/borrow')
                            : null,
                        icon: const Icon(Icons.flash_on_outlined),
                        label: const Text('Borrow Now'),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 20),
              Text(
                'Borrowing & Reservation History',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (txs.isEmpty)
                const Text('No borrowing or reservation history yet.')
              else
                ...txs.map(
                  (t) => _EquipmentTransactionTile(
                    tx: t,
                    equipmentName: item.name,
                    communityId: communityId,
                    currentUid: uid,
                    isStaff: isStaff,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class ReserveEquipmentScreen extends ConsumerStatefulWidget {
  const ReserveEquipmentScreen({super.key, required this.equipmentId});

  final String equipmentId;

  @override
  ConsumerState<ReserveEquipmentScreen> createState() =>
      _ReserveEquipmentScreenState();
}

class _ReserveEquipmentScreenState
    extends ConsumerState<ReserveEquipmentScreen> {
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 8, minute: 0);
  int _hours = 2;
  int _quantity = 1;
  final _notesCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  DateTime get _startAtLocal => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

  DateTime get _endAtLocal => _startAtLocal.add(Duration(hours: _hours));

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(now) ? now : _selectedDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _submit() async {
    final communityId = ref.read(activeCommunityIdProvider);
    if (communityId == null) return;
    setState(() => _loading = true);
    try {
      await ref.read(poolingEquipmentRepositoryProvider).reserveEquipment(
            communityId: communityId,
            equipmentId: widget.equipmentId,
            quantity: _quantity,
            startAt: _startAtLocal,
            duration: Duration(hours: _hours),
            notes: _notesCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reservation confirmed.')),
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
    final communityId = ref.watch(activeCommunityIdProvider);
    if (communityId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final key = (communityId: communityId, itemId: widget.equipmentId);
    final itemAsync = ref.watch(equipmentByIdProvider(key));
    final txAsync = ref.watch(equipmentTransactionsProvider(key));
    final members =
        ref.watch(communityMembersProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Reserve Equipment')),
      body: AsyncValueWidget<EquipmentItem?>(
        value: itemAsync,
        data: (item) {
          if (item == null) {
            return const EmptyStateWidget(
              icon: Icons.inventory_2_outlined,
              title: 'Equipment Not Found',
              subtitle: 'Unable to load equipment details.',
            );
          }

          final txs = txAsync.valueOrNull ?? const <EquipmentTransaction>[];
          final availability = EquipmentAvailabilityEngine.calculate(
            equipment: item,
            transactions: txs,
            requestedStartAt: _startAtLocal,
            requestedEndAt: _endAtLocal,
            requestedQuantity: _quantity,
          );
          final deadline = _startAtLocal
              .add(Duration(minutes: item.collectionGraceMinutes));

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(item.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(
                  'Start Date: ${DateFormat('EEE, dd MMM yyyy').format(_selectedDate)}',
                ),
                trailing: const Text('Change'),
                onTap: _pickDate,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.access_time_outlined),
                title: Text('Start Time: ${_selectedTime.format(context)}'),
                trailing: const Text('Change'),
                onTap: _pickTime,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: _hours,
                decoration: const InputDecoration(labelText: 'Duration'),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('1 Hour')),
                  DropdownMenuItem(value: 2, child: Text('2 Hours')),
                  DropdownMenuItem(value: 4, child: Text('4 Hours')),
                  DropdownMenuItem(value: 8, child: Text('8 Hours')),
                  DropdownMenuItem(value: 24, child: Text('1 Day')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _hours = v);
                },
              ),
              const SizedBox(height: 16),
              _QuantitySelector(
                quantity: _quantity,
                maxQuantity: item.totalQuantity,
                onChanged: (q) => setState(() => _quantity = q),
              ),
              const SizedBox(height: 16),
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Available for selected slot: ${availability.availableQuantity}/${availability.totalQuantity}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: availability.isAvailable
                            ? context.palette.greenText
                            : context.palette.dangerText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Window: ${_formatLocalDateTime(_startAtLocal)} → ${_formatLocalTime(_endAtLocal)}',
                    ),
                    Text(
                      'Collection deadline: ${_formatLocalDateTime(deadline)}',
                    ),
                    if (!availability.isAvailable &&
                        availability.unavailableReason != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        availability.unavailableReason!,
                        style: TextStyle(color: context.palette.dangerText),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: (_loading || !availability.isAvailable)
                    ? null
                    : _submit,
                child: const Text('Confirm Reservation'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class BorrowEquipmentScreen extends ConsumerStatefulWidget {
  const BorrowEquipmentScreen({super.key, required this.equipmentId});

  final String equipmentId;

  @override
  ConsumerState<BorrowEquipmentScreen> createState() =>
      _BorrowEquipmentScreenState();
}

class _BorrowEquipmentScreenState extends ConsumerState<BorrowEquipmentScreen> {
  int _hours = 2;
  int _quantity = 1;
  final _notesCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final communityId = ref.read(activeCommunityIdProvider);
    if (communityId == null) return;
    setState(() => _loading = true);
    try {
      await ref.read(poolingEquipmentRepositoryProvider).borrowEquipment(
            communityId: communityId,
            equipmentId: widget.equipmentId,
            quantity: _quantity,
            duration: Duration(hours: _hours),
            notes: _notesCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Equipment borrowed immediately.')),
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
    final communityId = ref.watch(activeCommunityIdProvider);
    if (communityId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final key = (communityId: communityId, itemId: widget.equipmentId);
    final itemAsync = ref.watch(equipmentByIdProvider(key));
    final txAsync = ref.watch(equipmentTransactionsProvider(key));
    final members =
        ref.watch(communityMembersProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Borrow Now')),
      body: AsyncValueWidget<EquipmentItem?>(
        value: itemAsync,
        data: (item) {
          if (item == null) {
            return const EmptyStateWidget(
              icon: Icons.inventory_2_outlined,
              title: 'Equipment Not Found',
              subtitle: 'Unable to load equipment details.',
            );
          }

          final txs = txAsync.valueOrNull ?? const <EquipmentTransaction>[];
          final now = DateTime.now();
          final availability = EquipmentAvailabilityEngine.calculate(
            equipment: item,
            transactions: txs,
            requestedStartAt: now,
            requestedEndAt: now.add(Duration(hours: _hours)),
            requestedQuantity: _quantity,
            now: now,
          );
          final currentAvailable =
              EquipmentAvailabilityEngine.currentAvailableQuantity(
            equipment: item,
            transactions: txs,
            now: now,
          );

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(item.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Currently available: $currentAvailable / ${item.totalQuantity}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: currentAvailable > 0
                            ? context.palette.greenText
                            : context.palette.dangerText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Expected return: ${_formatLocalDateTime(now.add(Duration(hours: _hours)))}',
                    ),
                    if (!availability.isAvailable &&
                        availability.unavailableReason != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        availability.unavailableReason!,
                        style: TextStyle(color: context.palette.dangerText),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _hours,
                decoration: const InputDecoration(labelText: 'Duration'),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('1 Hour')),
                  DropdownMenuItem(value: 2, child: Text('2 Hours')),
                  DropdownMenuItem(value: 4, child: Text('4 Hours')),
                  DropdownMenuItem(value: 8, child: Text('8 Hours')),
                  DropdownMenuItem(value: 24, child: Text('1 Day')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _hours = v);
                },
              ),
              const SizedBox(height: 16),
              _QuantitySelector(
                quantity: _quantity,
                maxQuantity: currentAvailable > 0 ? currentAvailable : 1,
                onChanged: (q) => setState(() => _quantity = q),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: (_loading || !availability.isAvailable)
                    ? null
                    : _submit,
                child: const Text('Confirm Borrow Now'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class MyEquipmentScreen extends ConsumerWidget {
  const MyEquipmentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final role = ref.watch(currentCommunityRoleProvider);
    if (communityId == null || uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final equipItems =
        ref.watch(equipmentListProvider).valueOrNull ?? const <EquipmentItem>[];
    final equipNames = {for (final e in equipItems) e.equipmentId: e.name};
    final txAsync = ref.watch(communityEquipmentTransactionsProvider);
    final myStat = ref
        .watch(gearHubAnalyticsProvider(AnalyticsPeriod.allTime))
        .valueOrNull
        ?.residents
        .where((r) => r.userId == uid)
        .firstOrNull;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Equipment'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Upcoming Reservations'),
              Tab(text: 'Currently Borrowed'),
              Tab(text: 'Reservation History'),
              Tab(text: 'Return History'),
            ],
          ),
        ),
        body: AsyncValueWidget<List<EquipmentTransaction>>(
          value: txAsync,
          onRetry: () => ref.invalidate(communityEquipmentTransactionsProvider),
          data: (allTxs) {
            final mine = allTxs.where((t) => t.userId == uid).toList();
            final now = DateTime.now().toUtc();

            final upcoming = mine
                .where((t) => t.isReserved && !t.isExpiredAt(now))
                .toList();
            final borrowed =
                mine.where((t) => t.isBorrowed || t.status == 'active').toList();
            final reservationHistory = mine
                .where(
                  (t) =>
                      t.transactionType == 'reserve' &&
                      (t.isCancelled ||
                          t.isExpired ||
                          t.isExpiredAt(now) ||
                          t.isReturned),
                )
                .toList();
            final returnHistory = mine.where((t) => t.isReturned).toList();

            return Column(
              children: [
                if (myStat != null && myStat.totalBorrowings > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: SoftCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.insights_rounded, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'My Usage: ${myStat.totalBorrowings} borrows • ${myStat.custodyHours.toStringAsFixed(1)}h • Top: ${myStat.favoriteCategory}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _TransactionListTab(
                        transactions: upcoming,
                        emptyTitle: 'No Upcoming Reservations',
                        equipNames: equipNames,
                        communityId: communityId,
                        currentUid: uid,
                        isStaff: RolePermissions.canManageEquipment(role),
                      ),
                      _TransactionListTab(
                        transactions: borrowed,
                        emptyTitle: 'No Borrowed Equipment',
                        equipNames: equipNames,
                        communityId: communityId,
                        currentUid: uid,
                        isStaff: RolePermissions.canManageEquipment(role),
                      ),
                      _TransactionListTab(
                        transactions: reservationHistory,
                        emptyTitle: 'No Reservation History',
                        equipNames: equipNames,
                        communityId: communityId,
                        currentUid: uid,
                        isStaff: RolePermissions.canManageEquipment(role),
                      ),
                      _TransactionListTab(
                        transactions: returnHistory,
                        emptyTitle: 'No Return History',
                        equipNames: equipNames,
                        communityId: communityId,
                        currentUid: uid,
                        isStaff: RolePermissions.canManageEquipment(role),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class EquipmentAdminScreen extends ConsumerWidget {
  const EquipmentAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final role = ref.watch(currentCommunityRoleProvider);
    if (communityId == null || uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!RolePermissions.canManageEquipment(role)) {
      return Scaffold(
        appBar: AppBar(title: const Text('GearHub Admin')),
        body: const EmptyStateWidget(
          icon: Icons.lock_outline,
          title: 'Staff Access Required',
          subtitle: 'Only owners, admins, or sports coordinators can manage inventory.',
        ),
      );
    }

    final equipAsync = ref.watch(equipmentListProvider);
    final txAsync = ref.watch(communityEquipmentTransactionsProvider);
    final equipItems = equipAsync.valueOrNull ?? const <EquipmentItem>[];
    final equipNames = {for (final e in equipItems) e.equipmentId: e.name};

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('GearHub Admin'),
          actions: [
            IconButton(
              tooltip: 'Usage Analytics',
              icon: const Icon(Icons.analytics_outlined),
              onPressed: () => context.push('/equipment/analytics'),
            ),
            IconButton(
              tooltip: 'Migrate Legacy Data',
              icon: const Icon(Icons.sync_outlined),
              onPressed: () async {
                try {
                  final res = await ref
                      .read(poolingEquipmentRepositoryProvider)
                      .migrateLegacyEquipmentData(communityId: communityId);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Migration complete: ${res.migrated} updated, ${res.skipped} skipped.',
                        ),
                      ),
                    );
                  }
                } on AppException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(e.message)));
                  }
                }
              },
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Equipment Inventory'),
              Tab(text: 'Upcoming Reservations'),
              Tab(text: 'Pending Collections'),
              Tab(text: 'Currently Borrowed'),
              Tab(text: 'Overdue Equipment'),
              Tab(text: 'Return Management'),
            ],
          ),
        ),
        body: AsyncValueWidget<List<EquipmentTransaction>>(
          value: txAsync,
          onRetry: () => ref.invalidate(communityEquipmentTransactionsProvider),
          data: (allTxs) {
            final now = DateTime.now().toUtc();
            final upcoming = allTxs
                .where((t) => t.isReserved && !t.isExpiredAt(now))
                .toList();
            final pendingCollection = upcoming
                .where((t) => !t.startAt.toUtc().isAfter(now))
                .toList();
            final borrowed = allTxs
                .where((t) => t.isBorrowed || t.status == 'active')
                .toList();
            final overdue =
                borrowed.where((t) => t.isOverdueAt(now)).toList();
            final returnMgmt = [
              ...borrowed,
              ...allTxs.where((t) => t.isReturned).take(20),
            ];

            return TabBarView(
              children: [
                ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: equipItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final item = equipItems[i];
                    final itemTxs = allTxs
                        .where((t) => t.equipmentId == item.equipmentId)
                        .toList();
                    final avail =
                        EquipmentAvailabilityEngine.currentAvailableQuantity(
                      equipment: item,
                      transactions: itemTxs,
                      now: now,
                    );
                    return SoftCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.name),
                        subtitle: Text(
                          'Available: $avail/${item.totalQuantity} • Status: ${item.status}',
                        ),
                        trailing: Switch(
                          value: !item.isUnderMaintenance,
                          onChanged: (active) => ref
                              .read(poolingEquipmentRepositoryProvider)
                              .setEquipmentMaintenance(
                                communityId: communityId,
                                equipmentId: item.equipmentId,
                                inMaintenance: !active,
                              ),
                        ),
                      ),
                    );
                  },
                ),
                _TransactionListTab(
                  transactions: upcoming,
                  emptyTitle: 'No Upcoming Reservations',
                  equipNames: equipNames,
                  communityId: communityId,
                  currentUid: uid,
                  isStaff: true,
                ),
                _TransactionListTab(
                  transactions: pendingCollection,
                  emptyTitle: 'No Pending Collections',
                  equipNames: equipNames,
                  communityId: communityId,
                  currentUid: uid,
                  isStaff: true,
                ),
                _TransactionListTab(
                  transactions: borrowed,
                  emptyTitle: 'No Borrowed Equipment',
                  equipNames: equipNames,
                  communityId: communityId,
                  currentUid: uid,
                  isStaff: true,
                ),
                _TransactionListTab(
                  transactions: overdue,
                  emptyTitle: 'No Overdue Equipment',
                  equipNames: equipNames,
                  communityId: communityId,
                  currentUid: uid,
                  isStaff: true,
                ),
                _TransactionListTab(
                  transactions: returnMgmt,
                  emptyTitle: 'No Return Records',
                  equipNames: equipNames,
                  communityId: communityId,
                  currentUid: uid,
                  isStaff: true,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _QuantitySelector extends StatelessWidget {
  const _QuantitySelector({
    required this.quantity,
    required this.maxQuantity,
    required this.onChanged,
  });

  final int quantity;
  final int maxQuantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final safeMax = maxQuantity < 1 ? 1 : maxQuantity;
    return Row(
      children: [
        const Text('Quantity', style: TextStyle(fontWeight: FontWeight.w600)),
        const Spacer(),
        IconButton(
          onPressed: quantity > 1 ? () => onChanged(quantity - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Text(
          '$quantity',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        IconButton(
          onPressed: quantity < safeMax ? () => onChanged(quantity + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}

class _TransactionListTab extends StatelessWidget {
  const _TransactionListTab({
    required this.transactions,
    required this.emptyTitle,
    required this.equipNames,
    required this.communityId,
    required this.currentUid,
    required this.isStaff,
  });

  final List<EquipmentTransaction> transactions;
  final String emptyTitle;
  final Map<String, String> equipNames;
  final String communityId;
  final String currentUid;
  final bool isStaff;

  @override
  Widget build(BuildContext context) {
    if (transactions.isEmpty) {
      return EmptyStateWidget(
        icon: Icons.inventory_2_outlined,
        title: emptyTitle,
        subtitle: 'Nothing to show here right now.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: transactions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final tx = transactions[i];
        return _EquipmentTransactionTile(
          tx: tx,
          equipmentName: equipNames[tx.equipmentId] ?? 'Equipment',
          communityId: communityId,
          currentUid: currentUid,
          isStaff: isStaff,
        );
      },
    );
  }
}

class _EquipmentTransactionTile extends ConsumerWidget {
  const _EquipmentTransactionTile({
    required this.tx,
    required this.equipmentName,
    required this.communityId,
    required this.currentUid,
    required this.isStaff,
  });

  final EquipmentTransaction tx;
  final String equipmentName;
  final String communityId;
  final String? currentUid;
  final bool isStaff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(poolingEquipmentRepositoryProvider);
    final isOwner = currentUid != null && tx.userId == currentUid;
    final overdue = tx.isOverdueAt();
    final expired = tx.isExpiredAt();
    final statusLabel = overdue
        ? 'OVERDUE'
        : (expired ? 'EXPIRED' : tx.status.toUpperCase());

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$equipmentName • ${tx.displayName}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              StatusChip(
                label: statusLabel,
                color: overdue || expired
                    ? context.palette.danger
                    : context.palette.teal,
                backgroundColor: overdue || expired
                    ? context.palette.dangerPastel
                    : context.palette.tealPastel,
                textColor: overdue || expired
                    ? context.palette.dangerText
                    : context.palette.tealText,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Quantity: ${tx.quantity} • Type: ${tx.transactionType}'),
          Text(
            'Period: ${_formatLocalDateTime(tx.startAt)} → ${_formatLocalDateTime(tx.endAt)}',
          ),
          if (tx.collectionDeadlineAt != null && tx.isReserved)
            Text(
              'Collection deadline: ${_formatLocalDateTime(tx.collectionDeadlineAt!)}',
            ),
          if (tx.isBorrowed || tx.isReturned)
            Text(
              'Expected return: ${_formatLocalDateTime(tx.expectedReturnAt)}',
            ),
          if (tx.returnedAt != null)
            Text('Returned at: ${_formatLocalDateTime(tx.returnedAt!)}'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (tx.isReserved && !expired && isStaff)
                FilledButton.tonal(
                  onPressed: () => repo.collectReservation(
                    communityId: communityId,
                    equipmentId: tx.equipmentId,
                    transactionId: tx.transactionId,
                  ),
                  child: const Text('Mark Collected'),
                ),
              if (tx.isReserved && !expired && (isOwner || isStaff))
                OutlinedButton(
                  onPressed: () => repo.cancelReservation(
                    communityId: communityId,
                    equipmentId: tx.equipmentId,
                    transactionId: tx.transactionId,
                  ),
                  child: const Text('Cancel'),
                ),
              if ((tx.isBorrowed || tx.status == 'active') &&
                  (isOwner || isStaff))
                FilledButton.tonal(
                  onPressed: () => repo.returnEquipment(
                    communityId: communityId,
                    equipmentId: tx.equipmentId,
                    transactionId: tx.transactionId,
                  ),
                  child: const Text('Return'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
