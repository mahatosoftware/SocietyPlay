import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/community.dart';
import 'package:societyplay/data/repositories/providers.dart';

class SocietySearchScreen extends ConsumerStatefulWidget {
  const SocietySearchScreen({super.key});

  @override
  ConsumerState<SocietySearchScreen> createState() =>
      _SocietySearchScreenState();
}

class _SocietySearchScreenState extends ConsumerState<SocietySearchScreen> {
  final _queryCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  List<Community> _results = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(societyRepositoryProvider).searchCommunities(
            query: _queryCtrl.text,
            city: _cityCtrl.text,
          );
      if (mounted) setState(() => _results = list);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search Communities')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _queryCtrl,
                  decoration: InputDecoration(
                    labelText: 'Society Name, Code, or Locality',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: _search,
                    ),
                  ),
                  onSubmitted: (_) => _search(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _cityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Filter by City (optional)',
                    prefixIcon: Icon(Icons.location_city),
                  ),
                  onSubmitted: (_) => _search(),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? ErrorStateWidget(message: _error!, onRetry: _search)
                    : _results.isEmpty
                        ? const EmptyStateWidget(
                            icon: Icons.search_off,
                            title: 'No Communities Found',
                            subtitle: 'Try a different name, locality, or code.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: _results.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final c = _results[i];
                              return Card(
                                child: ListTile(
                                  leading: CircleAvatar(
                                    child: Text(
                                      c.name.isNotEmpty
                                          ? c.name[0].toUpperCase()
                                          : 'S',
                                    ),
                                  ),
                                  title: Text(c.name),
                                  subtitle: Text(
                                    '${c.locality.isNotEmpty ? '${c.locality}, ' : ''}${c.city} • Code: ${c.code}'
                                    '${c.settings.memberCountPublic ? ' • ${c.memberCount} members' : ''}',
                                  ),
                                  trailing: TextButton(
                                    onPressed: () =>
                                        context.push('/join/details/${c.communityId}'),
                                    child: const Text('View'),
                                  ),
                                  onTap: () =>
                                      context.push('/join/details/${c.communityId}'),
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

class SocietyDetailsScreen extends ConsumerWidget {
  const SocietyDetailsScreen({super.key, required this.communityId});

  final String communityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final communityAsync = ref.watch(communityByIdProvider(communityId));
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final myReqAsync = uid == null
        ? const AsyncValue<List<JoinRequest>>.data([])
        : ref.watch(
            userJoinRequestsProvider((communityId: communityId, itemId: uid)),
          );

    return Scaffold(
      appBar: AppBar(title: const Text('Community Details')),
      body: AsyncValueWidget<Community?>(
        value: communityAsync,
        data: (c) {
          if (c == null) {
            return const EmptyStateWidget(
              icon: Icons.error_outline,
              title: 'Community Not Found',
              subtitle: 'This community may have been removed.',
            );
          }
          final requests = myReqAsync.valueOrNull ?? const [];
          final pendingReq =
              requests.where((r) => r.status == 'pending').firstOrNull;

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.name,
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                            ),
                            StatusChip(
                              label: c.status.toUpperCase(),
                              color: c.status == 'verified'
                                  ? context.palette.green
                                  : context.palette.orange,
                              backgroundColor: c.status == 'verified'
                                  ? context.palette.greenPastel
                                  : context.palette.orangePastel,
                              textColor: c.status == 'verified'
                                  ? context.palette.greenText
                                  : context.palette.orangeText,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Code: ${c.code}'),
                        if (c.address.isNotEmpty) Text(c.address),
                        Text('${c.locality}, ${c.city}, ${c.state}'),
                        if (c.settings.memberCountPublic) ...[
                          const SizedBox(height: 8),
                          Text('${c.memberCount} Active Members'),
                        ],
                        if (c.description.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(c.description),
                        ],
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (pendingReq != null)
                  FilledButton.tonal(
                    onPressed: () => context.push(
                      '/join/pending/${c.communityId}/${pendingReq.requestId}',
                    ),
                    child: const Text('View Pending Request Status'),
                  )
                else
                  FilledButton(
                    onPressed: () =>
                        context.push('/join/request/${c.communityId}'),
                    child: const Text('Request to Join'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class JoinByCodeScreen extends ConsumerStatefulWidget {
  const JoinByCodeScreen({super.key});

  @override
  ConsumerState<JoinByCodeScreen> createState() => _JoinByCodeScreenState();
}

class _JoinByCodeScreenState extends ConsumerState<JoinByCodeScreen> {
  final _codeCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() => _loading = true);
    try {
      final c = await ref.read(societyRepositoryProvider).findByCode(code);
      if (!mounted) return;
      if (c == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No community found for that code.')),
        );
      } else {
        context.push('/join/details/${c.communityId}');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Join by Code')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Enter the unique community code (e.g. GVAP782):'),
            const SizedBox(height: 16),
            TextField(
              controller: _codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Community Code',
                prefixIcon: Icon(Icons.pin_outlined),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _loading ? null : _lookup,
              child: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Find Community'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => context.push('/join/qr'),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan QR Code Instead'),
            ),
          ],
        ),
      ),
    );
  }
}

class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key});

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> {
  bool _handled = false;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;
    _handled = true;

    try {
      final uri = Uri.tryParse(raw);
      if (uri != null &&
          uri.scheme == 'societyplay' &&
          uri.queryParameters['c'] != null &&
          uri.queryParameters['i'] != null) {
        final communityId = uri.queryParameters['c']!;
        final invitationId = uri.queryParameters['i']!;
        final res = await ref.read(societyRepositoryProvider).redeemInvitation(
              communityId: communityId,
              invitationId: invitationId,
            );
        if (!mounted) return;
        final status = res['status'] as String?;
        if (status == 'approved' || status == 'already_member') {
          ref.read(selectedCommunityIdProvider.notifier).state = communityId;
          context.go('/home');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Invitation redeemed! Pending admin approval.'),
            ),
          );
          context.go('/join/details/$communityId');
        }
        return;
      }

      // Fallback: treat as community code
      final c = await ref.read(societyRepositoryProvider).findByCode(raw);
      if (!mounted) return;
      if (c != null) {
        context.go('/join/details/${c.communityId}');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid QR code.')),
        );
        _handled = false;
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
        _handled = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Invite QR Code')),
      body: MobileScanner(onDetect: _onDetect),
    );
  }
}

class JoinRequestFormScreen extends ConsumerStatefulWidget {
  const JoinRequestFormScreen({super.key, required this.communityId});

  final String communityId;

  @override
  ConsumerState<JoinRequestFormScreen> createState() =>
      _JoinRequestFormScreenState();
}

class _JoinRequestFormScreenState extends ConsumerState<JoinRequestFormScreen> {
  final _blockCtrl = TextEditingController();
  final _flatCtrl = TextEditingController();
  String _memberType = 'resident';
  bool _loading = false;

  @override
  void dispose() {
    _blockCtrl.dispose();
    _flatCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      final status = await ref.read(societyRepositoryProvider).submitJoinRequest(
            communityId: widget.communityId,
            block: _blockCtrl.text,
            flatNumber: _flatCtrl.text,
            memberType: _memberType,
          );
      if (!mounted) return;
      if (status == 'approved') {
        ref.read(selectedCommunityIdProvider.notifier).state = widget.communityId;
        context.go('/home');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Join request submitted!')),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Join Request')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _memberType,
              decoration: const InputDecoration(labelText: 'Member Type'),
              items: const [
                DropdownMenuItem(value: 'resident', child: Text('Resident / Owner')),
                DropdownMenuItem(value: 'tenant', child: Text('Tenant')),
                DropdownMenuItem(value: 'family', child: Text('Family Member')),
                DropdownMenuItem(value: 'player', child: Text('Play Club Member')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _memberType = v);
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _blockCtrl,
              decoration: const InputDecoration(
                labelText: 'Block / Tower (optional)',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _flatCtrl,
              decoration: const InputDecoration(
                labelText: 'Flat / House Number (optional)',
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Submit Join Request'),
            ),
          ],
        ),
      ),
    );
  }
}

class PendingRequestStatusScreen extends ConsumerWidget {
  const PendingRequestStatusScreen({
    super.key,
    required this.communityId,
    required this.requestId,
  });

  final String communityId;
  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pending Request')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TintedIconBadge(
              icon: Icons.hourglass_top_rounded,
              color: context.palette.orangeText,
              backgroundColor: context.palette.orangePastel,
              circular: true,
              size: 76,
              iconSize: 38,
            ),
            const SizedBox(height: 16),
            Text(
              'Awaiting Admin Approval',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            const Text(
              'Community admins have been notified. You will receive a notification once reviewed.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            OutlinedButton(
              onPressed: () async {
                await ref
                    .read(societyRepositoryProvider)
                    .cancelJoinRequest(communityId, requestId);
                if (context.mounted) context.pop();
              },
              child: const Text('Cancel Request'),
            ),
          ],
        ),
      ),
    );
  }
}
