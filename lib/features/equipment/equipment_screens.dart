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

class EquipmentListScreen extends ConsumerWidget {
  const EquipmentListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipAsync = ref.watch(equipmentListProvider);
    final role = ref.watch(currentCommunityRoleProvider);
    final canAdd = RolePermissions.canManageEquipment(role);

    return Scaffold(
      appBar: AppBar(title: const Text('Shared Equipment')),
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
              final available = item.availableQuantity > 0;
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
                    '${item.category} • Available: ${item.availableQuantity}/${item.quantity} • ${item.condition}',
                  ),
                  trailing: StatusChip(
                    label: item.status,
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
  String _category = AppConstants.equipmentCategories.first;
  String _ownership = 'society';
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _qtyCtrl.dispose();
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
                decoration: const InputDecoration(labelText: 'Quantity'),
                validator: (v) => Validators.positiveNumber(v, 'quantity'),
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
                        '${item.category} • Condition: ${item.condition} • Available: ${item.availableQuantity}/${item.quantity}',
                      ),
                      if (item.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(item.description),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (canBorrow && item.availableQuantity > 0)
                FilledButton(
                  onPressed: () =>
                      context.push('/equipment/$equipmentId/reserve'),
                  child: const Text('Reserve / Borrow Equipment'),
                ),
              const SizedBox(height: 20),
              Text(
                'Borrowing & Reservation History',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (txs.isEmpty)
                const Text('No borrowing history yet.')
              else
                ...txs.map(
                  (t) => ListTile(
                    leading: Icon(
                      t.status == 'active'
                          ? Icons.schedule
                          : Icons.check_circle_outline,
                    ),
                    title: Text('${t.displayName} (${t.transactionType})'),
                    subtitle: Text(
                      '${DateFormat('dd MMM HH:mm').format(t.reservedFrom)} - ${DateFormat('HH:mm').format(t.reservedUntil)} • Qty ${t.quantity}',
                    ),
                    trailing: (t.status == 'active' &&
                            (t.userId == uid ||
                                RolePermissions.canManageEquipment(role)))
                        ? TextButton(
                            onPressed: () => ref
                                .read(poolingEquipmentRepositoryProvider)
                                .returnEquipment(
                                  communityId: communityId,
                                  equipmentId: equipmentId,
                                  transactionId: t.transactionId,
                                ),
                            child: const Text('Return'),
                          )
                        : Text(t.status),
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
  String _type = 'reserve';
  int _hours = 2;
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
      final from = DateTime.now();
      final until = from.add(Duration(hours: _hours));
      await ref
          .read(poolingEquipmentRepositoryProvider)
          .reserveOrBorrowEquipment(
            communityId: communityId,
            equipmentId: widget.equipmentId,
            transactionType: _type,
            reservedFrom: from,
            reservedUntil: until,
            notes: _notesCtrl.text,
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
      appBar: AppBar(title: const Text('Reserve / Borrow')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'reserve', label: Text('Reserve')),
                ButtonSegment(value: 'borrow', label: Text('Borrow Now')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _hours,
              decoration: const InputDecoration(labelText: 'Duration'),
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 Hour')),
                DropdownMenuItem(value: 2, child: Text('2 Hours')),
                DropdownMenuItem(value: 4, child: Text('4 Hours')),
                DropdownMenuItem(value: 24, child: Text('1 Day')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _hours = v);
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }
}
