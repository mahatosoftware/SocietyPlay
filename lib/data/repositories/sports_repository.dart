import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/utils/code_generator.dart';
import 'package:societyplay/data/models/sports_models.dart';

class SportsRepository {
  SportsRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _groupsRef(String communityId) =>
      _firestore
          .collection(AppConstants.societiesCollection)
          .doc(communityId)
          .collection(AppConstants.groupsSubcollection);

  CollectionReference<Map<String, dynamic>> _matchesRef(String communityId) =>
      _firestore
          .collection(AppConstants.societiesCollection)
          .doc(communityId)
          .collection(AppConstants.matchesSubcollection);

  Stream<List<PlayGroup>> watchPlayGroups(String communityId) {
    return _groupsRef(communityId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => PlayGroup.fromFirestore(d, communityId))
            .toList());
  }

  Stream<PlayGroup?> watchPlayGroup(String communityId, String groupId) {
    return _groupsRef(communityId).doc(groupId).snapshots().map(
          (doc) => doc.exists ? PlayGroup.fromFirestore(doc, communityId) : null,
        );
  }

  Future<String> createPlayGroup({
    required String communityId,
    required String groupName,
    required String sportType,
    required String description,
    required String createdBy,
    required String creatorDisplayName,
    required String creatorUsername,
    String? creatorPhotoUrl,
    String visibility = 'societyMembersOnly',
    String approvalMode = 'openJoin',
  }) async {
    try {
      final ref = _groupsRef(communityId).doc();
      final batch = _firestore.batch();
      batch.set(ref, {
        'groupName': groupName.trim(),
        'sportType': sportType,
        'description': description.trim(),
        'createdBy': createdBy,
        'organizerId': createdBy,
        'visibility': visibility,
        'approvalMode': approvalMode,
        'status': 'active',
        'memberCount': 1,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(ref.collection(AppConstants.membersSubcollection).doc(createdBy), {
        'userId': createdBy,
        'displayName': creatorDisplayName,
        'username': creatorUsername,
        'photoUrl': creatorPhotoUrl,
        'role': 'organizer',
        'status': 'active',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      return ref.id;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Stream<List<GroupMember>> watchGroupMembers(
    String communityId,
    String groupId,
  ) {
    return _groupsRef(communityId)
        .doc(groupId)
        .collection(AppConstants.membersSubcollection)
        .snapshots()
        .map((snap) => snap.docs.map(GroupMember.fromFirestore).toList());
  }

  Future<void> joinPlayGroup({
    required String communityId,
    required String groupId,
    required String userId,
    required String displayName,
    required String username,
    String? photoUrl,
    required String approvalMode,
  }) async {
    try {
      final status = approvalMode == 'openJoin' ? 'active' : 'pending';
      await _groupsRef(communityId)
          .doc(groupId)
          .collection(AppConstants.membersSubcollection)
          .doc(userId)
          .set({
        'userId': userId,
        'displayName': displayName,
        'username': username,
        'photoUrl': photoUrl,
        'role': 'member',
        'status': status,
        'joinedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> leavePlayGroup({
    required String communityId,
    required String groupId,
    required String userId,
  }) async {
    try {
      await _groupsRef(communityId)
          .doc(groupId)
          .collection(AppConstants.membersSubcollection)
          .doc(userId)
          .update({'status': 'removed'});
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> updateGroupMemberStatus({
    required String communityId,
    required String groupId,
    required String userId,
    required String status,
  }) async {
    try {
      await _groupsRef(communityId)
          .doc(groupId)
          .collection(AppConstants.membersSubcollection)
          .doc(userId)
          .update({'status': status});
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  /// Directly adds an active society member to a play group (organizer/admin).
  Future<void> addGroupMember({
    required String communityId,
    required String groupId,
    required String userId,
    required String displayName,
    required String username,
    String? photoUrl,
  }) async {
    try {
      await _groupsRef(communityId)
          .doc(groupId)
          .collection(AppConstants.membersSubcollection)
          .doc(userId)
          .set({
        'userId': userId,
        'displayName': displayName,
        'username': username,
        'photoUrl': photoUrl,
        'role': 'member',
        'status': 'active',
        'joinedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  // Matches
  Stream<List<MatchEvent>> watchMatches(
    String communityId, {
    List<String> allowedGroupIds = const ['', 'general'],
  }) {
    final ids = allowedGroupIds.isEmpty
        ? const ['', 'general']
        : allowedGroupIds.take(30).toList();
    return _matchesRef(communityId)
        .where('groupId', whereIn: ids)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => MatchEvent.fromFirestore(d, communityId))
          .toList();
      list.sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));
      return list;
    });
  }

  Stream<MatchEvent?> watchMatch(String communityId, String matchId) {
    return _matchesRef(communityId).doc(matchId).snapshots().map(
          (doc) => doc.exists ? MatchEvent.fromFirestore(doc, communityId) : null,
        );
  }

  Future<String> createMatch({
    required String communityId,
    required String groupId,
    required String matchName,
    required String sportType,
    required String location,
    required DateTime scheduledDate,
    required String startTime,
    required String endTime,
    required String organizerId,
    required int participantLimit,
  }) async {
    try {
      var ref = _matchesRef(communityId).doc(CodeGenerator.generateId(length: 7));
      for (var i = 0; i < 5; i++) {
        final existing = await ref.get();
        if (!existing.exists) break;
        ref = _matchesRef(communityId).doc(CodeGenerator.generateId(length: 7));
      }
      await ref.set({
        'groupId': groupId,
        'matchName': matchName.trim(),
        'sportType': sportType,
        'location': location.trim(),
        'scheduledDate': Timestamp.fromDate(scheduledDate),
        'startTime': startTime.trim(),
        'endTime': endTime.trim(),
        'organizerId': organizerId,
        'participantLimit': participantLimit,
        'participants': [organizerId],
        'substitutes': <String>[],
        'attendance': <String, bool>{},
        'status': 'registrationOpen',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> joinMatch({
    required String communityId,
    required String matchId,
    required String userId,
    bool asSubstitute = false,
  }) async {
    try {
      await _matchesRef(communityId).doc(matchId).update({
        if (asSubstitute)
          'substitutes': FieldValue.arrayUnion([userId])
        else
          'participants': FieldValue.arrayUnion([userId]),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> leaveMatch({
    required String communityId,
    required String matchId,
    required String userId,
  }) async {
    try {
      await _matchesRef(communityId).doc(matchId).update({
        'participants': FieldValue.arrayRemove([userId]),
        'substitutes': FieldValue.arrayRemove([userId]),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> markAttendance({
    required String communityId,
    required String matchId,
    required String userId,
    required bool present,
  }) async {
    try {
      await _matchesRef(communityId).doc(matchId).update({
        'attendance.$userId': present,
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> updateMatchStatus({
    required String communityId,
    required String matchId,
    required String status,
  }) async {
    try {
      await _matchesRef(communityId).doc(matchId).update({'status': status});
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }
}
