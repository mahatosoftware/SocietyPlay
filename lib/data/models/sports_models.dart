import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:societyplay/core/constants/app_constants.dart';

class PlayGroup {
  const PlayGroup({
    required this.groupId,
    required this.communityId,
    required this.groupName,
    required this.sportType,
    this.description = '',
    required this.createdBy,
    required this.organizerId,
    required this.visibility,
    required this.approvalMode,
    required this.status,
    this.memberCount = 1,
    this.createdAt,
  });

  final String groupId;
  final String communityId;
  final String groupName;
  final String sportType;
  final String description;
  final String createdBy;
  final String organizerId;
  final String visibility;
  final String approvalMode;
  final String status;
  final int memberCount;
  final DateTime? createdAt;

  factory PlayGroup.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String communityId,
  ) {
    final data = doc.data() ?? {};
    return PlayGroup(
      groupId: doc.id,
      communityId: communityId,
      groupName: data['groupName'] as String? ?? '',
      sportType: data['sportType'] as String? ?? 'Cricket',
      description: data['description'] as String? ?? '',
      createdBy: data['createdBy'] as String? ?? '',
      organizerId: data['organizerId'] as String? ?? '',
      visibility: data['visibility'] as String? ?? 'societyMembersOnly',
      approvalMode: data['approvalMode'] as String? ?? 'openJoin',
      status: data['status'] as String? ?? 'active',
      memberCount: (data['memberCount'] as num?)?.toInt() ?? 1,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class GroupMember {
  const GroupMember({
    required this.userId,
    required this.displayName,
    required this.username,
    this.photoUrl,
    required this.role,
    required this.status,
    this.joinedAt,
  });

  final String userId;
  final String displayName;
  final String username;
  final String? photoUrl;
  final String role;
  final String status;
  final DateTime? joinedAt;

  factory GroupMember.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return GroupMember(
      userId: doc.id,
      displayName: data['displayName'] as String? ?? '',
      username: data['username'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      role: data['role'] as String? ?? 'member',
      status: data['status'] as String? ?? 'active',
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class MatchEvent {
  const MatchEvent({
    required this.matchId,
    required this.communityId,
    required this.groupId,
    required this.matchName,
    required this.sportType,
    required this.location,
    required this.scheduledDate,
    required this.startTime,
    required this.endTime,
    required this.organizerId,
    required this.participantLimit,
    this.participants = const [],
    this.substitutes = const [],
    this.attendance = const {},
    required this.status,
  });

  final String matchId;
  final String communityId;
  final String groupId;
  final String matchName;
  final String sportType;
  final String location;
  final DateTime scheduledDate;
  final String startTime;
  final String endTime;
  final String organizerId;
  final int participantLimit;
  final List<String> participants;
  final List<String> substitutes;
  final Map<String, bool> attendance;
  final String status;

  bool get isFull => participants.length >= participantLimit;

  /// Returns true if the match is scheduled for today or a future date.
  bool isUpcoming({DateTime? now}) {
    final ref = now ?? DateTime.now();
    final startOfToday = DateTime(ref.year, ref.month, ref.day);
    return !scheduledDate.isBefore(startOfToday);
  }

  /// Returns true if the match is upcoming (not past-due) and scheduled within
  /// the next [days] days (inclusive).
  bool isWithinNextDays(int days, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final startOfToday = DateTime(ref.year, ref.month, ref.day);
    final exclusiveEnd = startOfToday.add(Duration(days: days + 1));
    return !scheduledDate.isBefore(startOfToday) &&
        scheduledDate.isBefore(exclusiveEnd);
  }

  String get shareUri => AppConstants.matchUrl(
        communityId: communityId,
        matchId: matchId,
      );

  String shareText({String? dateLabel}) {
    final when = dateLabel != null && dateLabel.isNotEmpty
        ? '$dateLabel • $startTime - $endTime'
        : '$startTime - $endTime';
    return '$matchName ($sportType)\n'
        'Match ID: $matchId\n'
        'When: $when\n'
        'Location: ${location.isEmpty ? 'TBD' : location}\n'
        'Players: ${participants.length}/$participantLimit\n'
        'Link: $shareUri';
  }

  factory MatchEvent.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String communityId,
  ) {
    final data = doc.data() ?? {};
    return MatchEvent(
      matchId: doc.id,
      communityId: communityId,
      groupId: data['groupId'] as String? ?? '',
      matchName: data['matchName'] as String? ?? '',
      sportType: data['sportType'] as String? ?? 'Cricket',
      location: data['location'] as String? ?? '',
      scheduledDate:
          (data['scheduledDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      startTime: data['startTime'] as String? ?? '',
      endTime: data['endTime'] as String? ?? '',
      organizerId: data['organizerId'] as String? ?? '',
      participantLimit: (data['participantLimit'] as num?)?.toInt() ?? 10,
      participants: List<String>.from(data['participants'] as List? ?? const []),
      substitutes: List<String>.from(data['substitutes'] as List? ?? const []),
      attendance: Map<String, bool>.from(data['attendance'] as Map? ?? const {}),
      status: data['status'] as String? ?? 'registrationOpen',
    );
  }
}
