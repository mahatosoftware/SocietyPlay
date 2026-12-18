import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/features/authentication/login_screens.dart';
import 'package:societyplay/features/authentication/register_screens.dart';
import 'package:societyplay/features/authentication/splash_screen.dart';
import 'package:societyplay/features/authentication/welcome_screen.dart';
import 'package:societyplay/features/equipment/equipment_screens.dart';
import 'package:societyplay/features/equipment_circulation/equipment_admin_and_reports_screens.dart';
import 'package:societyplay/features/equipment_circulation/equipment_analytics_screen.dart';
import 'package:societyplay/features/equipment_circulation/equipment_circulation_dashboard_screen.dart';
import 'package:societyplay/features/equipment_circulation/equipment_qr_scanner_screen.dart';
import 'package:societyplay/features/equipment_circulation/tracked_equipment_detail_screen.dart';
import 'package:societyplay/features/invitations/invitation_screens.dart';
import 'package:societyplay/features/matches/match_screens.dart';
import 'package:societyplay/features/membership/membership_screens.dart';
import 'package:societyplay/features/notifications/notification_inbox_screen.dart';
import 'package:societyplay/features/play_groups/play_group_screens.dart';
import 'package:societyplay/features/pooling/pooling_screens.dart';
import 'package:societyplay/features/profile/profile_screens.dart';
import 'package:societyplay/features/society/community_discovery_screens.dart';
import 'package:societyplay/features/society/community_join_screens.dart';
import 'package:societyplay/features/society/society_home_and_admin_screens.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final user = ref.read(authStateProvider).valueOrNull;
      final loc = state.matchedLocation;
      final inviteC = state.uri.queryParameters['c'];
      final inviteI = state.uri.queryParameters['i'];
      final hasInviteParams =
          inviteC != null && inviteC.isNotEmpty && inviteI != null && inviteI.isNotEmpty;
      if (loc == '/' && hasInviteParams) {
        return '/invite?c=${Uri.encodeComponent(inviteC)}&i=${Uri.encodeComponent(inviteI)}';
      }
      const publicRoutes = {
        '/',
        '/welcome',
        '/login/email',
        '/login/username',
        '/register',
        '/forgot-password',
      };
      if (user == null && !publicRoutes.contains(loc)) {
        if (loc == '/invite') {
          final c = state.uri.queryParameters['c'];
          final i = state.uri.queryParameters['i'];
          if (c != null && c.isNotEmpty && i != null && i.isNotEmpty) {
            ref.read(pendingInviteProvider.notifier).state =
                (communityId: c, invitationId: i);
          }
        }
        return '/welcome';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => _navSafe(const SplashScreen())),
      GoRoute(
        path: '/invite',
        builder: (_, state) => _navSafe(
          InviteHandlerScreen(
            communityId: state.uri.queryParameters['c'] ?? '',
            invitationId: state.uri.queryParameters['i'] ?? '',
          ),
        ),
      ),
      GoRoute(
          path: '/welcome', builder: (_, _) => _navSafe(const WelcomeScreen())),
      GoRoute(
          path: '/login/email',
          builder: (_, _) => _navSafe(const EmailLoginScreen())),
      GoRoute(
          path: '/login/username',
          builder: (_, _) => _navSafe(const UsernameLoginScreen())),
      GoRoute(
          path: '/register',
          builder: (_, _) => _navSafe(const RegisterScreen())),
      GoRoute(
          path: '/verify-email',
          builder: (_, _) => _navSafe(const EmailVerificationScreen())),
      GoRoute(
          path: '/forgot-password',
          builder: (_, _) => _navSafe(const ForgotPasswordScreen())),
      GoRoute(
          path: '/complete-profile',
          builder: (_, _) => _navSafe(const ProfileCompletionScreen())),

      // Community Discovery & Joining
      GoRoute(
          path: '/discover',
          builder: (_, _) => _navSafe(const CommunityDiscoveryScreen())),
      GoRoute(
          path: '/communities',
          builder: (_, _) => _navSafe(const MyCommunitiesScreen())),
      GoRoute(
        path: '/community/create',
        builder: (_, state) => _navSafe(
          CreateCommunityScreen(
            initialType:
                state.uri.queryParameters['type'] ?? 'residentialSociety',
          ),
        ),
      ),
      GoRoute(
          path: '/join/search',
          builder: (_, _) => _navSafe(const SocietySearchScreen())),
      GoRoute(
          path: '/join/code',
          builder: (_, _) => _navSafe(const JoinByCodeScreen())),
      GoRoute(
          path: '/join/qr',
          builder: (_, _) => _navSafe(const QrScannerScreen())),
      GoRoute(
        path: '/join/details/:id',
        builder: (_, state) => _navSafe(
          SocietyDetailsScreen(communityId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/join/request/:id',
        builder: (_, state) => _navSafe(
          JoinRequestFormScreen(communityId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/join/pending/:id/:reqId',
        builder: (_, state) => _navSafe(
          PendingRequestStatusScreen(
            communityId: state.pathParameters['id']!,
            requestId: state.pathParameters['reqId']!,
          ),
        ),
      ),

      // Main 5-Tab Bottom Navigation Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                  path: '/home', builder: (_, _) => const SocietyHomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                  path: '/groups',
                  builder: (_, _) => const PlayGroupListScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                  path: '/games', builder: (_, _) => const MatchListScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                  path: '/pooling',
                  builder: (_, _) => const PurchaseListScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                  path: '/profile',
                  builder: (_, _) => const MyProfileScreen()),
            ],
          ),
        ],
      ),

      // Admin & Management
      GoRoute(
          path: '/admin',
          builder: (_, _) => _navSafe(const SocietyAdminDashboardScreen())),
      GoRoute(
          path: '/admin/requests',
          builder: (_, _) => _navSafe(const PendingJoinRequestsScreen())),
      GoRoute(
          path: '/admin/settings',
          builder: (_, _) => _navSafe(const SocietySettingsScreen())),
      GoRoute(
          path: '/admin/blocks',
          builder: (_, _) => _navSafe(const BlocksAndFlatsScreen())),
      GoRoute(
          path: '/members',
          builder: (_, _) => _navSafe(const MemberManagementScreen())),
      GoRoute(
        path: '/members/:uid',
        builder: (_, state) => _navSafe(
          MemberDetailsScreen(userId: state.pathParameters['uid']!),
        ),
      ),
      GoRoute(
          path: '/invitations',
          builder: (_, _) => _navSafe(const InvitationManagementScreen())),
      GoRoute(
        path: '/invitations/qr/:invId',
        builder: (_, state) => _navSafe(
          InvitationQrCodeScreen(
              invitationId: state.pathParameters['invId']!),
        ),
      ),

      // Play Groups
      GoRoute(
          path: '/groups/create',
          builder: (_, _) => _navSafe(const CreatePlayGroupScreen())),
      GoRoute(
        path: '/groups/:groupId',
        builder: (_, state) => _navSafe(
          PlayGroupDetailsScreen(groupId: state.pathParameters['groupId']!),
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/members',
        builder: (_, state) => _navSafe(
          GroupMembersScreen(groupId: state.pathParameters['groupId']!),
        ),
      ),

      // Matches
      GoRoute(
        path: '/games/create',
        builder: (_, state) => _navSafe(
          CreateMatchScreen(
            initialGroupId: state.uri.queryParameters['groupId'],
          ),
        ),
      ),
      GoRoute(
        path: '/games/:matchId',
        builder: (_, state) => _navSafe(
          MatchDetailsScreen(
            matchId: state.pathParameters['matchId']!,
            communityId: state.uri.queryParameters['c'],
          ),
        ),
      ),
      GoRoute(
        path: '/games/:matchId/participants',
        builder: (_, state) => _navSafe(
          ParticipantListScreen(matchId: state.pathParameters['matchId']!),
        ),
      ),

      // Pooling
      GoRoute(
          path: '/pooling/create',
          builder: (_, state) => _navSafe(
                CreateGroupPurchaseScreen(
                  initialGroupId: state.uri.queryParameters['groupId'],
                ),
              )),
      GoRoute(
        path: '/pooling/:purchaseId',
        builder: (_, state) => _navSafe(
          PurchaseDetailsScreen(
              purchaseId: state.pathParameters['purchaseId']!),
        ),
      ),
      GoRoute(
        path: '/pooling/:purchaseId/record',
        builder: (_, state) => _navSafe(
          RecordContributionScreen(
              purchaseId: state.pathParameters['purchaseId']!),
        ),
      ),
      GoRoute(
        path: '/pooling/:purchaseId/bids',
        builder: (_, state) => _navSafe(
          VendorBiddingScreen(purchaseId: state.pathParameters['purchaseId']!),
        ),
      ),

      GoRoute(
          path: '/notifications',
          builder: (_, _) => _navSafe(const NotificationInboxScreen())),

      // GearHub (Equipment Reservations & Borrowing)
      GoRoute(
          path: '/equipment',
          builder: (_, _) => _navSafe(const EquipmentListScreen())),
      GoRoute(
          path: '/equipment/add',
          builder: (_, _) => _navSafe(const AddEquipmentScreen())),
      GoRoute(
          path: '/equipment/my',
          builder: (_, _) => _navSafe(const MyEquipmentScreen())),
      GoRoute(
          path: '/equipment/admin',
          builder: (_, _) => _navSafe(const EquipmentAdminScreen())),
      GoRoute(
          path: '/equipment/analytics',
          builder: (_, _) => _navSafe(const GearHubAnalyticsScreen())),
      GoRoute(
        path: '/equipment/:equipId',
        builder: (_, state) => _navSafe(
          EquipmentDetailsScreen(
              equipmentId: state.pathParameters['equipId']!),
        ),
      ),
      GoRoute(
        path: '/equipment/:equipId/reserve',
        builder: (_, state) => _navSafe(
          ReserveEquipmentScreen(
              equipmentId: state.pathParameters['equipId']!),
        ),
      ),
      GoRoute(
        path: '/equipment/:equipId/borrow',
        builder: (_, state) => _navSafe(
          BorrowEquipmentScreen(
              equipmentId: state.pathParameters['equipId']!),
        ),
      ),

      // Equipment Circulation & Custody Tracking
      GoRoute(
        path: '/circulation',
        builder: (_, _) => _navSafe(const EquipmentCirculationHubScreen()),
      ),
      GoRoute(
        path: '/circulation/security',
        builder: (_, _) => _navSafe(
          const EquipmentCirculationHubScreen(initialTabIndex: 1),
        ),
      ),
      GoRoute(
        path: '/circulation/scan',
        builder: (_, _) => _navSafe(const EquipmentQrScannerScreen()),
      ),
      GoRoute(
        path: '/circulation/categories',
        builder: (_, _) => _navSafe(const EquipmentCategoriesScreen()),
      ),
      GoRoute(
        path: '/circulation/register',
        builder: (_, _) => _navSafe(const RegisterTrackedEquipmentScreen()),
      ),
      GoRoute(
        path: '/circulation/sessions',
        builder: (_, _) => _navSafe(const PlayingSessionsScreen()),
      ),
      GoRoute(
        path: '/circulation/handover',
        builder: (_, _) => _navSafe(const SecurityShiftHandoverScreen()),
      ),
      GoRoute(
        path: '/circulation/reports',
        builder: (_, _) => _navSafe(const EquipmentReportsScreen()),
      ),
      GoRoute(
        path: '/circulation/analytics',
        builder: (_, _) => _navSafe(const GearTrackAnalyticsScreen()),
      ),
      GoRoute(
        path: '/circulation/qr-labels',
        builder: (_, _) => _navSafe(const EquipmentQrLabelsScreen()),
      ),
      GoRoute(
        path: '/circulation/item/:itemId',
        builder: (_, state) => _navSafe(
          TrackedEquipmentDetailScreen(
            itemId: state.pathParameters['itemId']!,
          ),
        ),
      ),
      GoRoute(
        path: '/circulation/item/:itemId/retire',
        builder: (_, state) => _navSafe(
          RetirementConfirmationScreen(
            itemId: state.pathParameters['itemId']!,
          ),
        ),
      ),

      // Profile sub-routes
      GoRoute(
          path: '/profile/edit',
          builder: (_, _) => _navSafe(const EditProfileScreen())),
      GoRoute(
          path: '/profile/notifications',
          builder: (_, _) => _navSafe(const NotificationSettingsScreen())),
      GoRoute(
          path: '/profile/account',
          builder: (_, _) => _navSafe(const AccountSettingsScreen())),
      GoRoute(
          path: '/profile/change-password',
          builder: (_, _) => _navSafe(const ChangePasswordScreen())),
    ],
  );
});

Widget _navSafe(Widget child) => _NavSafeWrapper(child: child);

class _NavSafeWrapper extends StatelessWidget {
  const _NavSafeWrapper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: child,
      ),
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (idx) => navigationShell.goBranch(
          idx,
          initialLocation: idx == navigationShell.currentIndex,
        ),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_2_outlined),
            selectedIcon: Icon(Icons.groups_2),
            label: 'Groups',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_cricket_outlined),
            selectedIcon: Icon(Icons.sports_cricket),
            label: 'Games',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: 'Pooling',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
