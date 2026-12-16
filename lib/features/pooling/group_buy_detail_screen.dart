import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/features/pooling/group_buy_home_screen.dart';

class PurchaseDetailsScreen extends ConsumerWidget {
  const PurchaseDetailsScreen({super.key, required this.purchaseId});

  final String purchaseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final community = ref.watch(activeCommunityProvider).valueOrNull;
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final uid = profile?.userId;
    final role = ref.watch(currentCommunityRoleProvider);

    if (communityId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Campaign Details')),
        body: EmptyStateWidget(
          icon: Icons.apartment_outlined,
          title: 'No Active Community',
          subtitle: 'Select a community to view group buys.',
          actionLabel: 'Discover Communities',
          onAction: () => context.go('/discover'),
        ),
      );
    }

    final key = (communityId: communityId, itemId: purchaseId);
    final purchaseAsync = ref.watch(purchaseByIdProvider(key));
    final participants = ref.watch(poolParticipantsProvider(key)).valueOrNull ??
        const <PoolParticipant>[];
    final quotes = ref.watch(poolQuotationsProvider(key)).valueOrNull ??
        const <VendorQuotation>[];
    final contribs = ref.watch(purchaseContributionsProvider(key)).valueOrNull ??
        const <Contribution>[];
    ref.watch(communityMembersProvider);
    final repo = ref.read(poolingEquipmentRepositoryProvider);

    final societyName = (community?.name ?? '').trim().isNotEmpty
        ? community!.name.trim()
        : 'Society';

    Future<void> shareCardAsPng({
      required BuildContext originContext,
      required Widget card,
      required String fileName,
      required String subject,
      String? fallbackText,
    }) async {
      Rect? shareOrigin;
      final box = originContext.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        shareOrigin = box.localToGlobal(Offset.zero) & box.size;
      }
      try {
        final pngBytes = await _captureWidgetPng(context, card);
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                pngBytes,
                mimeType: 'image/png',
                name: fileName,
              ),
            ],
            subject: subject,
            sharePositionOrigin: shareOrigin,
          ),
        );
      } catch (e) {
        if (fallbackText != null) {
          await Clipboard.setData(ClipboardData(text: fallbackText));
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content:
                    Text('Interest & Confirmation data copied to clipboard.'),
              ),
            );
          }
        } else if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not share image: $e')),
          );
        }
      }
    }

    final currentPurchase = purchaseAsync.valueOrNull;
    final canEditCampaign = currentPurchase != null &&
        RolePermissions.canConfirmContribution(
          role,
          isPurchaseCreator: currentPurchase.createdBy == uid,
        ) &&
        currentPurchase.status != 'completed' &&
        currentPurchase.status != 'closed' &&
        currentPurchase.status != 'cancelled';

    return Scaffold(
      appBar: AppBar(
        title: Text(currentPurchase?.title ?? 'Campaign Details'),
        actions: [
          if (canEditCampaign)
            IconButton(
              tooltip: 'Edit Campaign',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _editCampaignSheet(
                context,
                ref,
                communityId,
                currentPurchase,
              ),
            ),
        ],
      ),
      body: AsyncValueWidget<GroupPurchase?>(
        value: purchaseAsync,
        data: (p) {
          if (p == null) {
            return const EmptyStateWidget(
              icon: Icons.gavel_outlined,
              title: 'Not Found',
              subtitle: 'This group buy could not be found.',
            );
          }

          final cat = GroupBuyCategory.fromId(p.category);
          final playGroups =
              ref.watch(playGroupsProvider).valueOrNull ?? const [];
          final groupMatch = p.groupId.isEmpty
              ? null
              : playGroups.where((g) => g.groupId == p.groupId).firstOrNull;
          final scopeLabel = p.groupId.isEmpty
              ? 'Entire Community'
              : 'Play Group: ${groupMatch?.groupName ?? 'Group'}';
          final myGroupIds = ref.watch(myActivePlayGroupIdsProvider);
          if (p.groupId.isNotEmpty && !myGroupIds.contains(p.groupId)) {
            return EmptyStateWidget(
              icon: Icons.lock_outline,
              title: 'Access Restricted',
              subtitle: groupMatch != null
                  ? 'Only active members of "${groupMatch.groupName}" can view or participate in this Group Buy.'
                  : 'Only active members of the associated Play Group can view or participate in this Group Buy.',
              actionLabel: 'Browse Play Groups',
              onAction: () => context.go('/groups'),
            );
          }
          final isOrganizer = RolePermissions.canConfirmContribution(
            role,
            isPurchaseCreator: p.createdBy == uid,
          );
          final isPayee = uid != null && p.payeeUid == uid;
          final canConfirmPayments = isOrganizer || isPayee;
          final activeParts = participants.where((x) => x.isActive).toList();
          final myPart = activeParts
              .cast<PoolParticipant?>()
              .firstWhere((x) => x?.userId == uid, orElse: () => null);
          final interestedCount =
              activeParts.where((x) => x.isInterested).length;
          final maybeCount = activeParts.where((x) => x.isMaybe).length;
          final confirmedParts =
              activeParts.where((x) => x.isConfirmed).toList();
          final contribByUser = {for (final c in contribs) c.userId: c};
          final isTerminal = p.status == 'completed' ||
              p.status == 'closed' ||
              p.status == 'cancelled';
          final winningQuote = quotes.cast<VendorQuotation?>().firstWhere(
                (q) =>
                    q?.quotationId == p.selectedQuotationId ||
                    (q?.isSelected ?? false),
                orElse: () => null,
              );
          final poolTotal =
              (winningQuote != null && winningQuote.totalEstimate > 0)
                  ? winningQuote.totalEstimate
                  : p.targetAmount;
          final perHead = confirmedParts.isNotEmpty
              ? poolTotal / confirmedParts.length
              : poolTotal;

          Future<void> handleResponse(String status, String label) async {
            if (profile == null) return;
            try {
              await repo.setParticipationStatus(
                communityId: communityId,
                purchaseId: p.purchaseId,
                userId: profile.userId,
                displayName: profile.displayName,
                username: profile.username,
                status: status,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Marked as "$label".')),
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not save response: $e')),
                );
              }
            }
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Summary Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${cat.label} • #${p.purchaseId}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                          StatusChip(
                            label: p.status.toUpperCase(),
                            color: isTerminal
                                ? Theme.of(context).colorScheme.outline
                                : context.palette.green,
                            backgroundColor: isTerminal
                                ? Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHigh
                                : context.palette.greenPastel,
                            textColor: isTerminal
                                ? Theme.of(context).colorScheme.onSurfaceVariant
                                : context.palette.greenText,
                          ),
                        ],
                      ),
                      if (p.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(p.description),
                      ],
                      const SizedBox(height: 8),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          p.groupId.isEmpty
                              ? Icons.apartment_outlined
                              : Icons.groups_2_outlined,
                          size: 16,
                        ),
                        label: Text(scopeLabel),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        winningQuote != null
                            ? 'Selected Vendor: ₹${poolTotal.toStringAsFixed(0)} (${winningQuote.providerName}) • ${p.contributionMode}'
                            : 'Estimated Budget: ₹${p.targetAmount.toStringAsFixed(0)} • ${p.contributionMode}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (p.contributionMode == 'voluntaryContribution')
                        Builder(
                          builder: (context) {
                            final totalPledged = activeParts.fold<double>(
                              0.0,
                              (sum, part) =>
                                  sum +
                                  (part.pledgedAmount > 0
                                      ? part.pledgedAmount
                                      : (contribByUser[part.userId]
                                              ?.expectedAmount ??
                                          0.0)),
                            );
                            final progress = poolTotal > 0
                                ? (totalPledged / poolTotal).clamp(0.0, 1.0)
                                : 0.0;
                            final shortfall = (poolTotal - totalPledged)
                                .clamp(0.0, double.infinity);

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 12),
                                LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 8,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Pledged: ₹${totalPledged.toStringAsFixed(0)} / ₹${poolTotal.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      shortfall == 0 && poolTotal > 0
                                          ? 'Goal Reached!'
                                          : 'Shortfall ₹${shortfall.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: shortfall == 0 && poolTotal > 0
                                            ? context.palette.greenText
                                            : context.palette.orangeText,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 1. Interest & Confirmation
              _SectionHeader(
                title: '1. Interest & Confirmation',
                trailing: Builder(
                  builder: (btnCtx) => IconButton(
                    tooltip: 'Share Interest & Confirmation',
                    onPressed: () => shareCardAsPng(
                      originContext: btnCtx,
                      card: _InterestConfirmationShareCard(
                        societyName: societyName,
                        campaignTitle: p.title,
                        interestedCount: interestedCount,
                        maybeCount: maybeCount,
                        confirmedCount: confirmedParts.length,
                        isVoluntary:
                            p.contributionMode == 'voluntaryContribution',
                        totalPledged: activeParts.fold<double>(
                          0.0,
                          (sum, part) =>
                              sum +
                              (part.pledgedAmount > 0
                                  ? part.pledgedAmount
                                  : (contribByUser[part.userId]
                                          ?.expectedAmount ??
                                      0.0)),
                        ),
                        poolTotal: poolTotal,
                        participants: activeParts,
                        contribByUser: contribByUser,
                      ),
                      fileName: 'interest_confirmation.png',
                      subject: '${p.title} - Interest & Confirmation',
                      fallbackText:
                          '${p.title} - Interest & Confirmation\n'
                          'Society: $societyName\n'
                          'Interest: $interestedCount\n'
                          'Maybe: $maybeCount\n'
                          'Confirmed: ${confirmedParts.length}',
                    ),
                    icon: const Icon(Icons.share_outlined),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$interestedCount interested • $maybeCount maybe • ${confirmedParts.length} confirmed',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              if (!isTerminal && profile != null)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (myPart?.isInterested ?? false)
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 42)),
                        onPressed: () =>
                            handleResponse('interested', 'Interested'),
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Interested'),
                      )
                    else
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 42)),
                        onPressed: () =>
                            handleResponse('interested', 'Interested'),
                        child: const Text('Interested'),
                      ),
                    if (myPart?.isMaybe ?? false)
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 42)),
                        onPressed: () => handleResponse('maybe', 'Maybe'),
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Maybe'),
                      )
                    else
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 42)),
                        onPressed: () => handleResponse('maybe', 'Maybe'),
                        child: const Text('Maybe'),
                      ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42)),
                      onPressed: () =>
                          handleResponse('confirmed', 'Confirmed'),
                      child: const Text('Confirm Participation'),
                    ),
                    if (p.contributionMode == 'voluntaryContribution' &&
                        myPart != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 42)),
                        onPressed: () => _pledgeAmountDialog(
                          context,
                          ref,
                          communityId,
                          p.purchaseId,
                          profile.userId,
                          myPart.pledgedAmount,
                        ),
                        icon: const Icon(Icons.volunteer_activism_outlined,
                            size: 18),
                        label: Text(
                          myPart.pledgedAmount > 0
                              ? 'Pledged ₹${myPart.pledgedAmount.toStringAsFixed(0)}'
                              : 'Pledge Amount',
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 24),

              // 2. Vendor Quotations
              _SectionHeader(
                title: '2. Vendor Quotations (${quotes.length})',
                trailing: (quotes.isNotEmpty || isOrganizer)
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (quotes.isNotEmpty)
                            Builder(
                              builder: (btnCtx) => IconButton(
                                tooltip: 'Share Vendor Quotations',
                                onPressed: () => shareCardAsPng(
                                  originContext: btnCtx,
                                  card: _VendorQuotationsShareCard(
                                    societyName: societyName,
                                    campaignTitle: p.title,
                                    quotes: quotes,
                                  ),
                                  fileName: 'vendor_quotations.png',
                                  subject: '${p.title} - Vendor Quotations',
                                ),
                                icon: const Icon(Icons.share_outlined),
                              ),
                            ),
                          if (isOrganizer && !isTerminal)
                            TextButton.icon(
                              onPressed: () => _addQuoteDialog(
                                context,
                                ref,
                                communityId,
                                p.purchaseId,
                                uid!,
                              ),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Quote'),
                            ),
                        ],
                      )
                    : null,
              ),
              const SizedBox(height: 8),
              if (quotes.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No vendor quotations added yet.'),
                  ),
                )
              else
                ...quotes.map(
                  (q) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    q.providerName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                                Text(
                                  '₹${q.totalEstimate.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Unit: ₹${q.pricePerUnit.toStringAsFixed(0)}'
                              '${q.notes.isNotEmpty ? ' • ${q.notes}' : ''}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                if (q.isSelected)
                                  StatusChip(
                                    label: 'SELECTED',
                                    color: context.palette.green,
                                    backgroundColor:
                                        context.palette.greenPastel,
                                    textColor: context.palette.greenText,
                                  ),
                                const Spacer(),
                                if (isOrganizer && !isTerminal && !q.isSelected)
                                  FilledButton.tonal(
                                    style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 36)),
                                    onPressed: () => repo.selectQuotation(
                                      communityId: communityId,
                                      purchaseId: p.purchaseId,
                                      quotation: q,
                                      allQuotations: quotes,
                                    ),
                                    child: const Text('Select & Finalize'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              // 3. Confirmed Participants & Payments
              _SectionHeader(
                title:
                    '3. Confirmed Participants & Payments (${confirmedParts.length})',
                trailing: confirmedParts.isEmpty
                    ? null
                    : Builder(
                        builder: (btnCtx) => IconButton(
                          tooltip: 'Share Confirmed Participants',
                          onPressed: () => shareCardAsPng(
                            originContext: btnCtx,
                            card: _ConfirmedParticipantsShareCard(
                              societyName: societyName,
                              campaignTitle: p.title,
                              participants: confirmedParts,
                              contribByUser: contribByUser,
                              defaultExpected: perHead,
                              contributionMode: p.contributionMode,
                              poolTotal: poolTotal,
                              hasSelectedVendor:
                                  winningQuote != null ||
                                  p.selectedQuotationId != null,
                            ),
                            fileName: 'confirmed_participants.png',
                            subject:
                                '${p.title} - Confirmed Participants & Payments',
                          ),
                          icon: const Icon(Icons.share_outlined),
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.account_balance_wallet_outlined,
                          size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (p.payeeName ?? '').isNotEmpty
                                  ? 'Pay to: ${p.payeeName}'
                                  : 'Pay to: Not set yet',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            if ((p.payeePaymentDetails ?? '').isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                p.payeePaymentDetails!,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ] else if (winningQuote == null &&
                                p.selectedQuotationId == null) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Finalize a vendor quotation to set the payee.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (isOrganizer &&
                          !isTerminal &&
                          (winningQuote != null ||
                              p.selectedQuotationId != null))
                        TextButton(
                          onPressed: () => _setPayeeDialog(
                            context,
                            ref,
                            communityId,
                            p,
                          ),
                          child: Text(
                            (p.payeeName ?? '').isNotEmpty
                                ? 'Change'
                                : 'Set Payee',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (canConfirmPayments && !isTerminal) ...[
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () =>
                            context.push('/pooling/${p.purchaseId}/record'),
                        icon: const Icon(Icons.add_card),
                        label: const Text('Record Payment'),
                      ),
                    ),
                    if (isOrganizer) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => repo.closePurchase(
                            communityId: communityId,
                            purchaseId: p.purchaseId,
                            status: 'completed',
                          ),
                          child: const Text('Complete Pool'),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
              ],
              if (confirmedParts.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No confirmed participants yet.'),
                  ),
                )
              else ...[
                Builder(
                  builder: (context) {
                    final hasSelectedVendor =
                        winningQuote != null || p.selectedQuotationId != null;
                    var totalExpected = 0.0;
                    var totalPaid = 0.0;
                    for (final part in confirmedParts) {
                      final c = contribByUser[part.userId];
                      final expected =
                          _resolveExpected(p, part, c, perHead);
                      totalExpected += expected;
                      final st = c?.paymentStatus;
                      if (st == 'paid' || st == 'partiallyPaid') {
                        totalPaid += c?.paidAmount ?? 0.0;
                      }
                    }
                    final totalDue =
                        (totalExpected - totalPaid).clamp(0.0, double.infinity);

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Total Share',
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                                Text(
                                  '₹${totalExpected.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Paid',
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                                Text(
                                  '₹${totalPaid.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: context.palette.greenText,
                                  ),
                                ),
                              ],
                            ),
                            if (hasSelectedVendor)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('Total Due',
                                      style:
                                          Theme.of(context).textTheme.bodySmall),
                                  Text(
                                    '₹${totalDue.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: totalDue > 0
                                          ? context.palette.orangeText
                                          : context.palette.greenText,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                ...confirmedParts.map((part) {
                  final hasSelectedVendor =
                      winningQuote != null || p.selectedQuotationId != null;
                  final c = contribByUser[part.userId];
                  final expected = _resolveExpected(p, part, c, perHead);
                  final rawPaid = c?.paidAmount ?? 0.0;
                  final payStatus = c?.paymentStatus ?? 'pending';
                  final isPendingConfirm = payStatus == 'pendingConfirmation';
                  final confirmedPaid =
                      (payStatus == 'paid' || payStatus == 'partiallyPaid')
                          ? rawPaid
                          : 0.0;
                  final due = hasSelectedVendor
                      ? (expected - confirmedPaid).clamp(0.0, double.infinity)
                      : 0.0;
                  final isCustomUnset =
                      p.contributionMode == 'customContribution' &&
                          expected == 0 &&
                          confirmedPaid == 0;
                  final isVoluntary =
                      p.contributionMode == 'voluntaryContribution';
                  final isMyRow = uid != null && part.userId == uid;

                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text(
                          part.displayName.isNotEmpty
                              ? part.displayName[0].toUpperCase()
                              : '?',
                        ),
                      ),
                      title: Text(part.displayName),
                      subtitle: Text(
                        isPendingConfirm
                            ? 'Marked ₹${rawPaid.toStringAsFixed(0)} (${c?.paymentMethod ?? 'UPI'}) • Awaiting confirmation'
                            : (isVoluntary
                                ? 'Pledged ₹${expected.toStringAsFixed(0)} • Paid ₹${confirmedPaid.toStringAsFixed(0)}'
                                : (!hasSelectedVendor
                                    ? 'Paid ₹${confirmedPaid.toStringAsFixed(0)} • Awaiting vendor selection'
                                    : (isCustomUnset
                                        ? 'Share not set • Paid ₹0'
                                        : 'Share ₹${expected.toStringAsFixed(0)} • Paid ₹${confirmedPaid.toStringAsFixed(0)} • Due ₹${due.toStringAsFixed(0)}'))),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusChip(
                            label: isPendingConfirm
                                ? 'PENDING CONFIRMATION'
                                : (!hasSelectedVendor
                                    ? 'AWAITING VENDOR'
                                    : (isCustomUnset
                                        ? 'UNSET'
                                        : (due > 0
                                            ? 'Due ₹${due.toStringAsFixed(0)}'
                                            : 'PAID'))),
                            color: (!hasSelectedVendor || isCustomUnset)
                                ? Theme.of(context).colorScheme.outline
                                : (isPendingConfirm
                                    ? context.palette.orange
                                    : (due == 0
                                        ? context.palette.green
                                        : context.palette.orange)),
                            backgroundColor: (!hasSelectedVendor || isCustomUnset)
                                ? Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHigh
                                : (isPendingConfirm
                                    ? context.palette.orangePastel
                                    : (due == 0
                                        ? context.palette.greenPastel
                                        : context.palette.orangePastel)),
                            textColor: (!hasSelectedVendor || isCustomUnset)
                                ? Theme.of(context).colorScheme.onSurfaceVariant
                                : (isPendingConfirm
                                    ? context.palette.orangeText
                                    : (due == 0
                                        ? context.palette.greenText
                                        : context.palette.orangeText)),
                          ),
                          if (isMyRow &&
                              !isTerminal &&
                              !isPendingConfirm &&
                              ((hasSelectedVendor && due > 0) ||
                                  (isVoluntary && confirmedPaid == 0)))
                            TextButton(
                              onPressed: () => _markPaidDialog(
                                context,
                                ref,
                                communityId,
                                p.purchaseId,
                                part,
                                expected,
                              ),
                              child: const Text('Mark Paid'),
                            ),
                          if (isOrganizer &&
                              !isTerminal &&
                              p.contributionMode == 'customContribution')
                            IconButton(
                              tooltip: 'Set Expected Share',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _setCustomShareDialog(
                                context,
                                ref,
                                communityId,
                                p.purchaseId,
                                part,
                                expected,
                              ),
                            ),
                          if (canConfirmPayments &&
                              !isTerminal &&
                              (isPendingConfirm || due > 0))
                            IconButton(
                              tooltip: 'Confirm Payment',
                              icon: const Icon(Icons.check_circle_outline),
                              onPressed: () => repo.confirmContribution(
                                communityId: communityId,
                                purchaseId: p.purchaseId,
                                targetUserId: part.userId,
                                expectedAmount: expected,
                                paidAmount:
                                    isPendingConfirm ? rawPaid : expected,
                                paymentMethod: c?.paymentMethod ?? 'UPI',
                                transactionReference:
                                    c?.transactionReference ?? '',
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          );
        },
      ),
    );
  }

  double _resolveExpected(
    GroupPurchase p,
    PoolParticipant part,
    Contribution? c,
    double perHead,
  ) {
    if (p.contributionMode == 'customContribution') {
      return c?.expectedAmount ?? 0.0;
    }
    if (p.contributionMode == 'voluntaryContribution') {
      return part.pledgedAmount > 0
          ? part.pledgedAmount
          : (c?.expectedAmount ?? 0.0);
    }
    return c?.expectedAmount ?? perHead;
  }

  Future<void> _markPaidDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    String purchaseId,
    PoolParticipant part,
    double expectedAmount,
  ) async {
    final amountCtrl = TextEditingController(
      text: expectedAmount > 0 ? expectedAmount.toStringAsFixed(0) : '',
    );
    final refCtrl = TextEditingController();
    var method = 'UPI';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Mark Payment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount Paid (₹)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: method,
                  decoration:
                      const InputDecoration(labelText: 'Payment Method'),
                  items: const [
                    DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                    DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                    DropdownMenuItem(
                        value: 'Bank Transfer', child: Text('Bank Transfer')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => method = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Transaction Reference (optional)',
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
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );

    final paidAmount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (ok == true && paidAmount > 0) {
      await ref
          .read(poolingEquipmentRepositoryProvider)
          .markPaymentPendingConfirmation(
            communityId: communityId,
            purchaseId: purchaseId,
            userId: part.userId,
            displayName: part.displayName,
            expectedAmount: expectedAmount > 0 ? expectedAmount : paidAmount,
            paidAmount: paidAmount,
            paymentMethod: method,
            transactionReference: refCtrl.text,
          );
    }
  }

  Future<void> _pledgeAmountDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    String purchaseId,
    String userId,
    double currentPledge,
  ) async {
    final ctrl = TextEditingController(
      text: currentPledge > 0 ? currentPledge.toStringAsFixed(0) : '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pledge Contribution'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Planned Contribution Amount (₹)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save Pledge'),
          ),
        ],
      ),
    );
    final amount = double.tryParse(ctrl.text.trim());
    if (ok == true && amount != null && amount >= 0) {
      await ref.read(poolingEquipmentRepositoryProvider).setPledgedAmount(
            communityId: communityId,
            purchaseId: purchaseId,
            userId: userId,
            pledgedAmount: amount,
          );
    }
  }

  Future<void> _setCustomShareDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    String purchaseId,
    PoolParticipant part,
    double currentExpected,
  ) async {
    final ctrl = TextEditingController(
      text: currentExpected > 0 ? currentExpected.toStringAsFixed(0) : '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Set Share for ${part.displayName}'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Expected Amount (₹)'),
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
    );
    final amount = double.tryParse(ctrl.text.trim());
    if (ok == true && amount != null && amount >= 0) {
      await ref.read(poolingEquipmentRepositoryProvider).setExpectedShare(
            communityId: communityId,
            purchaseId: purchaseId,
            targetUserId: part.userId,
            expectedAmount: amount,
          );
    }
  }

  Future<void> _editCampaignSheet(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    GroupPurchase p,
  ) async {
    var category = GroupBuyCategory.fromId(p.category);
    var selectedGroupId = p.groupId;
    final playGroups = ref.read(playGroupsProvider).valueOrNull ?? const [];
    final myGroupIds = ref.read(myActivePlayGroupIdsProvider);
    final eligibleGroups =
        playGroups.where((g) => myGroupIds.contains(g.groupId)).toList();
    final titleCtrl = TextEditingController(text: p.title);
    final amountCtrl =
        TextEditingController(text: p.targetAmount.toStringAsFixed(0));
    final descCtrl = TextEditingController(text: p.description);
    var mode = p.contributionMode;
    var deadline = p.deadline ?? DateTime.now().add(const Duration(days: 7));
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Edit Campaign',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: eligibleGroups
                          .any((g) => g.groupId == selectedGroupId)
                      ? selectedGroupId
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
                    if (v != null) setSheetState(() => selectedGroupId = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<GroupBuyCategory>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: GroupBuyCategory.values
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(c.label),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setSheetState(() => category = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Item / Campaign Title',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Estimated Target / Market Total (₹)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: const [
                    'equalSplit',
                    'customContribution',
                    'voluntaryContribution',
                  ].contains(mode)
                      ? mode
                      : 'equalSplit',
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
                    if (v != null) setSheetState(() => mode = v);
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Deadline: ${DateFormat('dd MMM yyyy').format(deadline)}',
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: deadline,
                      firstDate: DateTime.now()
                          .subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setSheetState(() => deadline = picked);
                    }
                  },
                ),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Specifications & Description',
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final title = titleCtrl.text.trim();
                          final target =
                              double.tryParse(amountCtrl.text.trim()) ?? 0;
                          if (title.length < 3 || target <= 0) return;
                          setSheetState(() => saving = true);
                          try {
                            await ref
                                .read(poolingEquipmentRepositoryProvider)
                                .updatePurchase(
                                  communityId: communityId,
                                  purchaseId: p.purchaseId,
                                  groupId: selectedGroupId,
                                  category: category.id,
                                  title: title,
                                  description: descCtrl.text,
                                  targetAmount: target,
                                  contributionMode: mode,
                                  deadline: deadline,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                          } on AppException catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text(e.message)),
                              );
                            }
                          } finally {
                            if (ctx.mounted) {
                              setSheetState(() => saving = false);
                            }
                          }
                        },
                  child: const Text('Save Changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addQuoteDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    String purchaseId,
    String uid,
  ) async {
    final vendorCtrl = TextEditingController();
    final unitCtrl = TextEditingController();
    final totalCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Vendor Quotation'),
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
                  labelText: 'Warranty / Delivery Notes',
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
            child: const Text('Save'),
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

  Future<void> _setPayeeDialog(
    BuildContext context,
    WidgetRef ref,
    String communityId,
    GroupPurchase p,
  ) async {
    String? selectedUid = p.payeeUid;
    final nameCtrl = TextEditingController(text: p.payeeName ?? '');
    final detailsCtrl =
        TextEditingController(text: p.payeePaymentDetails ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, dialogRef, _) {
          final membersAsync = dialogRef.watch(communityMembersProvider);
          final members = (membersAsync.valueOrNull ?? const [])
              .where((m) => m.membershipStatus == 'active')
              .toList();

          return StatefulBuilder(
            builder: (ctx, setDialogState) => AlertDialog(
              title: const Text('Set Payee'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (membersAsync.isLoading)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: LinearProgressIndicator(),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue:
                              members.any((m) => m.userId == selectedUid)
                                  ? selectedUid
                                  : null,
                          decoration: const InputDecoration(
                            labelText: 'Select Payee User',
                          ),
                          items: members
                              .map(
                                (m) => DropdownMenuItem(
                                  value: m.userId,
                                  child: Text(
                                    '${m.displayName} (@${m.username})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            setDialogState(() {
                              selectedUid = v;
                              final match = members
                                  .where((m) => m.userId == v)
                                  .firstOrNull;
                              if (match != null) {
                                nameCtrl.text = match.displayName;
                              }
                            });
                          },
                        ),
                      ),
                    TextField(
                      controller: nameCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Payee Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: detailsCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'UPI ID / Phone / Bank Details',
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
                  child: const Text('Save'),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await ref.read(poolingEquipmentRepositoryProvider).setPayee(
            communityId: communityId,
            purchaseId: p.purchaseId,
            payeeUid: selectedUid,
            payeeName: nameCtrl.text,
            payeePaymentDetails: detailsCtrl.text,
          );
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

// Off-screen Share Cards rendered to PNG
class _InterestConfirmationShareCard extends StatelessWidget {
  const _InterestConfirmationShareCard({
    required this.societyName,
    required this.campaignTitle,
    required this.interestedCount,
    required this.maybeCount,
    required this.confirmedCount,
    this.isVoluntary = false,
    this.totalPledged = 0,
    this.poolTotal = 0,
    this.participants = const [],
    this.contribByUser = const {},
  });

  final String societyName;
  final String campaignTitle;
  final int interestedCount;
  final int maybeCount;
  final int confirmedCount;
  final bool isVoluntary;
  final double totalPledged;
  final double poolTotal;
  final List<PoolParticipant> participants;
  final Map<String, Contribution> contribByUser;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$societyName • SocietyPlay',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.blueGrey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              campaignTitle,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              'Interest & Confirmation',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.black54,
                  ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _ShareStatTile(
                    label: 'Interest',
                    count: interestedCount,
                    color: Colors.blue.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ShareStatTile(
                    label: 'Maybe',
                    count: maybeCount,
                    color: Colors.orange.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ShareStatTile(
                    label: 'Confirmed',
                    count: confirmedCount,
                    color: Colors.green.shade700,
                  ),
                ),
              ],
            ),
            if (isVoluntary) ...[
              const SizedBox(height: 12),
              Text(
                'Total Pledged: ₹${totalPledged.toStringAsFixed(0)} / ₹${poolTotal.toStringAsFixed(0)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.black87,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              ...participants.map((part) {
                final pledged = part.pledgedAmount > 0
                    ? part.pledgedAmount
                    : (contribByUser[part.userId]?.expectedAmount ?? 0.0);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${part.displayName} (${part.participationStatus})',
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Text(
                        'Pledged ₹${pledged.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShareStatTile extends StatelessWidget {
  const _ShareStatTile({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _VendorQuotationsShareCard extends StatelessWidget {
  const _VendorQuotationsShareCard({
    required this.societyName,
    required this.campaignTitle,
    required this.quotes,
  });

  final String societyName;
  final String campaignTitle;
  final List<VendorQuotation> quotes;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$societyName • SocietyPlay',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.blueGrey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              '$campaignTitle — Vendor Quotations',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
            ),
            const SizedBox(height: 12),
            ...quotes.map(
              (q) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${q.providerName}${q.isSelected ? ' (Selected)' : ''}',
                        style: const TextStyle(
                          color: Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '₹${q.totalEstimate.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmedParticipantsShareCard extends StatelessWidget {
  const _ConfirmedParticipantsShareCard({
    required this.societyName,
    required this.campaignTitle,
    required this.participants,
    required this.contribByUser,
    required this.defaultExpected,
    required this.contributionMode,
    required this.poolTotal,
    required this.hasSelectedVendor,
  });

  final String societyName;
  final String campaignTitle;
  final List<PoolParticipant> participants;
  final Map<String, Contribution> contribByUser;
  final double defaultExpected;
  final String contributionMode;
  final double poolTotal;
  final bool hasSelectedVendor;

  @override
  Widget build(BuildContext context) {
    final isVoluntary = contributionMode == 'voluntaryContribution';
    final totalPledged = isVoluntary
        ? participants.fold<double>(
            0.0,
            (sum, part) =>
                sum +
                (part.pledgedAmount > 0
                    ? part.pledgedAmount
                    : (contribByUser[part.userId]?.expectedAmount ?? 0.0)),
          )
        : 0.0;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$societyName • SocietyPlay',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.blueGrey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              '$campaignTitle — Confirmed Participants',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
            ),
            if (isVoluntary) ...[
              const SizedBox(height: 4),
              Text(
                'Total Pledged: ₹${totalPledged.toStringAsFixed(0)} / ₹${poolTotal.toStringAsFixed(0)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
            const SizedBox(height: 12),
            ...participants.map((part) {
              final c = contribByUser[part.userId];
              final paid = c?.paidAmount ?? 0.0;
              final expected = isVoluntary
                  ? (part.pledgedAmount > 0
                      ? part.pledgedAmount
                      : (c?.expectedAmount ?? 0.0))
                  : (contributionMode == 'customContribution'
                      ? (c?.expectedAmount ?? 0.0)
                      : (c?.expectedAmount ?? defaultExpected));
              final due = (expected - paid).clamp(0.0, double.infinity);
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        part.displayName,
                        style: const TextStyle(color: Colors.black87),
                      ),
                    ),
                    Text(
                      isVoluntary
                          ? 'Pledged ₹${expected.toStringAsFixed(0)} • Paid ₹${paid.toStringAsFixed(0)}'
                          : (!hasSelectedVendor
                              ? 'Paid ₹${paid.toStringAsFixed(0)}'
                              : (due > 0
                                  ? 'Paid ₹${paid.toStringAsFixed(0)} • Due ₹${due.toStringAsFixed(0)}'
                                  : 'Paid ₹${paid.toStringAsFixed(0)} (Settled)')),
                      style: const TextStyle(
                        color: Colors.black54,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

Future<Uint8List> _captureWidgetPng(
  BuildContext context,
  Widget child,
) async {
  final boundaryKey = GlobalKey();
  final overlay = Overlay.of(context);
  final entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Transform.translate(
        offset: const Offset(100000, 0),
        child: Align(
          alignment: Alignment.topLeft,
          child: SingleChildScrollView(
            child: RepaintBoundary(
              key: boundaryKey,
              child: child,
            ),
          ),
        ),
      ),
    ),
  );

  overlay.insert(entry);
  WidgetsBinding.instance.scheduleFrame();
  try {
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('Failed to render share image.');
    }
    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Failed to encode share image.');
    }
    return byteData.buffer.asUint8List();
  } finally {
    entry.remove();
  }
}

class RecordContributionScreen extends ConsumerStatefulWidget {
  const RecordContributionScreen({super.key, required this.purchaseId});

  final String purchaseId;

  @override
  ConsumerState<RecordContributionScreen> createState() =>
      _RecordContributionScreenState();
}

class _RecordContributionScreenState
    extends ConsumerState<RecordContributionScreen> {
  final _expectedCtrl = TextEditingController();
  final _paidCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  String? _selectedUserId;
  String _method = 'UPI';
  bool _loading = false;

  @override
  void dispose() {
    _expectedCtrl.dispose();
    _paidCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final communityId = ref.read(activeCommunityIdProvider);
    if (communityId == null || _selectedUserId == null) return;
    setState(() => _loading = true);
    try {
      await ref.read(poolingEquipmentRepositoryProvider).confirmContribution(
            communityId: communityId,
            purchaseId: widget.purchaseId,
            targetUserId: _selectedUserId!,
            expectedAmount: double.tryParse(_expectedCtrl.text) ?? 0,
            paidAmount: double.tryParse(_paidCtrl.text) ?? 0,
            paymentMethod: _method,
            transactionReference: _refCtrl.text,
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
    final members = ref.watch(communityMembersProvider).valueOrNull ?? const [];
    final activeMembers =
        members.where((m) => m.membershipStatus == 'active').toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Record Payment')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              initialValue: _selectedUserId,
              decoration: const InputDecoration(labelText: 'Select Member'),
              items: activeMembers
                  .map(
                    (m) => DropdownMenuItem(
                      value: m.userId,
                      child: Text('${m.displayName} (@${m.username})'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _selectedUserId = v),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _expectedCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Expected Amount (₹)'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _paidCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Paid Amount (₹)'),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Payment Method'),
              items: const [
                DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                DropdownMenuItem(
                    value: 'Bank Transfer', child: Text('Bank Transfer')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _method = v);
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _refCtrl,
              decoration: const InputDecoration(
                labelText: 'Transaction Reference (optional)',
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: const Text('Confirm Payment'),
            ),
          ],
        ),
      ),
    );
  }
}
