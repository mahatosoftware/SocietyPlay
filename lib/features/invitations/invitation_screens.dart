import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/community.dart';
import 'package:societyplay/data/repositories/providers.dart';

class InvitationManagementScreen extends ConsumerWidget {
  const InvitationManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityId = ref.watch(activeCommunityIdProvider);
    final community = ref.watch(activeCommunityProvider).valueOrNull;
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final invAsync = ref.watch(communityInvitationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Invitations')),
      floatingActionButton: (communityId != null && uid != null)
          ? FloatingActionButton.extended(
              onPressed: () async {
                final inv = await ref
                    .read(societyRepositoryProvider)
                    .createInvitation(
                      communityId: communityId,
                      createdBy: uid,
                      invitationType: (community?.isPrivatePlay ?? false)
                          ? 'privateCommunity'
                          : 'society',
                      approvalRequired:
                          community?.approvalMode == 'adminApproval',
                    );
                if (context.mounted) {
                  context.push('/invitations/qr/${inv.invitationId}');
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('New Invite'),
            )
          : null,
      body: communityId == null
          ? const SizedBox.shrink()
          : AsyncValueWidget<List<Invitation>>(
              value: invAsync,
              onRetry: () => ref.invalidate(communityInvitationsProvider),
              data: (list) {
                if (list.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.link_off,
                    title: 'No Invitations Yet',
                    subtitle: 'Create an invite link or QR code for residents.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final inv = list[i];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.qr_code_2),
                        title: Text('Invite (${inv.invitationType})'),
                        subtitle: Text(
                          'Uses: ${inv.currentUses}/${inv.maxUses} • ${inv.status}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.qr_code),
                              onPressed: () => context
                                  .push('/invitations/qr/${inv.invitationId}'),
                            ),
                            if (inv.status == 'active')
                              IconButton(
                                icon: const Icon(Icons.block),
                                onPressed: () => ref
                                    .read(societyRepositoryProvider)
                                    .revokeInvitation(
                                      communityId,
                                      inv.invitationId,
                                    ),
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

class InvitationQrCodeScreen extends ConsumerWidget {
  const InvitationQrCodeScreen({super.key, required this.invitationId});

  final String invitationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final community = ref.watch(activeCommunityProvider).valueOrNull;
    final invitations =
        ref.watch(communityInvitationsProvider).valueOrNull ?? const [];
    final inv =
        invitations.where((i) => i.invitationId == invitationId).firstOrNull;

    if (inv == null || community == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Invitation QR')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Invitation QR Code')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              community.name,
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text('Society Code: ${community.code}'),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: QrImageView(
                data: inv.shareUri,
                size: 220,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () {
                SharePlus.instance.share(
                  ShareParams(
                    text: 'Join ${community.name} on SocietyPlay!\n'
                        'Code: ${community.code}\n'
                        'Invite Link: ${inv.shareUri}',
                  ),
                );
              },
              icon: const Icon(Icons.share),
              label: const Text('Share Invitation Link'),
            ),
          ],
        ),
      ),
    );
  }
}

class InviteHandlerScreen extends ConsumerStatefulWidget {
  const InviteHandlerScreen({
    super.key,
    required this.communityId,
    required this.invitationId,
  });

  final String communityId;
  final String invitationId;

  @override
  ConsumerState<InviteHandlerScreen> createState() =>
      _InviteHandlerScreenState();
}

class _InviteHandlerScreenState extends ConsumerState<InviteHandlerScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _redeem());
  }

  Future<void> _redeem() async {
    if (widget.communityId.isEmpty || widget.invitationId.isEmpty) {
      if (mounted) context.go('/discover');
      return;
    }
    setState(() => _error = null);
    try {
      final res = await ref.read(societyRepositoryProvider).redeemInvitation(
            communityId: widget.communityId,
            invitationId: widget.invitationId,
          );
      if (!mounted) return;
      final status = res['status'] as String?;
      if (status == 'approved' || status == 'already_member') {
        ref.read(selectedCommunityIdProvider.notifier).state =
            widget.communityId;
        context.go('/home');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invitation redeemed! Pending admin approval.'),
          ),
        );
        context.go('/join/details/${widget.communityId}');
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Joining Community')),
      body: _error != null
          ? ErrorStateWidget(
              message: _error!,
              onRetry: _redeem,
            )
          : const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Validating invitation link...'),
                ],
              ),
            ),
    );
  }
}
