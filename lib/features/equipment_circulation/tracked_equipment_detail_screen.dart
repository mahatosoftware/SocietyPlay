import 'package:flutter/material.dart';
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
import 'package:societyplay/data/services/equipment_analytics_engine.dart';
import 'package:societyplay/data/services/equipment_circulation_engine.dart';
import 'package:societyplay/features/equipment_circulation/circulation_ui_helpers.dart';

class TrackedEquipmentDetailScreen extends ConsumerWidget {
  const TrackedEquipmentDetailScreen({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    if (communityId == null) {
      return const Scaffold(body: Center(child: Text('No active society')));
    }

    final key = (communityId: communityId, itemId: itemId);
    final itemAsync = ref.watch(trackedEquipmentItemByIdProvider(key));
    final txAsync = ref.watch(itemCirculationTransactionsProvider(key));
    final role = ref.watch(currentCommunityRoleProvider);
    final uid = ref.watch(authStateProvider).valueOrNull?.uid ?? '';
    final members =
        ref.watch(communityMembersProvider).valueOrNull ?? const [];
    final memberNames = <String, String>{
      for (final m in members)
        if (m.displayName.trim().isNotEmpty) m.userId: m.displayName.trim(),
    };
    final retirementRequests =
        ref.watch(equipmentRetirementRequestsProvider).valueOrNull ?? const [];
    final sessions =
        ref.watch(equipmentSessionsProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Equipment Custody & History')),
      body: AsyncValueWidget<TrackedEquipmentItem?>(
        value: itemAsync,
        onRetry: () => ref.invalidate(trackedEquipmentItemByIdProvider(key)),
        data: (item) {
          if (item == null) {
            return const ErrorStateWidget(message: 'Equipment item not found.');
          }

          final palette = context.palette;
          final overdue = EquipmentCirculationEngine.isItemOverdue(item);
          final isCustodian = item.currentCustodianId == uid;
          final isPendingRecipient =
              item.status == TrackedEquipmentStatus.pendingTransfer &&
                  item.pendingTransferToUserId == uid;
          final isSecurity = RolePermissions.canOperateSecurityDesk(role);
          final canRetire = RolePermissions.canApproveEquipmentRetirement(role);
          final canRequestRetire =
              RolePermissions.canInitiateRetirementRequest(role);
          final pendingReq = retirementRequests
              .where((r) => r.itemId == item.id && r.isPending)
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
            children: [
              // Header Card
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.itemNumber,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: palette.tealText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.name,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                        TrackedEquipmentStatusBadge(item: item),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(label: 'Category', value: item.categoryName),
                    _InfoRow(
                      label: 'Access Scope',
                      value: item.isGroupRestricted
                          ? 'Group Only (${item.allowedGroupName ?? "Group"})'
                          : 'Everyone in Society',
                    ),
                    _InfoRow(label: 'Condition', value: item.condition.label),
                    _InfoRow(
                      label: 'Current Location',
                      value: item.currentLocationType.label,
                    ),
                    _InfoRow(
                      label: 'Accountable Custodian',
                      value: item.currentCustodianName?.isNotEmpty == true
                          ? item.currentCustodianName!
                          : (item.isRetired
                              ? 'Retired'
                              : 'Security Desk (Institutional Custody)'),
                    ),
                    if (item.expectedReturnAt != null && !item.isRetired)
                      _InfoRow(
                        label: 'Expected Return',
                        value: formatCirculationDateTime(item.expectedReturnAt),
                        highlightColor: overdue ? palette.dangerText : null,
                      ),
                    _InfoRow(
                      label: 'Total Circulations',
                      value: '${item.circulationCount}',
                    ),
                    if (item.brand != null && item.brand!.isNotEmpty)
                      _InfoRow(label: 'Brand', value: item.brand!),
                    if (item.purchaseDate != null)
                      _InfoRow(
                        label: 'Purchased',
                        value: formatCirculationDate(item.purchaseDate),
                      ),
                    if (item.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(item.description),
                    ],
                  ],
                ),
              ),

              if (overdue) ...[
                const SizedBox(height: 12),
                SoftCard(
                  backgroundColor: palette.dangerPastel,
                  borderColor: palette.danger,
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: palette.dangerText),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Overdue Return: ${item.currentCustodianName ?? "Current custodian"} remains accountable until physical return is confirmed by security.',
                          style: TextStyle(
                            color: palette.dangerText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (item.isRetired) ...[
                const SizedBox(height: 12),
                SoftCard(
                  backgroundColor:
                      Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Retired / Discarded Record',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      _InfoRow(
                        label: 'Reason',
                        value: item.retirementReason ?? '—',
                      ),
                      _InfoRow(
                        label: 'Retired On',
                        value: formatCirculationDateTime(item.retiredAt),
                      ),
                      if (item.retirementNotes != null &&
                          item.retirementNotes!.isNotEmpty)
                        _InfoRow(label: 'Notes', value: item.retirementNotes!),
                      if (item.replacedByItemId != null)
                        TextButton.icon(
                          onPressed: () => context.push(
                            '/circulation/item/${item.replacedByItemId}',
                          ),
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('View Replacement Item'),
                        ),
                      if (RolePermissions.canReinstateRetiredEquipment(role))
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showReinstateDialog(context, ref, communityId, item),
                          icon: const Icon(Icons.restore),
                          label: const Text('Reinstate Item (Admin)'),
                        ),
                    ],
                  ),
                ),
              ],

              // Pending Retirement Requests Banner
              if (pendingReq.isNotEmpty) ...[
                const SizedBox(height: 12),
                ...pendingReq.map(
                  (req) => SoftCard(
                    backgroundColor: palette.orangePastel.withValues(alpha: 0.4),
                    borderColor: palette.orange,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pending Retirement Request (${req.reason})',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text('Requested by: ${req.requestedByName}'),
                        if (req.notes.isNotEmpty) Text('Notes: ${req.notes}'),
                        if (canRetire) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _showRejectRetirementDialog(
                                    context,
                                    ref,
                                    communityId,
                                    req.id,
                                  ),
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
                                          .reviewRetirementRequest(
                                            societyId: communityId,
                                            requestId: req.id,
                                            approve: true,
                                          );
                                      if (context.mounted) {
                                        showCirculationMessage(
                                          context,
                                          'Retirement approved and item retired.',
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
                                  child: const Text('Approve & Retire'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              // Action Controls (only for non-retired items)
              if (!item.isRetired) ...[
                const SizedBox(height: 16),
                SectionHeader(
                  title: 'Actions',
                  icon: Icons.bolt_rounded,
                  color: palette.tealText,
                  backgroundColor: palette.tealPastel,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // Security Issue
                    if (isSecurity &&
                        item.status == TrackedEquipmentStatus.available)
                      FilledButton.icon(
                        onPressed: () => _showIssueDialog(
                          context,
                          ref,
                          communityId,
                          item,
                          members,
                        ),
                        icon: const Icon(Icons.output_rounded),
                        label: const Text('Issue Equipment'),
                      ),

                    // Resident Accept / Reject Pending Transfer
                    if (isPendingRecipient) ...[
                      FilledButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(equipmentCirculationRepositoryProvider)
                                .acceptCustodyTransfer(
                                  societyId: communityId,
                                  itemId: item.id,
                                );
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                'Custody transfer accepted.',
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
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Accept Custody'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(equipmentCirculationRepositoryProvider)
                                .rejectCustodyTransfer(
                                  societyId: communityId,
                                  itemId: item.id,
                                );
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                'Transfer rejected.',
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
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('Reject Transfer'),
                      ),
                    ],

                    // Cancel pending transfer (initiator or admin)
                    if (item.status == TrackedEquipmentStatus.pendingTransfer &&
                        (item.pendingTransferByUserId == uid ||
                            RolePermissions.canResolveDisputedTransfer(role)))
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(equipmentCirculationRepositoryProvider)
                                .cancelCustodyTransfer(
                                  societyId: communityId,
                                  itemId: item.id,
                                );
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                'Pending transfer cancelled.',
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
                        icon: const Icon(Icons.undo),
                        label: const Text('Cancel Transfer'),
                      ),

                    // Custodian actions
                    if (isCustodian &&
                        item.status != TrackedEquipmentStatus.pendingTransfer) ...[
                      FilledButton.icon(
                        onPressed: () => _showTransferDialog(
                          context,
                          ref,
                          communityId,
                          item,
                          members,
                          uid,
                        ),
                        icon: const Icon(Icons.swap_horiz_rounded),
                        label: const Text('Transfer Custody'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _showKeepOvernightDialog(
                          context,
                          ref,
                          communityId,
                          item,
                        ),
                        icon: const Icon(Icons.nightlight_round),
                        label: Text(
                          item.status == TrackedEquipmentStatus.keptOvernight
                              ? 'Extend Overnight'
                              : 'Keep Overnight',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(equipmentCirculationRepositoryProvider)
                                .requestReturnToSecurity(
                                  societyId: communityId,
                                  itemId: item.id,
                                );
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                'Return requested. Please hand over the item to Security Desk for confirmation.',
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
                        icon: const Icon(Icons.assignment_return_outlined),
                        label: const Text('Return to Security'),
                      ),
                    ],

                    // Security-assisted transfer & Confirm return
                    if (isSecurity &&
                        item.status != TrackedEquipmentStatus.available &&
                        item.status != TrackedEquipmentStatus.maintenance &&
                        item.status != TrackedEquipmentStatus.missing) ...[
                      FilledButton.icon(
                        onPressed: () => _showConfirmReturnDialog(
                          context,
                          ref,
                          communityId,
                          item,
                        ),
                        icon: const Icon(Icons.verified_outlined),
                        label: const Text('Confirm Return'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showSecurityTransferDialog(
                          context,
                          ref,
                          communityId,
                          item,
                          members,
                        ),
                        icon: const Icon(Icons.security_rounded),
                        label: const Text('Security-Assisted Transfer'),
                      ),
                    ],

                    // Report Damage (any active member)
                    if (RolePermissions.canBorrowEquipment(role))
                      OutlinedButton.icon(
                        onPressed: () => _showReportDamageDialog(
                          context,
                          ref,
                          communityId,
                          item,
                        ),
                        icon: const Icon(Icons.report_problem_outlined),
                        label: const Text('Report Damage'),
                      ),

                    // Maintenance / Missing
                    if ((isSecurity ||
                            RolePermissions.canManageEquipment(role)) &&
                        item.status == TrackedEquipmentStatus.maintenance)
                      FilledButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(equipmentCirculationRepositoryProvider)
                                .completeMaintenance(
                                  societyId: communityId,
                                  itemId: item.id,
                                );
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                'Maintenance completed. Item is now available.',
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
                        icon: const Icon(Icons.build_circle_outlined),
                        label: const Text('Complete Maintenance'),
                      ),

                    if ((isSecurity ||
                            RolePermissions.canManageEquipment(role)) &&
                        item.status != TrackedEquipmentStatus.missing)
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(equipmentCirculationRepositoryProvider)
                                .markMissing(
                                  societyId: communityId,
                                  itemId: item.id,
                                );
                            if (context.mounted) {
                              showCirculationMessage(
                                context,
                                'Item marked as missing.',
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
                        icon: const Icon(Icons.search_off_rounded),
                        label: const Text('Mark Missing'),
                      ),

                    if ((isSecurity ||
                            RolePermissions.canManageEquipment(role)) &&
                        item.status == TrackedEquipmentStatus.missing)
                      FilledButton.icon(
                        onPressed: () => _showRecoverMissingDialog(
                          context,
                          ref,
                          communityId,
                          item,
                        ),
                        icon: const Icon(Icons.find_in_page_outlined),
                        label: const Text('Mark Found / Recover'),
                      ),

                    // Retire / Discard Equipment
                    if (canRetire || canRequestRetire)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.dangerText,
                        ),
                        onPressed: () =>
                            context.push('/circulation/item/${item.id}/retire'),
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: Text(
                          canRetire
                              ? 'Retire / Discard Equipment'
                              : 'Request Retirement',
                        ),
                      ),
                  ],
                ),
              ],

              // Print-Friendly QR Label Card
              const SizedBox(height: 18),
              SoftCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Equipment QR Label',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextButton.icon(
                          onPressed: () => SharePlus.instance.share(
                            ShareParams(
                              text:
                                  'SocietyPlay Equipment Label\nItem: ${item.name}\nNumber: ${item.itemNumber}\nCategory: ${item.categoryName}\nQR Code: ${item.qrCodeValue}',
                            ),
                          ),
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Share Label'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.subtleBorder),
                      ),
                      child: Column(
                        children: [
                          QrImageView(
                            data: item.qrCodeValue,
                            size: 140,
                            backgroundColor: Colors.white,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.itemNumber,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Colors.black,
                            ),
                          ),
                          Text(
                            item.name,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Usage Statistics Summary
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Usage Statistics',
                icon: Icons.analytics_outlined,
                color: palette.tealText,
                backgroundColor: palette.tealPastel,
              ),
              const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  final stat = EquipmentAnalyticsEngine.computeSingleItemStat(
                    item: item,
                    itemTransactions: txAsync.valueOrNull ?? const [],
                    sessions: sessions,
                  );
                  return SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            _MiniUsageStat(
                              label: 'Handovers',
                              value: '${stat.totalHandovers}',
                            ),
                            _MiniUsageStat(
                              label: 'Days in Circ.',
                              value: '${stat.daysInCirculation}',
                            ),
                            _MiniUsageStat(
                              label: 'Custodians',
                              value: '${stat.uniqueCustodians}',
                            ),
                            _MiniUsageStat(
                              label: 'Play Time',
                              value:
                                  '${stat.activePlayHours.toStringAsFixed(1)}h',
                            ),
                            _MiniUsageStat(
                              label: 'Custody Time',
                              value: '${stat.custodyHours.toStringAsFixed(1)}h',
                            ),
                            _MiniUsageStat(
                              label: 'Utilization',
                              value:
                                  '${stat.utilizationPercent.toStringAsFixed(0)}%',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'First issued: ${formatCirculationDate(stat.firstIssuedAt)} • Last returned: ${formatCirculationDate(stat.lastReturnedAt)} • Transfers: ${stat.transferCount} • Condition: ${item.condition.label}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  );
                },
              ),

              // Auditable Transaction History
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Auditable Custody & History',
                icon: Icons.history_rounded,
                color: palette.blueText,
                backgroundColor: palette.bluePastel,
              ),
              const SizedBox(height: 10),
              AsyncValueWidget<List<CirculationTransaction>>(
                value: txAsync,
                data: (txs) {
                  if (txs.isEmpty) {
                    return const SoftCard(
                      child: Text('No transactions recorded yet.'),
                    );
                  }
                  return Column(
                    children: txs.map((tx) {
                      final actorName = tx.performedByName.trim().isNotEmpty
                          ? tx.performedByName.trim()
                          : (memberNames[tx.performedBy] ??
                              (tx.transactionType ==
                                      CirculationTransactionType
                                          .initialRegistration
                                  ? memberNames[item.createdBy]
                                  : null) ??
                              '');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SoftCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      tx.transactionType.label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatCirculationDateTime(tx.createdAt),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              if (tx.fromUserName != null ||
                                  tx.toUserName != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${tx.fromUserName ?? "—"} → ${tx.toUserName ?? "—"}',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ],
                              if (actorName.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  tx.transactionType ==
                                          CirculationTransactionType
                                              .initialRegistration
                                      ? 'Added to inventory by: $actorName'
                                      : 'Performed by: $actorName',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                              if (tx.condition != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Condition: ${tx.condition}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                              if (tx.reason != null && tx.reason!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Reason: ${tx.reason}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                              if (tx.notes.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  tx.notes,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  List<CommunityMember> _filterEligibleMembers(
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
    List<CommunityMember> members, {
    String? excludeUid,
  }) {
    Set<String>? allowedIds;
    if (item.isGroupRestricted) {
      final groupMembers = ref
              .read(
                groupMembersProvider(
                  (communityId: communityId, itemId: item.allowedGroupId!),
                ),
              )
              .valueOrNull ??
          const [];
      allowedIds = groupMembers
          .where((gm) => gm.status == 'active')
          .map((gm) => gm.userId)
          .toSet();
    }
    return members.where((m) {
      if (m.membershipStatus != 'active') return false;
      if (m.role == CommunityRole.guest.value) return false;
      if (excludeUid != null && m.userId == excludeUid) return false;
      if (allowedIds != null && !allowedIds.contains(m.userId)) return false;
      return true;
    }).toList();
  }

  Future<void> _showIssueDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
    List<CommunityMember> members,
  ) async {
    final activeMembers = _filterEligibleMembers(
      ref,
      communityId,
      item,
      members,
    );
    if (activeMembers.isEmpty) {
      showCirculationMessage(
        context,
        item.isGroupRestricted
            ? 'No active members found in ${item.allowedGroupName ?? "this group"}.'
            : 'No eligible residents found.',
        isError: true,
      );
      return;
    }

    var selectedMember = activeMembers.first;
    var startInUse = false;
    DateTime? expectedReturn = DateTime.now().add(const Duration(hours: 3));
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Issue ${item.itemNumber}'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<CommunityMember>(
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
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Start as In Use'),
                    value: startInUse,
                    onChanged: (v) => setState(() => startInUse = v),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Expected Return'),
                    subtitle: Text(formatCirculationDateTime(expectedReturn)),
                    trailing: const Icon(Icons.edit_calendar),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: ctx,
                        initialDate: expectedReturn ?? DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (date != null && ctx.mounted) {
                        final time = await showTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay.fromDateTime(
                            expectedReturn ?? DateTime.now(),
                          ),
                        );
                        if (time != null) {
                          setState(() {
                            expectedReturn = DateTime(
                              date.year,
                              date.month,
                              date.day,
                              time.hour,
                              time.minute,
                            );
                          });
                        }
                      }
                    },
                  ),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Notes (optional)'),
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm Handover'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(equipmentCirculationRepositoryProvider).issueEquipment(
              societyId: communityId,
              itemId: item.id,
              residentId: selectedMember.userId,
              residentName: selectedMember.displayName,
              expectedReturnAt: expectedReturn,
              startInUse: startInUse,
              notes: notesCtrl.text,
            );
        if (context.mounted) {
          showCirculationMessage(
            context,
            'Issued ${item.itemNumber} (${item.name}) to ${selectedMember.displayName}.',
          );
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }

  Future<void> _showTransferDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
    List<CommunityMember> members,
    String currentUid,
  ) async {
    final eligible = _filterEligibleMembers(
      ref,
      communityId,
      item,
      members,
      excludeUid: currentUid,
    );
    if (eligible.isEmpty) {
      showCirculationMessage(
        context,
        item.isGroupRestricted
            ? 'No other active members found in ${item.allowedGroupName ?? "this group"}.'
            : 'No other eligible society residents found.',
        isError: true,
      );
      return;
    }

    var target = eligible.first;
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Transfer ${item.itemNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Custody will remain with you until the receiving resident accepts the handover.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<CommunityMember>(
                initialValue: target,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Transfer To'),
                items: eligible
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
                  if (v != null) setState(() => target = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Send Transfer Request'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(equipmentCirculationRepositoryProvider)
            .requestCustodyTransfer(
              societyId: communityId,
              itemId: item.id,
              targetUserId: target.userId,
              targetUserName: target.displayName,
              notes: notesCtrl.text,
            );
        if (context.mounted) {
          showCirculationMessage(
            context,
            'Transfer request sent to ${target.displayName}.',
          );
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }

  Future<void> _showSecurityTransferDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
    List<CommunityMember> members,
  ) async {
    final eligible = _filterEligibleMembers(
      ref,
      communityId,
      item,
      members,
      excludeUid: item.currentCustodianId,
    );
    if (eligible.isEmpty) {
      showCirculationMessage(
        context,
        item.isGroupRestricted
            ? 'No other active members found in ${item.allowedGroupName ?? "this group"}.'
            : 'No eligible residents found.',
        isError: true,
      );
      return;
    }

    var target = eligible.first;
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Security-Assisted Transfer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<CommunityMember>(
                initialValue: target,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'New Custodian'),
                items: eligible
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
                  if (v != null) setState(() => target = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm Transfer'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(equipmentCirculationRepositoryProvider)
            .securityAssistedTransfer(
              societyId: communityId,
              itemId: item.id,
              newCustodianId: target.userId,
              newCustodianName: target.displayName,
              notes: notesCtrl.text,
            );
        if (context.mounted) {
          showCirculationMessage(
            context,
            'Custody transferred to ${target.displayName}.',
          );
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }

  Future<void> _showKeepOvernightDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
  ) async {
    var returnDate = (item.expectedReturnAt ?? DateTime.now())
        .add(const Duration(days: 1));
    var confirmedPossession = false;
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            item.status == TrackedEquipmentStatus.keptOvernight
                ? 'Extend Overnight Possession'
                : 'Keep Equipment Overnight',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'I confirm this equipment is physically in my possession.',
                ),
                value: confirmedPossession,
                onChanged: (v) =>
                    setState(() => confirmedPossession = v ?? false),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Expected Return Date & Time'),
                subtitle: Text(formatCirculationDateTime(returnDate)),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final date = await showDatePicker(
                    context: ctx,
                    initialDate: returnDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 14)),
                  );
                  if (date != null && ctx.mounted) {
                    final time = await showTimePicker(
                      context: ctx,
                      initialTime: const TimeOfDay(hour: 9, minute: 0),
                    );
                    if (time != null) {
                      setState(() {
                        returnDate = DateTime(
                          date.year,
                          date.month,
                          date.day,
                          time.hour,
                          time.minute,
                        );
                      });
                    }
                  }
                },
              ),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: confirmedPossession
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(equipmentCirculationRepositoryProvider).keepOvernight(
              societyId: communityId,
              itemId: item.id,
              expectedReturnAt: returnDate,
              notes: notesCtrl.text,
              isExtension:
                  item.status == TrackedEquipmentStatus.keptOvernight,
            );
        if (context.mounted) {
          showCirculationMessage(
            context,
            'Overnight possession recorded until ${formatCirculationDateTime(returnDate)}.',
          );
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }

  Future<void> _showConfirmReturnDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
  ) async {
    var condition = EquipmentCondition.good;
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Confirm Return: ${item.itemNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<EquipmentCondition>(
                initialValue: condition,
                decoration: const InputDecoration(labelText: 'Inspected Condition'),
                items: EquipmentCondition.values
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => condition = v);
                },
              ),
              if (condition != EquipmentCondition.good) ...[
                const SizedBox(height: 8),
                const Text(
                  'Non-good condition items will be routed to Maintenance instead of Available.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm Receipt'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(equipmentCirculationRepositoryProvider)
            .confirmReturnToSecurity(
              societyId: communityId,
              itemId: item.id,
              condition: condition,
              notes: notesCtrl.text,
            );
        if (context.mounted) {
          showCirculationMessage(
            context,
            condition == EquipmentCondition.good
                ? 'Return confirmed. Item is now AVAILABLE at Security Desk.'
                : 'Return confirmed. Item routed to MAINTENANCE for inspection.',
          );
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }

  Future<void> _showReportDamageDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
  ) async {
    var condition = EquipmentCondition.damaged;
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Report Issue: ${item.itemNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<EquipmentCondition>(
                initialValue: condition,
                decoration: const InputDecoration(labelText: 'Condition'),
                items: [
                  EquipmentCondition.wornOut,
                  EquipmentCondition.damaged,
                  EquipmentCondition.empty,
                  EquipmentCondition.requiresInspection,
                ]
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => condition = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Description / Notes'),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(equipmentCirculationRepositoryProvider).reportDamage(
              societyId: communityId,
              itemId: item.id,
              condition: condition,
              notes: notesCtrl.text,
            );
        if (context.mounted) {
          showCirculationMessage(context, 'Damage/condition report recorded.');
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }

  Future<void> _showRecoverMissingDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
  ) async {
    var condition = EquipmentCondition.good;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Recover Missing Item'),
          content: DropdownButtonFormField<EquipmentCondition>(
            initialValue: condition,
            decoration: const InputDecoration(labelText: 'Recovered Condition'),
            items: EquipmentCondition.values
                .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => condition = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm Recovery'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(equipmentCirculationRepositoryProvider)
            .recoverMissingItem(
              societyId: communityId,
              itemId: item.id,
              condition: condition,
            );
        if (context.mounted) {
          showCirculationMessage(context, 'Item recovered and logged.');
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }

  Future<void> _showRejectRetirementDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    String requestId,
  ) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Retirement Request'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(labelText: 'Rejection Reason'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(equipmentCirculationRepositoryProvider)
            .reviewRetirementRequest(
              societyId: communityId,
              requestId: requestId,
              approve: false,
              rejectionReason: reasonCtrl.text,
            );
        if (context.mounted) {
          showCirculationMessage(context, 'Retirement request rejected.');
        }
      } catch (e) {
        if (context.mounted) {
          showCirculationMessage(context, e.toString(), isError: true);
        }
      }
    }
  }

  Future<void> _showReinstateDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    TrackedEquipmentItem item,
  ) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reinstate Retired Item'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(
            labelText: 'Audit Reason for Reinstatement',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reinstate'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref
            .read(equipmentCirculationRepositoryProvider)
            .reinstateRetiredItem(
              societyId: communityId,
              itemId: item.id,
              reason: reasonCtrl.text,
            );
        if (context.mounted) {
          showCirculationMessage(
            context,
            'Item reinstated to Security Desk for inspection.',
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  final String label;
  final String value;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: highlightColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniUsageStat extends StatelessWidget {
  const _MiniUsageStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
