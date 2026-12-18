import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:societyplay/core/constants/role_permissions.dart';
import 'package:societyplay/data/models/app_notification.dart';
import 'package:societyplay/data/models/community.dart';
import 'package:societyplay/data/models/equipment_circulation_models.dart';
import 'package:societyplay/data/models/pooling_equipment_models.dart';
import 'package:societyplay/data/models/sports_models.dart';
import 'package:societyplay/data/models/user_profile.dart';
import 'package:societyplay/data/repositories/auth_repository.dart';
import 'package:societyplay/data/repositories/equipment_circulation_repository.dart';
import 'package:societyplay/data/repositories/notification_repository.dart';
import 'package:societyplay/data/repositories/pooling_equipment_repository.dart';
import 'package:societyplay/data/repositories/society_repository.dart';
import 'package:societyplay/data/repositories/sports_repository.dart';
import 'package:societyplay/data/repositories/user_repository.dart';
import 'package:societyplay/data/services/equipment_analytics_engine.dart';
import 'package:societyplay/data/services/messaging_service.dart';

// Services
final messagingServiceProvider = Provider<MessagingService>(
  (ref) => MessagingService(),
);

// Repositories
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(),
);
final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(),
);
final societyRepositoryProvider = Provider<SocietyRepository>(
  (ref) => SocietyRepository(),
);
final sportsRepositoryProvider = Provider<SportsRepository>(
  (ref) => SportsRepository(),
);
final poolingEquipmentRepositoryProvider = Provider<PoolingEquipmentRepository>(
  (ref) => PoolingEquipmentRepository(),
);
final equipmentCirculationRepositoryProvider =
    Provider<EquipmentCirculationRepository>(
  (ref) => EquipmentCirculationRepository(
    notificationRepository: ref.watch(notificationRepositoryProvider),
  ),
);
final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(),
);

// Auth & User State
final pendingInviteProvider =
    StateProvider<({String communityId, String invitationId})?>((ref) => null);

final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

final userProfileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return const Stream.empty();
  return ref.watch(userRepositoryProvider).watchProfile(user.uid);
});

final userMembershipsProvider = StreamProvider<List<UserMembership>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return const Stream.empty();
  return ref.watch(userRepositoryProvider).watchUserMemberships(user.uid);
});

// Active Community Context
final selectedCommunityIdProvider = StateProvider<String?>((ref) => null);

final activeCommunityIdProvider = Provider<String?>((ref) {
  final selected = ref.watch(selectedCommunityIdProvider);
  final memberships = ref.watch(userMembershipsProvider).valueOrNull ?? const [];
  final active = memberships.where((m) => m.membershipStatus == 'active');

  if (selected != null && active.any((m) => m.communityId == selected)) {
    return selected;
  }

  final profile = ref.watch(userProfileProvider).valueOrNull;
  final lastId = profile?.lastActiveCommunityId;
  if (lastId != null && active.any((m) => m.communityId == lastId)) {
    return lastId;
  }
  return active.isNotEmpty ? active.first.communityId : selected;
});

final activeCommunityProvider = StreamProvider<Community?>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(null);
  return ref.watch(societyRepositoryProvider).watchCommunity(id);
});

final currentCommunityMemberProvider = StreamProvider<CommunityMember?>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  final user = ref.watch(authStateProvider).valueOrNull;
  if (id == null || user == null) return Stream.value(null);
  return ref.watch(societyRepositoryProvider).watchMyMembership(id, user.uid);
});

final currentCommunityRoleProvider = Provider<CommunityRole>((ref) {
  final member = ref.watch(currentCommunityMemberProvider).valueOrNull;
  if (member == null || member.membershipStatus != 'active') {
    return CommunityRole.guest;
  }
  return CommunityRole.fromString(member.role);
});

// Community-Scoped Streams
final communityMembersProvider = StreamProvider<List<CommunityMember>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref.watch(societyRepositoryProvider).watchMembers(id);
});

final pendingJoinRequestsProvider = StreamProvider<List<JoinRequest>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref.watch(societyRepositoryProvider).watchPendingJoinRequests(id);
});

final communityInvitationsProvider = StreamProvider<List<Invitation>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref.watch(societyRepositoryProvider).watchInvitations(id);
});

final playGroupsProvider = StreamProvider<List<PlayGroup>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref.watch(sportsRepositoryProvider).watchPlayGroups(id);
});

final matchesProvider = StreamProvider<List<MatchEvent>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  final groupIds = ref.watch(myActivePlayGroupIdsProvider);
  return ref
      .watch(sportsRepositoryProvider)
      .watchMatches(id, allowedGroupIds: ['', 'general', ...groupIds]);
});

final myActivePlayGroupIdsProvider = Provider<List<String>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  final groups = ref.watch(playGroupsProvider).valueOrNull ?? const [];
  if (id == null || uid == null || groups.isEmpty) return const [];

  final activeIds = <String>[];
  for (final g in groups) {
    final members =
        ref.watch(groupMembersProvider((communityId: id, itemId: g.groupId))).valueOrNull ??
            const [];
    if (members.any((m) => m.userId == uid && m.status == 'active')) {
      activeIds.add(g.groupId);
    }
  }
  return activeIds;
});

final purchasesProvider = StreamProvider<List<GroupPurchase>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  final groupIds = ref.watch(myActivePlayGroupIdsProvider);
  return ref
      .watch(poolingEquipmentRepositoryProvider)
      .watchPurchases(id, allowedGroupIds: ['', ...groupIds]);
});

final equipmentListProvider = StreamProvider<List<EquipmentItem>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref.watch(poolingEquipmentRepositoryProvider).watchEquipment(id);
});

// Detail Stream Providers (family)
typedef CommunityItemKey = ({String communityId, String itemId});

final communityByIdProvider =
    StreamProvider.autoDispose.family<Community?, String>((ref, communityId) {
  return ref.watch(societyRepositoryProvider).watchCommunity(communityId);
});

final userJoinRequestsProvider =
    StreamProvider.autoDispose.family<List<JoinRequest>, CommunityItemKey>(
        (ref, key) {
  return ref
      .watch(societyRepositoryProvider)
      .watchUserJoinRequests(key.communityId, key.itemId);
});

final playGroupByIdProvider =
    StreamProvider.autoDispose.family<PlayGroup?, CommunityItemKey>(
        (ref, key) {
  return ref
      .watch(sportsRepositoryProvider)
      .watchPlayGroup(key.communityId, key.itemId);
});

final groupMembersProvider =
    StreamProvider.autoDispose.family<List<GroupMember>, CommunityItemKey>(
        (ref, key) {
  return ref
      .watch(sportsRepositoryProvider)
      .watchGroupMembers(key.communityId, key.itemId);
});

final matchByIdProvider =
    StreamProvider.autoDispose.family<MatchEvent?, CommunityItemKey>(
        (ref, key) {
  return ref
      .watch(sportsRepositoryProvider)
      .watchMatch(key.communityId, key.itemId);
});

final purchaseByIdProvider =
    StreamProvider.autoDispose.family<GroupPurchase?, CommunityItemKey>(
        (ref, key) {
  return ref
      .watch(poolingEquipmentRepositoryProvider)
      .watchPurchase(key.communityId, key.itemId);
});

final purchaseContributionsProvider =
    StreamProvider.autoDispose.family<List<Contribution>, CommunityItemKey>(
        (ref, key) {
  return ref
      .watch(poolingEquipmentRepositoryProvider)
      .watchContributions(key.communityId, key.itemId);
});

final poolParticipantsProvider = StreamProvider.autoDispose
    .family<List<PoolParticipant>, CommunityItemKey>((ref, key) {
  return ref
      .watch(poolingEquipmentRepositoryProvider)
      .watchParticipants(key.communityId, key.itemId);
});

final poolQuotationsProvider = StreamProvider.autoDispose
    .family<List<VendorQuotation>, CommunityItemKey>((ref, key) {
  return ref
      .watch(poolingEquipmentRepositoryProvider)
      .watchQuotations(key.communityId, key.itemId);
});

final equipmentByIdProvider =
    StreamProvider.autoDispose.family<EquipmentItem?, CommunityItemKey>(
        (ref, key) {
  return ref
      .watch(poolingEquipmentRepositoryProvider)
      .watchEquipmentItem(key.communityId, key.itemId);
});

final equipmentTransactionsProvider = StreamProvider.autoDispose
    .family<List<EquipmentTransaction>, CommunityItemKey>((ref, key) {
  return ref
      .watch(poolingEquipmentRepositoryProvider)
      .watchEquipmentTransactions(key.communityId, key.itemId);
});

final communityEquipmentTransactionsProvider =
    StreamProvider<List<EquipmentTransaction>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return const Stream.empty();
  return ref
      .watch(poolingEquipmentRepositoryProvider)
      .watchCommunityEquipmentTransactions(id);
});

final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return const Stream.empty();
  return ref.watch(notificationRepositoryProvider).watchNotifications(uid);
});

final unreadNotificationCountProvider = Provider<int>((ref) {
  final list = ref.watch(notificationsProvider).valueOrNull ?? const [];
  return list.where((n) => !n.isRead).length;
});

// =============================================================================
// Equipment Circulation & Custody Tracking Providers
// =============================================================================

final equipmentCategoriesProvider =
    StreamProvider<List<EquipmentCategory>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref.watch(equipmentCirculationRepositoryProvider).watchCategories(id);
});

final trackedEquipmentItemsProvider =
    StreamProvider<List<TrackedEquipmentItem>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref.watch(equipmentCirculationRepositoryProvider).watchItems(id);
});

final trackedEquipmentItemByIdProvider = StreamProvider.autoDispose
    .family<TrackedEquipmentItem?, CommunityItemKey>((ref, key) {
  return ref
      .watch(equipmentCirculationRepositoryProvider)
      .watchItem(key.communityId, key.itemId);
});

final circulationTransactionsProvider =
    StreamProvider<List<CirculationTransaction>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref
      .watch(equipmentCirculationRepositoryProvider)
      .watchAllTransactions(id);
});

final itemCirculationTransactionsProvider = StreamProvider.autoDispose
    .family<List<CirculationTransaction>, CommunityItemKey>((ref, key) {
  return ref
      .watch(equipmentCirculationRepositoryProvider)
      .watchItemTransactions(key.communityId, key.itemId);
});

final equipmentSessionsProvider = StreamProvider<List<EquipmentSession>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref.watch(equipmentCirculationRepositoryProvider).watchSessions(id);
});

final equipmentRetirementRequestsProvider =
    StreamProvider<List<EquipmentRetirementRequest>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref
      .watch(equipmentCirculationRepositoryProvider)
      .watchRetirementRequests(id);
});

final equipmentPolicyProvider = StreamProvider<EquipmentPolicy>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const EquipmentPolicy(societyId: ''));
  return ref.watch(equipmentCirculationRepositoryProvider).watchPolicy(id);
});

final equipmentShiftHandoversProvider =
    StreamProvider<List<EquipmentShiftHandover>>((ref) {
  final id = ref.watch(activeCommunityIdProvider);
  if (id == null) return Stream.value(const []);
  return ref
      .watch(equipmentCirculationRepositoryProvider)
      .watchShiftHandovers(id);
});

final gearTrackAnalyticsProvider = Provider.autoDispose
    .family<AsyncValue<EquipmentAnalyticsReport>, AnalyticsPeriod>(
        (ref, period) {
  final trackedAsync = ref.watch(trackedEquipmentItemsProvider);
  final circTxAsync = ref.watch(circulationTransactionsProvider);
  final sessionsAsync = ref.watch(equipmentSessionsProvider);
  final membersAsync = ref.watch(communityMembersProvider);

  for (final s in <AsyncValue<dynamic>>[trackedAsync, circTxAsync]) {
    if (s.isLoading && !s.hasValue) {
      return const AsyncValue.loading();
    }
    if (s.hasError && !s.hasValue) {
      return AsyncValue.error(s.error!, s.stackTrace ?? StackTrace.current);
    }
  }

  final memberNames = <String, String>{
    for (final m in membersAsync.valueOrNull ?? const [])
      if (m.displayName.trim().isNotEmpty) m.userId: m.displayName.trim(),
  };

  return AsyncValue.data(
    EquipmentAnalyticsEngine.buildGearTrackReport(
      trackedItems: trackedAsync.valueOrNull ?? const [],
      circulationTxs: circTxAsync.valueOrNull ?? const [],
      sessions: sessionsAsync.valueOrNull ?? const [],
      memberNames: memberNames,
      period: period,
    ),
  );
});

final gearHubAnalyticsProvider = Provider.autoDispose
    .family<AsyncValue<GearHubAnalyticsReport>, AnalyticsPeriod>(
        (ref, period) {
  final gearHubAsync = ref.watch(equipmentListProvider);
  final gearHubTxAsync = ref.watch(communityEquipmentTransactionsProvider);
  final membersAsync = ref.watch(communityMembersProvider);

  for (final s in <AsyncValue<dynamic>>[gearHubAsync, gearHubTxAsync]) {
    if (s.isLoading && !s.hasValue) {
      return const AsyncValue.loading();
    }
    if (s.hasError && !s.hasValue) {
      return AsyncValue.error(s.error!, s.stackTrace ?? StackTrace.current);
    }
  }

  final memberNames = <String, String>{
    for (final m in membersAsync.valueOrNull ?? const [])
      if (m.displayName.trim().isNotEmpty) m.userId: m.displayName.trim(),
  };

  return AsyncValue.data(
    EquipmentAnalyticsEngine.buildGearHubReport(
      gearHubItems: gearHubAsync.valueOrNull ?? const [],
      gearHubTxs: gearHubTxAsync.valueOrNull ?? const [],
      memberNames: memberNames,
      period: period,
    ),
  );
});
