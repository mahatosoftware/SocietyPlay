import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/repositories/providers.dart';

class VendorBiddingScreen extends ConsumerWidget {
  const VendorBiddingScreen({super.key, required this.purchaseId});

  final String purchaseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final role = ref.watch(currentCommunityRoleProvider);
    if (communityId == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final key = (communityId: communityId, itemId: purchaseId);
    final purchase = ref.watch(purchaseByIdProvider(key)).valueOrNull;
    final bidsAsync = ref.watch(poolQuotationsProvider(key));
    final canManage = purchase != null &&
        RolePermissions.canConfirmContribution(
          role,
          isPurchaseCreator: purchase.createdBy == uid,
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Vendor Bids & Quotes')),
      floatingActionButton: (canManage && uid != null)
          ? FloatingActionButton.extended(
              onPressed: () =>
                  _showAddBidDialog(context, ref, communityId, uid),
              icon: const Icon(Icons.add),
              label: const Text('Add Vendor Bid'),
            )
          : null,
      body: AsyncValueWidget<List<VendorQuotation>>(
        value: bidsAsync,
        data: (bids) {
          if (bids.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.gavel_outlined,
              title: 'No Vendor Bids Yet',
              subtitle:
                  'Add vendor quotations to compare unit prices, warranty, and delivery.',
              actionLabel: (canManage && uid != null) ? 'Add Vendor Bid' : null,
              onAction: (canManage && uid != null)
                  ? () => _showAddBidDialog(context, ref, communityId, uid)
                  : null,
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: bids.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              final b = bids[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              b.providerName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (b.isSelected)
                            StatusChip(
                              label: 'WINNING BID',
                              color: context.palette.green,
                              backgroundColor: context.palette.greenPastel,
                              textColor: context.palette.greenText,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Unit Price: ₹${b.pricePerUnit.toStringAsFixed(0)} • Total Est.: ₹${b.totalEstimate.toStringAsFixed(0)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (b.notes.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(b.notes),
                      ],
                      if (canManage && !b.isSelected) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => ref
                                .read(poolingEquipmentRepositoryProvider)
                                .selectQuotation(
                                  communityId: communityId,
                                  purchaseId: purchaseId,
                                  quotation: b,
                                  allQuotations: bids,
                                ),
                            child: const Text('Select Winning Bid'),
                          ),
                        ),
                      ],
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

  Future<void> _showAddBidDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    String uid,
  ) async {
    final vendorCtrl = TextEditingController();
    final unitCtrl = TextEditingController();
    final totalCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Vendor Bid'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: vendorCtrl,
                decoration: const InputDecoration(labelText: 'Vendor Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: unitCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Price / Unit (₹)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: totalCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Total Estimate (₹)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Warranty & Delivery Notes',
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
            child: const Text('Submit Bid'),
          ),
        ],
      ),
    );

    if (ok == true && vendorCtrl.text.trim().isNotEmpty) {
      await ref.read(poolingEquipmentRepositoryProvider).addQuotation(
            communityId: communityId,
            purchaseId: purchaseId,
            providerName: vendorCtrl.text,
            pricePerUnit: double.tryParse(unitCtrl.text) ?? 0,
            totalEstimate: double.tryParse(totalCtrl.text) ?? 0,
            notes: notesCtrl.text,
            createdBy: uid,
          );
    }
  }
}
