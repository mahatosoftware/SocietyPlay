import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/core/constants/role_permissions.dart';

void main() {
  group('RolePermissions RBAC matrix', () {
    test('only owner can transfer ownership or appoint admins', () {
      expect(RolePermissions.canTransferOwnership(CommunityRole.owner), isTrue);
      expect(RolePermissions.canTransferOwnership(CommunityRole.admin), isFalse);
      expect(RolePermissions.canAppointAdmin(CommunityRole.owner), isTrue);
      expect(RolePermissions.canAppointAdmin(CommunityRole.admin), isFalse);
    });

    test('admin cannot remove owner or another admin', () {
      expect(
        RolePermissions.canRemoveTarget(CommunityRole.admin, CommunityRole.owner),
        isFalse,
      );
      expect(
        RolePermissions.canRemoveTarget(CommunityRole.admin, CommunityRole.admin),
        isFalse,
      );
      expect(
        RolePermissions.canRemoveTarget(CommunityRole.admin, CommunityRole.member),
        isTrue,
      );
      expect(
        RolePermissions.canRemoveTarget(CommunityRole.owner, CommunityRole.admin),
        isTrue,
      );
    });

    test('member cannot assign roles or approve join requests', () {
      expect(RolePermissions.canApproveJoinRequests(CommunityRole.member), isFalse);
      expect(
        RolePermissions.canAssignRole(
          CommunityRole.member,
          CommunityRole.member,
          CommunityRole.admin,
        ),
        isFalse,
      );
    });

    test('sports coordinator can organize matches and manage equipment', () {
      expect(RolePermissions.canOrganizeMatch(CommunityRole.sportsCoordinator), isTrue);
      expect(RolePermissions.canManageEquipment(CommunityRole.sportsCoordinator), isTrue);
      expect(RolePermissions.canManageSocietySettings(CommunityRole.sportsCoordinator), isFalse);
    });
  });
}
