import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/utils/validators.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/models/user_profile.dart';
import 'package:societyplay/data/repositories/providers.dart';

class CommunityDiscoveryScreen extends ConsumerWidget {
  const CommunityDiscoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membershipsAsync = ref.watch(userMembershipsProvider);
    final memberships = membershipsAsync.valueOrNull ?? const [];
    final activeMemberships =
        memberships.where((m) => m.membershipStatus == 'active').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Discover Communities'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan Invite QR',
            onPressed: () => context.push('/join/qr'),
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (activeMemberships.isNotEmpty) ...[
            SectionHeader(
              title: 'Your Communities',
              icon: Icons.verified_rounded,
              color: context.palette.purpleText,
              backgroundColor: context.palette.purplePastel,
            ),
            const SizedBox(height: 10),
            ...activeMemberships.map(
              (m) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  onTap: () async {
                    final uid = ref.read(authStateProvider).valueOrNull?.uid;
                    ref.read(selectedCommunityIdProvider.notifier).state =
                        m.communityId;
                    if (uid != null) {
                      await ref
                          .read(userRepositoryProvider)
                          .setLastActiveCommunity(
                            userId: uid,
                            communityId: m.communityId,
                            communityType: m.communityType,
                          );
                    }
                    if (context.mounted) context.go('/home');
                  },
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: TintedIconBadge(
                      icon: m.communityType == AppConstants.privateCommunity
                          ? Icons.sports_soccer_rounded
                          : Icons.apartment_rounded,
                      color: m.communityType == AppConstants.privateCommunity
                          ? context.palette.greenText
                          : context.palette.blueText,
                      backgroundColor:
                          m.communityType == AppConstants.privateCommunity
                              ? context.palette.greenPastel
                              : context.palette.bluePastel,
                    ),
                    title: Text(
                      m.communityName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(m.role.toUpperCase()),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          SectionHeader(
            title: 'Residential Societies',
            icon: Icons.apartment_rounded,
            color: context.palette.blueText,
            backgroundColor: context.palette.bluePastel,
          ),
          const SizedBox(height: 10),
          _ActionCard(
            icon: Icons.add_home_work_rounded,
            title: 'Create a Society',
            subtitle: 'Register your apartment society or gated community',
            color: context.palette.blueText,
            pastel: context.palette.bluePastel,
            onTap: () =>
                context.push('/community/create?type=residentialSociety'),
          ),
          const SizedBox(height: 10),
          _ActionCard(
            icon: Icons.search_rounded,
            title: 'Join a Society',
            subtitle: 'Search by name, locality, city, or enter society code',
            color: context.palette.tealText,
            pastel: context.palette.tealPastel,
            onTap: () => context.push('/join/search'),
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Private Play Communities',
            icon: Icons.sports_cricket_rounded,
            color: context.palette.greenText,
            backgroundColor: context.palette.greenPastel,
          ),
          const SizedBox(height: 10),
          _ActionCard(
            icon: Icons.group_add_rounded,
            title: 'Create a Private Play Community',
            subtitle: 'Start a local cricket, football, or badminton club',
            color: context.palette.greenText,
            pastel: context.palette.greenPastel,
            onTap: () =>
                context.push('/community/create?type=privateCommunity'),
          ),
          const SizedBox(height: 10),
          _ActionCard(
            icon: Icons.qr_code_scanner_rounded,
            title: 'Join with Code or QR',
            subtitle: 'Enter an invite code or scan a community QR code',
            color: context.palette.orangeText,
            pastel: context.palette.orangePastel,
            onTap: () => context.push('/join/code'),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.pastel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color pastel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      onTap: onTap,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: TintedIconBadge(
          icon: icon,
          color: color,
          backgroundColor: pastel,
          circular: true,
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class CreateCommunityScreen extends ConsumerStatefulWidget {
  const CreateCommunityScreen({
    super.key,
    this.initialType = AppConstants.residentialSociety,
  });

  final String initialType;

  @override
  ConsumerState<CreateCommunityScreen> createState() =>
      _CreateCommunityScreenState();
}

class _CreateCommunityScreenState extends ConsumerState<CreateCommunityScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _localityCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _countryCtrl = TextEditingController(text: AppConstants.defaultCountry);
  final _blocksCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  late String _communityType;
  String _societyType = 'apartmentSociety';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _communityType = widget.initialType;
    if (_communityType == AppConstants.privateCommunity) {
      _societyType = 'privatePlay';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _localityCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _countryCtrl.dispose();
    _blocksCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final blocks = _blocksCtrl.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final result = await ref.read(societyRepositoryProvider).createCommunity(
            name: _nameCtrl.text,
            communityType: _communityType,
            societyType: _communityType == AppConstants.privateCommunity
                ? 'privatePlay'
                : _societyType,
            address: _addressCtrl.text,
            locality: _localityCtrl.text,
            city: _cityCtrl.text,
            state: _stateCtrl.text,
            country: _countryCtrl.text,
            description: _descCtrl.text,
            blocks: blocks,
          );

      ref.read(selectedCommunityIdProvider.notifier).state = result.communityId;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Community created! Code: ${result.code}')),
        );
        context.go('/home');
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
    final isResidential = _communityType == AppConstants.residentialSociety;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isResidential ? 'Create Society' : 'Create Play Community',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: AppConstants.residentialSociety,
                    label: Text('Residential Society'),
                  ),
                  ButtonSegment(
                    value: AppConstants.privateCommunity,
                    label: Text('Private Play'),
                  ),
                ],
                selected: {_communityType},
                onSelectionChanged: (s) =>
                    setState(() => _communityType = s.first),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: isResidential ? 'Society Name' : 'Community Name',
                ),
                validator: (v) => Validators.requiredText(v, 'Name', minLength: 3),
              ),
              const SizedBox(height: 14),
              if (isResidential) ...[
                DropdownButtonFormField<String>(
                  initialValue: _societyType,
                  decoration: const InputDecoration(labelText: 'Society Type'),
                  items: AppConstants.societyTypes
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(AppConstants.societyTypeLabel(t)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _societyType = v);
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _localityCtrl,
                decoration: const InputDecoration(labelText: 'Locality / Area'),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _cityCtrl,
                      decoration: const InputDecoration(labelText: 'City'),
                      validator: (v) => Validators.requiredText(v, 'City'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _stateCtrl,
                      decoration: const InputDecoration(labelText: 'State'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _countryCtrl,
                decoration: const InputDecoration(labelText: 'Country'),
              ),
              if (isResidential) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _blocksCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Blocks / Towers (comma-separated, optional)',
                    hintText: 'e.g. A, B, C, Tower 1',
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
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
                    : const Text('Create Community'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MyCommunitiesScreen extends ConsumerWidget {
  const MyCommunitiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membershipsAsync = ref.watch(userMembershipsProvider);
    final activeId = ref.watch(activeCommunityIdProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Communities'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/discover'),
          ),
        ],
      ),
      body: AsyncValueWidget<List<UserMembership>>(
        value: membershipsAsync,
        onRetry: () => ref.invalidate(userMembershipsProvider),
        data: (list) {
          if (list.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.apartment_outlined,
              title: 'No Communities Yet',
              subtitle: 'Create or join a residential society or play club.',
              actionLabel: 'Discover Communities',
              onAction: () => context.push('/discover'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (ctx, idx) {
              final m = list[idx];
              final isSelected = m.communityId == activeId;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Icon(
                      m.communityType == AppConstants.privateCommunity
                          ? Icons.sports_soccer
                          : Icons.apartment,
                    ),
                  ),
                  title: Text(m.communityName),
                  subtitle: Text('${m.role.toUpperCase()} • ${m.membershipStatus}'),
                  trailing: isSelected
                      ? StatusChip(
                          label: 'Active',
                          color: context.palette.green,
                          backgroundColor: context.palette.greenPastel,
                          textColor: context.palette.greenText,
                        )
                      : const Icon(Icons.swap_horiz),
                  onTap: () async {
                    final uid = ref.read(authStateProvider).valueOrNull?.uid;
                    ref.read(selectedCommunityIdProvider.notifier).state =
                        m.communityId;
                    if (uid != null) {
                      await ref.read(userRepositoryProvider).setLastActiveCommunity(
                            userId: uid,
                            communityId: m.communityId,
                            communityType: m.communityType,
                          );
                    }
                    if (context.mounted) context.go('/home');
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

void showCommunitySwitcherSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final memberships =
            ref.watch(userMembershipsProvider).valueOrNull ?? const [];
        final activeId = ref.watch(activeCommunityIdProvider);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text(
                  'Switch Community',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.push('/discover');
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Join / Create'),
                ),
              ),
              ...memberships.map(
                (m) => ListTile(
                  leading: Icon(
                    m.communityType == AppConstants.privateCommunity
                        ? Icons.sports_soccer
                        : Icons.apartment,
                  ),
                  title: Text(m.communityName),
                  subtitle: Text(m.role),
                  trailing: m.communityId == activeId
                      ? Icon(Icons.check_circle, color: context.palette.green)
                      : null,
                  onTap: () async {
                    final uid = ref.read(authStateProvider).valueOrNull?.uid;
                    ref.read(selectedCommunityIdProvider.notifier).state =
                        m.communityId;
                    if (uid != null) {
                      await ref
                          .read(userRepositoryProvider)
                          .setLastActiveCommunity(
                            userId: uid,
                            communityId: m.communityId,
                            communityType: m.communityType,
                          );
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    ),
  );
}
