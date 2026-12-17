enum CommunityRole {
  owner('owner', 'Owner'),
  admin('admin', 'Admin'),
  sportsCoordinator('sportsCoordinator', 'Sports Coordinator'),
  security('security', 'Security Staff'),
  member('member', 'Member'),
  guest('guest', 'Guest');

  const CommunityRole(this.value, this.label);
  final String value;
  final String label;

  static CommunityRole fromString(String? value) {
    return CommunityRole.values.firstWhere(
      (r) => r.value == value,
      orElse: () => CommunityRole.guest,
    );
  }
}

enum MembershipStatus {
  active('active', 'Active'),
  suspended('suspended', 'Suspended'),
  removed('removed', 'Removed');

  const MembershipStatus(this.value, this.label);
  final String value;
  final String label;

  static MembershipStatus fromString(String? value) {
    return MembershipStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => MembershipStatus.removed,
    );
  }
}

enum GroupRole {
  organizer('organizer', 'Organizer'),
  moderator('moderator', 'Moderator'),
  member('member', 'Member');

  const GroupRole(this.value, this.label);
  final String value;
  final String label;

  static GroupRole fromString(String? value) {
    return GroupRole.values.firstWhere(
      (r) => r.value == value,
      orElse: () => GroupRole.member,
    );
  }
}

/// Centralized role-based access control matrix.
/// Mirrors Firestore security rules & Cloud Functions authorization.
class RolePermissions {
  RolePermissions._();

  static bool canManageSocietySettings(CommunityRole role) =>
      role == CommunityRole.owner || role == CommunityRole.admin;

  static bool canTransferOwnership(CommunityRole role) =>
      role == CommunityRole.owner;

  static bool canDeleteSociety(CommunityRole role) =>
      role == CommunityRole.owner;

  static bool canAppointAdmin(CommunityRole role) =>
      role == CommunityRole.owner;

  static bool canAppointSportsCoordinator(CommunityRole role) =>
      role == CommunityRole.owner || role == CommunityRole.admin;

  static bool canApproveJoinRequests(CommunityRole role) =>
      role == CommunityRole.owner || role == CommunityRole.admin;

  static bool canManageMembers(CommunityRole role) =>
      role == CommunityRole.owner || role == CommunityRole.admin;

  static bool canRemoveTarget(CommunityRole actor, CommunityRole target) {
    if (target == CommunityRole.owner) return false;
    if (actor == CommunityRole.owner) return true;
    if (actor == CommunityRole.admin) {
      return target != CommunityRole.admin;
    }
    return false;
  }

  static bool canAssignRole(
    CommunityRole actor,
    CommunityRole targetCurrent,
    CommunityRole newRole,
  ) {
    if (targetCurrent == CommunityRole.owner || newRole == CommunityRole.owner) {
      return false;
    }
    if (actor == CommunityRole.owner) return true;
    if (actor == CommunityRole.admin) {
      return targetCurrent != CommunityRole.admin &&
          newRole != CommunityRole.admin;
    }
    return false;
  }

  static bool canManageInvitations(CommunityRole role) =>
      role == CommunityRole.owner || role == CommunityRole.admin;

  static bool canCreatePlayGroup(
    CommunityRole role, {
    required bool membersCanCreateGroups,
  }) {
    if (role == CommunityRole.owner ||
        role == CommunityRole.admin ||
        role == CommunityRole.sportsCoordinator) {
      return true;
    }
    return role == CommunityRole.member && membersCanCreateGroups;
  }

  static bool canOrganizeMatch(CommunityRole role, {bool isGroupOrganizer = false}) {
    if (role == CommunityRole.owner ||
        role == CommunityRole.admin ||
        role == CommunityRole.sportsCoordinator) {
      return true;
    }
    return role == CommunityRole.member && isGroupOrganizer;
  }

  static bool canCreatePurchase(
    CommunityRole role, {
    required bool membersCanCreatePurchases,
  }) {
    if (role == CommunityRole.owner ||
        role == CommunityRole.admin ||
        role == CommunityRole.sportsCoordinator) {
      return true;
    }
    return role == CommunityRole.member && membersCanCreatePurchases;
  }

  static bool canConfirmContribution(
    CommunityRole role, {
    required bool isPurchaseCreator,
  }) {
    return role == CommunityRole.owner ||
        role == CommunityRole.admin ||
        role == CommunityRole.sportsCoordinator ||
        isPurchaseCreator;
  }

  static bool canManageEquipment(CommunityRole role) =>
      role == CommunityRole.owner ||
      role == CommunityRole.admin ||
      role == CommunityRole.sportsCoordinator;

  static bool canBorrowEquipment(CommunityRole role) =>
      role != CommunityRole.guest;

  static bool isSecurityStaff(CommunityRole role) =>
      role == CommunityRole.security;

  /// Security staff and society admins/owners can operate the security desk
  /// (confirm physical issue, confirm physical return, security-assisted
  /// transfer, and shift handovers).
  static bool canOperateSecurityDesk(CommunityRole role) =>
      role == CommunityRole.owner ||
      role == CommunityRole.admin ||
      role == CommunityRole.security;

  /// Admins, owners, and equipment managers (sports coordinators) can
  /// configure categories, register items, approve retirement, and resolve
  /// disputed transfers.
  static bool canApproveEquipmentRetirement(CommunityRole role) =>
      role == CommunityRole.owner ||
      role == CommunityRole.admin ||
      role == CommunityRole.sportsCoordinator;

  static bool canInitiateRetirementRequest(CommunityRole role) =>
      role == CommunityRole.owner ||
      role == CommunityRole.admin ||
      role == CommunityRole.sportsCoordinator ||
      role == CommunityRole.security;

  static bool canReinstateRetiredEquipment(CommunityRole role) =>
      role == CommunityRole.owner || role == CommunityRole.admin;

  static bool canResolveDisputedTransfer(CommunityRole role) =>
      role == CommunityRole.owner ||
      role == CommunityRole.admin ||
      role == CommunityRole.sportsCoordinator;
}
