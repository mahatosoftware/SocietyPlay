import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:societyplay/core/constants/app_constants.dart';

class CommunitySettings {
  const CommunitySettings({
    this.membersCanCreateGroups = true,
    this.membersCanCreatePurchases = true,
    this.activitiesRequireApproval = false,
    this.guestsAllowed = false,
    this.memberCountPublic = true,
  });

  final bool membersCanCreateGroups;
  final bool membersCanCreatePurchases;
  final bool activitiesRequireApproval;
  final bool guestsAllowed;
  final bool memberCountPublic;

  factory CommunitySettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const CommunitySettings();
    return CommunitySettings(
      membersCanCreateGroups: map['membersCanCreateGroups'] as bool? ?? true,
      membersCanCreatePurchases: map['membersCanCreatePurchases'] as bool? ?? true,
      activitiesRequireApproval: map['activitiesRequireApproval'] as bool? ?? false,
      guestsAllowed: map['guestsAllowed'] as bool? ?? false,
      memberCountPublic: map['memberCountPublic'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'membersCanCreateGroups': membersCanCreateGroups,
        'membersCanCreatePurchases': membersCanCreatePurchases,
        'activitiesRequireApproval': activitiesRequireApproval,
        'guestsAllowed': guestsAllowed,
        'memberCountPublic': memberCountPublic,
      };

  CommunitySettings copyWith({
    bool? membersCanCreateGroups,
    bool? membersCanCreatePurchases,
    bool? activitiesRequireApproval,
    bool? guestsAllowed,
    bool? memberCountPublic,
  }) {
    return CommunitySettings(
      membersCanCreateGroups:
          membersCanCreateGroups ?? this.membersCanCreateGroups,
      membersCanCreatePurchases:
          membersCanCreatePurchases ?? this.membersCanCreatePurchases,
      activitiesRequireApproval:
          activitiesRequireApproval ?? this.activitiesRequireApproval,
      guestsAllowed: guestsAllowed ?? this.guestsAllowed,
      memberCountPublic: memberCountPublic ?? this.memberCountPublic,
    );
  }
}

class Community {
  const Community({
    required this.communityId,
    required this.name,
    required this.normalizedName,
    required this.code,
    required this.address,
    required this.locality,
    required this.city,
    required this.state,
    required this.country,
    this.logoUrl,
    this.description = '',
    required this.communityType,
    required this.societyType,
    required this.status,
    required this.ownerId,
    required this.approvalMode,
    required this.memberCount,
    this.blocks = const [],
    this.settings = const CommunitySettings(),
  });

  final String communityId;
  final String name;
  final String normalizedName;
  final String code;
  final String address;
  final String locality;
  final String city;
  final String state;
  final String country;
  final String? logoUrl;
  final String description;
  final String communityType;
  final String societyType;
  final String status;
  final String ownerId;
  final String approvalMode;
  final int memberCount;
  final List<String> blocks;
  final CommunitySettings settings;

  bool get isPrivatePlay => communityType == 'privateCommunity';

  factory Community.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return Community(
      communityId: doc.id,
      name: data['name'] as String? ?? '',
      normalizedName: data['normalizedName'] as String? ?? '',
      code: data['code'] as String? ?? '',
      address: data['address'] as String? ?? '',
      locality: data['locality'] as String? ?? '',
      city: data['city'] as String? ?? '',
      state: data['state'] as String? ?? '',
      country: data['country'] as String? ?? 'India',
      logoUrl: data['logoUrl'] as String?,
      description: data['description'] as String? ?? '',
      communityType: data['communityType'] as String? ?? 'residentialSociety',
      societyType: data['societyType'] as String? ?? 'apartmentSociety',
      status: data['status'] as String? ?? 'unverified',
      ownerId: data['ownerId'] as String? ?? '',
      approvalMode: data['approvalMode'] as String? ?? 'adminApproval',
      memberCount: (data['memberCount'] as num?)?.toInt() ?? 0,
      blocks: List<String>.from(data['blocks'] as List? ?? const []),
      settings: CommunitySettings.fromMap(
        data['settings'] as Map<String, dynamic>?,
      ),
    );
  }
}

class CommunityMember {
  const CommunityMember({
    required this.userId,
    required this.displayName,
    required this.username,
    this.photoUrl,
    required this.role,
    required this.membershipStatus,
    this.block = '',
    this.flatNumber = '',
    this.memberType = 'resident',
    this.joinedAt,
  });

  final String userId;
  final String displayName;
  final String username;
  final String? photoUrl;
  final String role;
  final String membershipStatus;
  final String block;
  final String flatNumber;
  final String memberType;
  final DateTime? joinedAt;

  factory CommunityMember.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return CommunityMember(
      userId: doc.id,
      displayName: data['displayName'] as String? ?? '',
      username: data['username'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      role: data['role'] as String? ?? 'member',
      membershipStatus: data['membershipStatus'] as String? ?? 'active',
      block: data['block'] as String? ?? '',
      flatNumber: data['flatNumber'] as String? ?? '',
      memberType: data['memberType'] as String? ?? 'resident',
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class JoinRequest {
  const JoinRequest({
    required this.requestId,
    required this.userId,
    required this.displayName,
    required this.username,
    this.photoUrl,
    this.requestedBlock = '',
    this.flatNumber = '',
    this.memberType = 'resident',
    this.invitationSource = 'search',
    required this.status,
    this.requestedAt,
    this.rejectionReason,
  });

  final String requestId;
  final String userId;
  final String displayName;
  final String username;
  final String? photoUrl;
  final String requestedBlock;
  final String flatNumber;
  final String memberType;
  final String invitationSource;
  final String status;
  final DateTime? requestedAt;
  final String? rejectionReason;

  factory JoinRequest.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return JoinRequest(
      requestId: doc.id,
      userId: data['userId'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      username: data['username'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      requestedBlock: data['requestedBlock'] as String? ?? '',
      flatNumber: data['flatNumber'] as String? ?? '',
      memberType: data['memberType'] as String? ?? 'resident',
      invitationSource: data['invitationSource'] as String? ?? 'search',
      status: data['status'] as String? ?? 'pending',
      requestedAt: (data['requestedAt'] as Timestamp?)?.toDate(),
      rejectionReason: data['rejectionReason'] as String?,
    );
  }
}

class Invitation {
  const Invitation({
    required this.invitationId,
    required this.communityId,
    required this.invitationType,
    this.targetGroupId,
    required this.createdBy,
    this.expiresAt,
    this.maxUses = 25,
    this.currentUses = 0,
    this.approvalRequired = true,
    required this.status,
  });

  final String invitationId;
  final String communityId;
  final String invitationType;
  final String? targetGroupId;
  final String createdBy;
  final DateTime? expiresAt;
  final int maxUses;
  final int currentUses;
  final bool approvalRequired;
  final String status;

  String get shareUri => AppConstants.inviteUrl(
        communityId: communityId,
        invitationId: invitationId,
      );

  factory Invitation.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return Invitation(
      invitationId: doc.id,
      communityId: data['communityId'] as String? ?? '',
      invitationType: data['invitationType'] as String? ?? 'society',
      targetGroupId: data['targetGroupId'] as String?,
      createdBy: data['createdBy'] as String? ?? '',
      expiresAt: (data['expiresAt'] as Timestamp?)?.toDate(),
      maxUses: (data['maxUses'] as num?)?.toInt() ?? 25,
      currentUses: (data['currentUses'] as num?)?.toInt() ?? 0,
      approvalRequired: data['approvalRequired'] as bool? ?? true,
      status: data['status'] as String? ?? 'active',
    );
  }
}
