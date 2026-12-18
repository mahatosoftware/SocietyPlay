import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/community.dart';
import 'package:societyplay/data/models/equipment_circulation_models.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/data/services/equipment_circulation_engine.dart';
import 'package:societyplay/features/equipment_circulation/circulation_ui_helpers.dart';

// =============================================================================
// 1. Equipment Categories Screen
// =============================================================================

class EquipmentCategoriesScreen extends ConsumerWidget {
  const EquipmentCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider) ?? '';
    final categoriesAsync = ref.watch(equipmentCategoriesProvider);
    final role = ref.watch(currentCommunityRoleProvider);
    final canManage = RolePermissions.canManageEquipment(role);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Equipment Categories'),
        actions: [
          if (canManage)
            TextButton.icon(
              onPressed: () async {
                try {
                  final added = await ref
                      .read(equipmentCirculationRepositoryProvider)
                      .seedDefaultCategories(communityId);
                  if (context.mounted) {
                    showCirculationMessage(
                      context,
                      added > 0
                          ? 'Added $added default categories.'
                          : 'All default categories already exist.',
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
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Add Defaults'),
            ),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => _showCategoryDialog(context, ref, communityId),
              icon: const Icon(Icons.add),
              label: const Text('Add Category'),
            )
          : null,
      body: AsyncValueWidget<List<EquipmentCategory>>(
        value: categoriesAsync,
        data: (categories) {
          if (categories.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.category_outlined,
              title: 'No Categories Yet',
              subtitle:
                  'Create categories like Tennis Ball Cans, Cricket Bats, Badminton Rackets, or Projectors.',
              actionLabel: canManage ? 'Add Default Categories' : null,
              onAction: canManage
                  ? () async {
                      try {
                        final added = await ref
                            .read(equipmentCirculationRepositoryProvider)
                            .seedDefaultCategories(communityId);
                        if (context.mounted) {
                          showCirculationMessage(
                            context,
                            'Added $added default categories.',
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
                    }
                  : null,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              final cat = categories[i];
              return SoftCard(
                onTap: canManage
                    ? () => _showCategoryDialog(
                          context,
                          ref,
                          communityId,
                          existing: cat,
                        )
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            cat.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        StatusChip(
                          label: cat.isEnabled ? 'ENABLED' : 'DISABLED',
                          color: cat.isEnabled
                              ? context.palette.green
                              : Theme.of(context).colorScheme.outline,
                          backgroundColor: cat.isEnabled
                              ? context.palette.greenPastel
                              : Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                          textColor: cat.isEnabled
                              ? context.palette.greenText
                              : Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                        ),
                      ],
                    ),
                    if (cat.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(cat.description),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        if (cat.requiresIndividualTracking)
                          const Chip(label: Text('Individual Tracking')),
                        Chip(
                          label: Text(
                            cat.isConsumable ? 'Consumable' : 'Reusable',
                          ),
                        ),
                        if (cat.requiresSecurityIssuance)
                          const Chip(label: Text('Security Controlled')),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showCategoryDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId, {
    EquipmentCategory? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    var isEnabled = existing?.isEnabled ?? true;
    var individual = existing?.requiresIndividualTracking ?? true;
    var consumable = existing?.isConsumable ?? false;
    var securityControlled = existing?.requiresSecurityIssuance ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'New Category' : 'Edit Category'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Category Name',
                    hintText: 'e.g. Tennis Ball Cans',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enabled'),
                  value: isEnabled,
                  onChanged: (v) => setState(() => isEnabled = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Requires Individual Tracking'),
                  value: individual,
                  onChanged: (v) => setState(() => individual = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Consumable'),
                  value: consumable,
                  onChanged: (v) => setState(() => consumable = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Security-Controlled Issuance'),
                  value: securityControlled,
                  onChanged: (v) => setState(() => securityControlled = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      try {
        await ref.read(equipmentCirculationRepositoryProvider).saveCategory(
              societyId: communityId,
              categoryId: existing?.id,
              name: nameCtrl.text,
              description: descCtrl.text,
              isEnabled: isEnabled,
              requiresIndividualTracking: individual,
              isConsumable: consumable,
              requiresSecurityIssuance: securityControlled,
            );
        if (context.mounted) {
          showCirculationMessage(context, 'Category saved.');
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }
}

// =============================================================================
// 2. Register Individual Equipment Item Screen
// =============================================================================

class RegisterTrackedEquipmentScreen extends ConsumerStatefulWidget {
  const RegisterTrackedEquipmentScreen({super.key});

  @override
  ConsumerState<RegisterTrackedEquipmentScreen> createState() =>
      _RegisterTrackedEquipmentScreenState();
}

class _RegisterTrackedEquipmentScreenState
    extends ConsumerState<RegisterTrackedEquipmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _itemNumberCtrl = TextEditingController();
  final _prefixCtrl = TextEditingController(text: 'Can #');
  final _startNumCtrl = TextEditingController(text: '1');
  final _endNumCtrl = TextEditingController(text: '30');
  final _brandCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _supplierCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _bulkMode = false;
  int _padDigits = 2;
  String? _selectedCategoryId;
  String _accessScope = 'everyone';
  String? _selectedGroupId;
  EquipmentCondition _condition = EquipmentCondition.good;
  EquipmentLocationType _location = EquipmentLocationType.securityDesk;
  DateTime _purchaseDate = DateTime.now();
  String? _replacesItemId;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _itemNumberCtrl.dispose();
    _prefixCtrl.dispose();
    _startNumCtrl.dispose();
    _endNumCtrl.dispose();
    _brandCtrl.dispose();
    _costCtrl.dispose();
    _supplierCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final categories = (ref.read(equipmentCategoriesProvider).valueOrNull ??
            const <EquipmentCategory>[])
        .where((c) => c.isEnabled)
        .toList();
    final selectedCategory = categories
        .where((c) => c.id == _selectedCategoryId)
        .firstOrNull;
    if (selectedCategory == null) {
      showCirculationMessage(
        context,
        'Please select or create an equipment category first.',
        isError: true,
      );
      return;
    }
    final communityId = ref.read(activeCommunityIdProvider);
    if (communityId == null) return;

    final groups = (ref.read(playGroupsProvider).valueOrNull ?? const [])
        .where((g) => g.status == 'active')
        .toList();
    final selectedGroup = _accessScope == 'groupMembers'
        ? groups.where((g) => g.groupId == _selectedGroupId).firstOrNull
        : null;
    if (_accessScope == 'groupMembers' && selectedGroup == null) {
      showCirculationMessage(
        context,
        'Please select which group can issue this equipment.',
        isError: true,
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final repo = ref.read(equipmentCirculationRepositoryProvider);
      if (_bulkMode) {
        final start = int.tryParse(_startNumCtrl.text.trim()) ?? 1;
        final end = int.tryParse(_endNumCtrl.text.trim()) ?? start;
        final ids = await repo.registerEquipmentItemsBatch(
          societyId: communityId,
          categoryId: selectedCategory.id,
          categoryName: selectedCategory.name,
          name: _nameCtrl.text,
          prefix: _prefixCtrl.text,
          startNumber: start,
          endNumber: end,
          padDigits: _padDigits,
          initialCondition: _condition,
          initialLocation: _location,
          purchaseDate: _purchaseDate,
          purchaseCost: double.tryParse(_costCtrl.text.trim()),
          brand: _brandCtrl.text,
          supplier: _supplierCtrl.text,
          description: _descCtrl.text,
          notes: _notesCtrl.text,
          accessScope: _accessScope,
          allowedGroupId: selectedGroup?.groupId,
          allowedGroupName: selectedGroup?.groupName,
        );
        if (mounted) {
          showCirculationMessage(
            context,
            'Registered ${ids.length} items with unique QR codes.',
          );
          context.pop();
        }
      } else {
        final itemId = await repo.registerEquipmentItem(
          societyId: communityId,
          categoryId: selectedCategory.id,
          categoryName: selectedCategory.name,
          name: _nameCtrl.text,
          itemNumber: _itemNumberCtrl.text,
          initialCondition: _condition,
          initialLocation: _location,
          purchaseDate: _purchaseDate,
          purchaseCost: double.tryParse(_costCtrl.text.trim()),
          brand: _brandCtrl.text,
          supplier: _supplierCtrl.text,
          description: _descCtrl.text,
          notes: _notesCtrl.text,
          replacesItemId: _replacesItemId,
          accessScope: _accessScope,
          allowedGroupId: selectedGroup?.groupId,
          allowedGroupName: selectedGroup?.groupName,
        );
        if (mounted) {
          showCirculationMessage(context, 'Equipment registered with QR code.');
          context.pushReplacement('/circulation/item/$itemId');
        }
      }
    } catch (e) {
      if (mounted) {
        showCirculationMessage(context, e.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = (ref.watch(equipmentCategoriesProvider).valueOrNull ??
            const <EquipmentCategory>[])
        .where((c) => c.isEnabled)
        .toList();
    final retiredItems = (ref.watch(trackedEquipmentItemsProvider).valueOrNull ??
            const <TrackedEquipmentItem>[])
        .where((i) => i.isRetired && i.replacedByItemId == null)
        .toList();

    if (categories.isNotEmpty &&
        !categories.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = categories.first.id;
    } else if (categories.isEmpty) {
      _selectedCategoryId = null;
    }

    final groups = (ref.watch(playGroupsProvider).valueOrNull ?? const [])
        .where((g) => g.status == 'active')
        .toList();
    if (_accessScope == 'groupMembers' &&
        groups.isNotEmpty &&
        !groups.any((g) => g.groupId == _selectedGroupId)) {
      _selectedGroupId = groups.first.groupId;
    } else if (groups.isEmpty) {
      _selectedGroupId = null;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Register Equipment Item')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.looks_one_outlined),
                  label: Text('Single Item'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.format_list_numbered_rounded),
                  label: Text('Bulk Range (1–N)'),
                ),
              ],
              selected: {_bulkMode},
              onSelectionChanged: (s) => setState(() => _bulkMode = s.first),
            ),
            const SizedBox(height: 14),
            if (categories.isEmpty)
              SoftCard(
                backgroundColor: context.palette.orangePastel,
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Create an equipment category before registering items.',
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.push('/circulation/categories'),
                      child: const Text('Categories'),
                    ),
                  ],
                ),
              )
            else
              DropdownButtonFormField<String>(
                initialValue: _selectedCategoryId,
                decoration: const InputDecoration(labelText: 'Category'),
                items: categories
                    .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedCategoryId = v),
              ),
            const SizedBox(height: 12),
            const Text(
              'Who can issue this equipment?',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'everyone',
                  icon: Icon(Icons.public_rounded),
                  label: Text('Everyone'),
                ),
                ButtonSegment(
                  value: 'groupMembers',
                  icon: Icon(Icons.groups_2_rounded),
                  label: Text('Group Members'),
                ),
              ],
              selected: {_accessScope},
              onSelectionChanged: (s) => setState(() => _accessScope = s.first),
            ),
            if (_accessScope == 'groupMembers') ...[
              const SizedBox(height: 10),
              if (groups.isEmpty)
                SoftCard(
                  backgroundColor: context.palette.orangePastel,
                  child: const Text(
                    'No active play groups found. Create a Play Group first or set access to Everyone.',
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _selectedGroupId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Allowed Play Group',
                  ),
                  items: groups
                      .map(
                        (g) => DropdownMenuItem(
                          value: g.groupId,
                          child: Text(
                            '${g.groupName} (${g.sportType})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedGroupId = v),
                ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Equipment Name',
                hintText: 'e.g. Wilson Tennis Ball Can',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            if (!_bulkMode)
              TextFormField(
                controller: _itemNumberCtrl,
                decoration: const InputDecoration(
                  labelText: 'Unique Item Number',
                  hintText: 'e.g. Can #01',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              )
            else ...[
              TextFormField(
                controller: _prefixCtrl,
                decoration: const InputDecoration(
                  labelText: 'Item Number Prefix',
                  hintText: 'e.g. Can #',
                ),
                onChanged: (_) => setState(() {}),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _startNumCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Start #'),
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '');
                        if (n == null || n < 0) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _endNumCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'End #'),
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        final end = int.tryParse(v?.trim() ?? '');
                        final start = int.tryParse(_startNumCtrl.text.trim());
                        if (end == null || start == null || end < start) {
                          return 'Must be ≥ Start';
                        }
                        if (end - start + 1 > 100) {
                          return 'Max 100 per batch';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  DropdownButton<int>(
                    value: _padDigits,
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('No pad')),
                      DropdownMenuItem(value: 2, child: Text('01')),
                      DropdownMenuItem(value: 3, child: Text('001')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _padDigits = v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final s = int.tryParse(_startNumCtrl.text.trim()) ?? 1;
                  final e = int.tryParse(_endNumCtrl.text.trim()) ?? s;
                  final count = e >= s ? (e - s + 1) : 0;
                  final p = _prefixCtrl.text.trim();
                  final first = _padDigits > 0
                      ? '$p ${s.toString().padLeft(_padDigits, '0')}'
                      : '$p $s';
                  final last = _padDigits > 0
                      ? '$p ${e.toString().padLeft(_padDigits, '0')}'
                      : '$p $e';
                  return Text(
                    count > 0
                        ? 'Preview: $count items ($first ... $last), each with a unique QR code.'
                        : 'Enter a valid range.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: context.palette.tealText,
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<EquipmentCondition>(
              initialValue: _condition,
              decoration: const InputDecoration(labelText: 'Initial Condition'),
              items: EquipmentCondition.values
                  .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _condition = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<EquipmentLocationType>(
              initialValue: _location,
              decoration: const InputDecoration(labelText: 'Initial Location'),
              items: [
                EquipmentLocationType.securityDesk,
                EquipmentLocationType.maintenanceArea,
                EquipmentLocationType.other,
              ]
                  .map((l) => DropdownMenuItem(value: l, child: Text(l.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _location = v);
              },
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Purchase Date'),
              subtitle: Text(formatCirculationDate(_purchaseDate)),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _purchaseDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setState(() => _purchaseDate = picked);
              },
            ),
            TextFormField(
              controller: _costCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Purchase Cost (optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _brandCtrl,
              decoration: const InputDecoration(labelText: 'Brand (optional)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _supplierCtrl,
              decoration:
                  const InputDecoration(labelText: 'Supplier (optional)'),
            ),
            const SizedBox(height: 12),
            if (!_bulkMode && retiredItems.isNotEmpty) ...[
              DropdownButtonFormField<String?>(
                initialValue: _replacesItemId,
                decoration: const InputDecoration(
                  labelText: 'Replaces Retired Item (optional)',
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('None')),
                  ...retiredItems.map(
                    (i) => DropdownMenuItem(
                      value: i.id,
                      child: Text('${i.itemNumber} • ${i.name}'),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _replacesItemId = v),
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _descCtrl,
              decoration: const InputDecoration(labelText: 'Description'),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes'),
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _bulkMode
                          ? 'Register Batch & Generate QRs'
                          : 'Register Item & Generate QR',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 3. Playing Sessions Screen
// =============================================================================

class PlayingSessionsScreen extends ConsumerWidget {
  const PlayingSessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider) ?? '';
    final sessionsAsync = ref.watch(equipmentSessionsProvider);
    final items =
        ref.watch(trackedEquipmentItemsProvider).valueOrNull ?? const [];
    final members =
        ref.watch(communityMembersProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Playing Sessions')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showStartSessionDialog(
          context,
          ref,
          communityId,
          items,
          members,
        ),
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Start Session'),
      ),
      body: AsyncValueWidget<List<EquipmentSession>>(
        value: sessionsAsync,
        data: (sessions) {
          if (sessions.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.sports_tennis_rounded,
              title: 'No Playing Sessions',
              subtitle:
                  'Start a session to track who is playing with shared equipment. Custody remains with the designated custodian.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: sessions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              final s = sessions[i];
              return SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${s.sport} • ${s.courtOrLocation}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        StatusChip(
                          label: s.status.label.toUpperCase(),
                          color: s.isActive
                              ? context.palette.green
                              : Theme.of(context).colorScheme.outline,
                          backgroundColor: s.isActive
                              ? context.palette.greenPastel
                              : Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                          textColor: s.isActive
                              ? context.palette.greenText
                              : Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Organizer: ${s.organizerName}'),
                    Text(
                      'Participants (${s.participantIds.length}): ${s.participantNames.values.join(", ")}',
                    ),
                    Text('Equipment items: ${s.equipmentItemIds.length}'),
                    Text('Started: ${formatCirculationDateTime(s.startTime)}'),
                    if (s.endTime != null)
                      Text('Ended: ${formatCirculationDateTime(s.endTime)}'),
                    if (s.isActive) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          OutlinedButton(
                            onPressed: () async {
                              try {
                                await ref
                                    .read(
                                        equipmentCirculationRepositoryProvider)
                                    .endPlayingSession(
                                      societyId: communityId,
                                      sessionId: s.id,
                                    );
                                if (context.mounted) {
                                  showCirculationMessage(
                                    context,
                                    'Session ended. Equipment custody remains unchanged until transferred or returned.',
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
                            child: const Text('End Session'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showStartSessionDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    List<TrackedEquipmentItem> items,
    List<CommunityMember> members,
  ) async {
    final activeItems = items
        .where(
          (i) =>
              !i.isRetired &&
              (i.status == TrackedEquipmentStatus.issued ||
                  i.status == TrackedEquipmentStatus.inUse ||
                  i.status == TrackedEquipmentStatus.keptOvernight),
        )
        .toList();
    final sportCtrl = TextEditingController(text: 'Tennis');
    final courtCtrl = TextEditingController(text: 'Court 1');
    final selectedItemIds = <String>{};
    final selectedParticipants = <String, String>{};

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Start Playing Session'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: sportCtrl,
                  decoration: const InputDecoration(labelText: 'Sport'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: courtCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Court / Location'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Equipment Used (custody stays with current custodian):',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
                ...activeItems.map(
                  (i) => CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${i.itemNumber} (${i.currentCustodianName ?? ""})'),
                    value: selectedItemIds.contains(i.id),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          selectedItemIds.add(i.id);
                        } else {
                          selectedItemIds.remove(i.id);
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Participants:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
                ...members
                    .where((m) => m.membershipStatus == 'active')
                    .take(15)
                    .map(
                      (m) => CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(m.displayName),
                        value: selectedParticipants.containsKey(m.userId),
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              selectedParticipants[m.userId] = m.displayName;
                            } else {
                              selectedParticipants.remove(m.userId);
                            }
                          });
                        },
                      ),
                    ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Start Session'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(equipmentCirculationRepositoryProvider)
            .startPlayingSession(
              societyId: communityId,
              sport: sportCtrl.text,
              courtOrLocation: courtCtrl.text,
              equipmentItemIds: selectedItemIds.toList(),
              participantNames: selectedParticipants,
            );
        if (context.mounted) {
          showCirculationMessage(context, 'Playing session started.');
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }
}

// =============================================================================
// 4. Retirement Confirmation Screen
// =============================================================================

class RetirementConfirmationScreen extends ConsumerStatefulWidget {
  const RetirementConfirmationScreen({super.key, required this.itemId});

  final String itemId;

  @override
  ConsumerState<RetirementConfirmationScreen> createState() =>
      _RetirementConfirmationScreenState();
}

class _RetirementConfirmationScreenState
    extends ConsumerState<RetirementConfirmationScreen> {
  RetirementReason _reason = RetirementReason.wornOut;
  final _notesCtrl = TextEditingController();
  final _photoCtrl = TextEditingController();
  bool _confirmed = false;
  bool _submitting = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    _photoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final communityId = ref.watch(activeCommunityIdProvider) ?? '';
    final key = (communityId: communityId, itemId: widget.itemId);
    final itemAsync = ref.watch(trackedEquipmentItemByIdProvider(key));
    final role = ref.watch(currentCommunityRoleProvider);
    final canRetireDirectly =
        RolePermissions.canApproveEquipmentRetirement(role);

    return Scaffold(
      appBar: AppBar(title: const Text('Retire / Discard Equipment')),
      body: AsyncValueWidget<TrackedEquipmentItem?>(
        value: itemAsync,
        data: (item) {
          if (item == null) {
            return const ErrorStateWidget(message: 'Equipment item not found.');
          }
          final validation = canRetireDirectly
              ? EquipmentCirculationEngine.validateRetire(
                  item: item,
                  actorRole: role,
                )
              : null;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.itemNumber} • ${item.name}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Current Status: ${item.status.label}'),
                    Text(
                      'Last Custodian: ${item.currentCustodianName ?? "Security Desk"}',
                    ),
                    Text(
                      'Last Known Location: ${item.currentLocationType.label}',
                    ),
                    Text('Retirement Date: ${formatCirculationDate(DateTime.now())}'),
                  ],
                ),
              ),
              if (validation != null && !validation.isValid) ...[
                const SizedBox(height: 12),
                SoftCard(
                  backgroundColor: context.palette.dangerPastel,
                  borderColor: context.palette.danger,
                  child: Text(
                    validation.errorMessage!,
                    style: TextStyle(
                      color: context.palette.dangerText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<RetirementReason>(
                initialValue: _reason,
                decoration: const InputDecoration(labelText: 'Retirement Reason'),
                items: RetirementReason.values
                    .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _reason = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes'),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _photoCtrl,
                decoration: const InputDecoration(
                  labelText: 'Photo Evidence URL (optional)',
                ),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'I confirm the item is physically verified and should be retired from active inventory while preserving its full history.',
                ),
                value: _confirmed,
                onChanged: (v) => setState(() => _confirmed = v ?? false),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: context.palette.danger,
                ),
                onPressed: (!_confirmed ||
                        _submitting ||
                        (validation != null && !validation.isValid))
                    ? null
                    : () async {
                        setState(() => _submitting = true);
                        try {
                          final repo =
                              ref.read(equipmentCirculationRepositoryProvider);
                          if (canRetireDirectly) {
                            await repo.retireEquipmentDirectly(
                              societyId: communityId,
                              itemId: item.id,
                              reason: _reason,
                              notes: _notesCtrl.text,
                              photoUrl: _photoCtrl.text,
                            );
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                '${item.itemNumber} permanently retired.',
                              );
                              context.pop();
                            }
                          } else {
                            await repo.requestRetirement(
                              societyId: communityId,
                              itemId: item.id,
                              reason: _reason,
                              notes: _notesCtrl.text,
                              photoUrl: _photoCtrl.text,
                            );
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                'Retirement request submitted for admin approval.',
                              );
                              context.pop();
                            }
                          }
                        } catch (e) {
                          if (context.mounted) {
                            showCirculationMessage(
                              context,
                              e.toString(),
                              isError: true,
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _submitting = false);
                        }
                      },
                child: Text(
                  canRetireDirectly
                      ? 'Confirm Permanent Retirement'
                      : 'Submit Retirement Request',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// 5. Security Shift Handover Screen
// =============================================================================

class SecurityShiftHandoverScreen extends ConsumerStatefulWidget {
  const SecurityShiftHandoverScreen({super.key});

  @override
  ConsumerState<SecurityShiftHandoverScreen> createState() =>
      _SecurityShiftHandoverScreenState();
}

class _SecurityShiftHandoverScreenState
    extends ConsumerState<SecurityShiftHandoverScreen> {
  final _notesCtrl = TextEditingController();
  String? _incomingGuardId;
  bool _submitting = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final communityId = ref.watch(activeCommunityIdProvider) ?? '';
    final items =
        ref.watch(trackedEquipmentItemsProvider).valueOrNull ?? const [];
    final handoversAsync = ref.watch(equipmentShiftHandoversProvider);
    final members =
        ref.watch(communityMembersProvider).valueOrNull ?? const [];
    final guards = members
        .where(
          (m) =>
              m.membershipStatus == 'active' &&
              RolePermissions.canOperateSecurityDesk(
                CommunityRole.fromString(m.role),
              ),
        )
        .toList();

    if (_incomingGuardId != null &&
        !guards.any((g) => g.userId == _incomingGuardId)) {
      _incomingGuardId = null;
    }
    final selectedGuard = _incomingGuardId == null
        ? null
        : guards.where((g) => g.userId == _incomingGuardId).firstOrNull;

    final available = items
        .where((i) => i.status == TrackedEquipmentStatus.available)
        .toList();
    final outstanding = items
        .where(
          (i) =>
              i.status == TrackedEquipmentStatus.issued ||
              i.status == TrackedEquipmentStatus.inUse ||
              i.status == TrackedEquipmentStatus.keptOvernight ||
              i.status == TrackedEquipmentStatus.pendingTransfer,
        )
        .toList();
    final maintenance = items
        .where((i) => i.status == TrackedEquipmentStatus.maintenance)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Security Shift Handover')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Current Desk Snapshot',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text('Physically at Security Desk: ${available.length} items'),
                Text('Outstanding with Residents: ${outstanding.length} items'),
                Text('Under Maintenance: ${maintenance.length} items'),
                const SizedBox(height: 12),
                if (guards.isNotEmpty)
                  DropdownButtonFormField<String?>(
                    initialValue: _incomingGuardId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Incoming Security Guard (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text(
                          'Next Shift Guard',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...guards.map(
                        (g) => DropdownMenuItem<String?>(
                          value: g.userId,
                          child: Text(
                            g.displayName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _incomingGuardId = v),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  decoration: const InputDecoration(labelText: 'Handover Notes'),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _submitting
                      ? null
                      : () async {
                          setState(() => _submitting = true);
                          try {
                            await ref
                                .read(equipmentCirculationRepositoryProvider)
                                .recordShiftHandover(
                                  societyId: communityId,
                                  incomingGuardId: selectedGuard?.userId,
                                  incomingGuardName:
                                      selectedGuard?.displayName,
                                  availableItemIds:
                                      available.map((i) => i.id).toList(),
                                  outstandingItemIds:
                                      outstanding.map((i) => i.id).toList(),
                                  maintenanceItemIds:
                                      maintenance.map((i) => i.id).toList(),
                                  notes: _notesCtrl.text,
                                );
                            _notesCtrl.clear();
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                'Shift handover recorded.',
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
                          } finally {
                            if (mounted) setState(() => _submitting = false);
                          }
                        },
                  child: const Text('Record Shift Handover'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Recent Handovers',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          AsyncValueWidget<List<EquipmentShiftHandover>>(
            value: handoversAsync,
            data: (list) {
              if (list.isEmpty) {
                return const SoftCard(child: Text('No handovers recorded yet.'));
              }
              return Column(
                children: list
                    .map(
                      (h) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SoftCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${h.outgoingGuardName} → ${h.incomingGuardName ?? "Next Shift"}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(formatCirculationDateTime(h.createdAt)),
                              Text(
                                'At Desk: ${h.availableItemIds.length} • Outstanding: ${h.outstandingItemIds.length} • Maintenance: ${h.maintenanceItemIds.length}',
                              ),
                              if (h.notes.isNotEmpty) Text('Notes: ${h.notes}'),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 6. Inventory Reports & CSV Export Screen
// =============================================================================

class EquipmentReportsScreen extends ConsumerWidget {
  const EquipmentReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items =
        ref.watch(trackedEquipmentItemsProvider).valueOrNull ?? const [];
    final metrics = EquipmentCirculationEngine.computeMetrics(items);
    final retiredItems = items.where((i) => i.isRetired).toList();

    final reasonCounts = <String, int>{};
    for (final r in retiredItems) {
      final key = r.retirementReason ?? 'Other';
      reasonCounts[key] = (reasonCounts[key] ?? 0) + 1;
    }

    final sortedByUsage = [...items]
      ..sort((a, b) => b.circulationCount.compareTo(a.circulationCount));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory Reports'),
        actions: [
          IconButton(
            tooltip: 'GearTrack Analytics',
            icon: const Icon(Icons.analytics_outlined),
            onPressed: () => context.push('/circulation/analytics'),
          ),
          IconButton(
            tooltip: 'Copy CSV',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: () {
              final csv =
                  EquipmentCirculationEngine.generateInventoryCsv(items);
              Clipboard.setData(ClipboardData(text: csv));
              showCirculationMessage(context, 'Inventory CSV copied to clipboard.');
            },
          ),
          IconButton(
            tooltip: 'Share CSV',
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              final csv =
                  EquipmentCirculationEngine.generateInventoryCsv(items);
              SharePlus.instance.share(
                ShareParams(text: csv, subject: 'SocietyPlay Inventory Report'),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Inventory Summary',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text('Total Purchased: ${metrics.totalPurchased}'),
                Text('Currently Active: ${metrics.activeCount}'),
                Text('Available at Security: ${metrics.availableCount}'),
                Text(
                  'Issued / In Use / Overnight: ${metrics.issuedCount + metrics.inUseCount + metrics.keptOvernightCount}',
                ),
                Text('Under Maintenance: ${metrics.maintenanceCount}'),
                Text('Missing: ${metrics.missingCount}'),
                Text('Retired / Discarded: ${metrics.retiredCount}'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Retirement Reasons Breakdown',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),
                if (reasonCounts.isEmpty)
                  const Text('No retired items recorded.')
                else
                  ...reasonCounts.entries.map(
                    (e) => Text('${e.key}: ${e.value}'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Top Circulated Equipment',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          ...sortedByUsage.take(10).map(
                (i) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TrackedEquipmentItemCard(
                    item: i,
                    onTap: () => context.push('/circulation/item/${i.id}'),
                    trailing: Text(
                      '${i.circulationCount}x',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

// =============================================================================
// 7. Print / Export All QR Labels Screen
// =============================================================================

class EquipmentQrLabelsScreen extends ConsumerStatefulWidget {
  const EquipmentQrLabelsScreen({super.key});

  @override
  ConsumerState<EquipmentQrLabelsScreen> createState() =>
      _EquipmentQrLabelsScreenState();
}

class _EquipmentQrLabelsScreenState
    extends ConsumerState<EquipmentQrLabelsScreen> {
  String? _selectedCategoryId;
  bool _activeOnly = true;
  bool _exporting = false;

  Future<void> _sharePrintableHtml(List<TrackedEquipmentItem> items) async {
    if (items.isEmpty) {
      showCirculationMessage(context, 'No items to export.', isError: true);
      return;
    }
    setState(() => _exporting = true);
    try {
      final cards = StringBuffer();
      for (final item in items) {
        final painter = QrPainter(
          data: item.qrCodeValue,
          version: QrVersions.auto,
          gapless: true,
        );
        final byteData = await painter.toImageData(220);
        if (byteData == null) continue;
        final b64 = base64Encode(byteData.buffer.asUint8List());
        final escNum = const HtmlEscape().convert(item.itemNumber);
        final escName = const HtmlEscape().convert(item.name);
        final escCat = const HtmlEscape().convert(item.categoryName);
        cards.writeln('''
          <div class="label">
            <img src="data:image/png;base64,$b64" alt="$escNum" />
            <div class="num">$escNum</div>
            <div class="name">$escName</div>
            <div class="cat">$escCat</div>
          </div>
        ''');
      }

      final html = '''<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <title>SocietyPlay Equipment QR Labels</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; margin: 16px; }
    h2 { margin: 0 0 12px 0; font-size: 16px; }
    .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(170px, 1fr)); gap: 12px; }
    .label { border: 1px dashed #999; border-radius: 8px; padding: 10px; text-align: center; page-break-inside: avoid; }
    .label img { width: 130px; height: 130px; }
    .num { font-weight: 800; font-size: 14px; margin-top: 4px; }
    .name { font-size: 12px; color: #222; }
    .cat { font-size: 11px; color: #666; }
    @media print { .no-print { display: none; } body { margin: 8px; } }
  </style>
</head>
<body>
  <div class="no-print" style="margin-bottom:12px;">
    <button onclick="window.print()" style="padding:8px 14px;font-weight:600;">Print / Save as PDF</button>
  </div>
  <h2>SocietyPlay Equipment QR Labels (${items.length})</h2>
  <div class="grid">
    ${cards.toString()}
  </div>
</body>
</html>''';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              utf8.encode(html),
              mimeType: 'text/html',
              name: 'societyplay-qr-labels.html',
            ),
          ],
          subject: 'SocietyPlay Equipment QR Labels (${items.length})',
        ),
      );
    } catch (e) {
      if (mounted) {
        showCirculationMessage(context, e.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items =
        ref.watch(trackedEquipmentItemsProvider).valueOrNull ?? const [];
    final categories =
        ref.watch(equipmentCategoriesProvider).valueOrNull ?? const [];

    final filtered = items.where((i) {
      if (_activeOnly && i.isRetired) return false;
      if (_selectedCategoryId != null && i.categoryId != _selectedCategoryId) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('QR Labels (${filtered.length})'),
        actions: [
          IconButton(
            tooltip: 'Print / Share HTML Sheet',
            icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.print_outlined),
            onPressed: _exporting ? null : () => _sharePrintableHtml(filtered),
          ),
        ],
      ),
      floatingActionButton: filtered.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _exporting ? null : () => _sharePrintableHtml(filtered),
              icon: const Icon(Icons.print_rounded),
              label: const Text('Print / Export Sheet'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    initialValue: _selectedCategoryId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All Categories'),
                      ),
                      ...categories.map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(
                            c.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedCategoryId = v),
                  ),
                ),
                const SizedBox(width: 12),
                FilterChip(
                  label: const Text('Active only'),
                  selected: _activeOnly,
                  onSelected: (v) => setState(() => _activeOnly = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const EmptyStateWidget(
                    icon: Icons.qr_code_2_rounded,
                    title: 'No QR Labels',
                    subtitle: 'Register equipment items to generate QR labels.',
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.85,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) {
                      final item = filtered[i];
                      return SoftCard(
                        padding: const EdgeInsets.all(10),
                        onTap: () =>
                            context.push('/circulation/item/${item.id}'),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: QrImageView(
                                  data: item.qrCodeValue,
                                  backgroundColor: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.itemNumber,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
