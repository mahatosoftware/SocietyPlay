import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationPreferences {
  const NotificationPreferences({
    this.joinRequests = true,
    this.invitations = true,
    this.playGroups = true,
    this.matches = true,
    this.purchases = true,
    this.equipment = true,
  });

  final bool joinRequests;
  final bool invitations;
  final bool playGroups;
  final bool matches;
  final bool purchases;
  final bool equipment;

  factory NotificationPreferences.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const NotificationPreferences();
    return NotificationPreferences(
      joinRequests: map['joinRequests'] as bool? ?? true,
      invitations: map['invitations'] as bool? ?? true,
      playGroups: map['playGroups'] as bool? ?? true,
      matches: map['matches'] as bool? ?? true,
      purchases: map['purchases'] as bool? ?? true,
      equipment: map['equipment'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'joinRequests': joinRequests,
        'invitations': invitations,
        'playGroups': playGroups,
        'matches': matches,
        'purchases': purchases,
        'equipment': equipment,
      };

  NotificationPreferences copyWith({
    bool? joinRequests,
    bool? invitations,
    bool? playGroups,
    bool? matches,
    bool? purchases,
    bool? equipment,
  }) {
    return NotificationPreferences(
      joinRequests: joinRequests ?? this.joinRequests,
      invitations: invitations ?? this.invitations,
      playGroups: playGroups ?? this.playGroups,
      matches: matches ?? this.matches,
      purchases: purchases ?? this.purchases,
      equipment: equipment ?? this.equipment,
    );
  }
}

class UserProfile {
  const UserProfile({
    required this.userId,
    required this.displayName,
    required this.username,
    required this.normalizedUsername,
    required this.email,
    this.photoUrl,
    required this.authProvider,
    required this.emailVerified,
    this.phoneNumber,
    this.accountStatus = 'active',
    this.lastActiveCommunityId,
    this.lastActiveCommunityType,
    this.notificationPreferences = const NotificationPreferences(),
  });

  final String userId;
  final String displayName;
  final String username;
  final String normalizedUsername;
  final String email;
  final String? photoUrl;
  final String authProvider;
  final bool emailVerified;
  final String? phoneNumber;
  final String accountStatus;
  final String? lastActiveCommunityId;
  final String? lastActiveCommunityType;
  final NotificationPreferences notificationPreferences;

  factory UserProfile.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return UserProfile(
      userId: doc.id,
      displayName: data['displayName'] as String? ?? '',
      username: data['username'] as String? ?? '',
      normalizedUsername: data['normalizedUsername'] as String? ?? '',
      email: data['email'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      authProvider: data['authProvider'] as String? ?? 'password',
      emailVerified: data['emailVerified'] as bool? ?? false,
      phoneNumber: data['phoneNumber'] as String?,
      accountStatus: data['accountStatus'] as String? ?? 'active',
      lastActiveCommunityId: data['lastActiveCommunityId'] as String?,
      lastActiveCommunityType: data['lastActiveCommunityType'] as String?,
      notificationPreferences: NotificationPreferences.fromMap(
        data['notificationPreferences'] as Map<String, dynamic>?,
      ),
    );
  }
}

class UserMembership {
  const UserMembership({
    required this.communityId,
    required this.communityName,
    required this.communityType,
    required this.role,
    required this.membershipStatus,
    this.logoUrl,
    this.joinedAt,
  });

  final String communityId;
  final String communityName;
  final String communityType;
  final String role;
  final String membershipStatus;
  final String? logoUrl;
  final DateTime? joinedAt;

  factory UserMembership.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return UserMembership(
      communityId: data['communityId'] as String? ?? doc.id,
      communityName: data['communityName'] as String? ?? '',
      communityType: data['communityType'] as String? ?? 'residentialSociety',
      role: data['role'] as String? ?? 'member',
      membershipStatus: data['membershipStatus'] as String? ?? 'active',
      logoUrl: data['logoUrl'] as String?,
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate(),
    );
  }
}
