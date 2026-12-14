import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/data/models/community.dart';

class SocietyRepository {
  SocietyRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _societies =>
      _firestore.collection(AppConstants.societiesCollection);

  String _generateCode(String name) {
    final letters = name
        .replaceAll(RegExp(r'[^a-zA-Z]'), '')
        .toUpperCase()
        .padRight(4, 'X')
        .substring(0, 4);
    final digits = (100 + Random().nextInt(900)).toString();
    return '$letters$digits';
  }

  Future<({String communityId, String code})> createCommunity({
    required String name,
    required String communityType,
    required String societyType,
    required String address,
    required String locality,
    required String city,
    required String state,
    required String country,
    String description = '',
    String? logoUrl,
    List<String> blocks = const [],
  }) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) throw AppException('Authentication required.');

      final userSnap = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .get();
      if (!userSnap.exists) {
        throw AppException('Complete your profile before creating a community.');
      }
      final userData = userSnap.data()!;

      var code = _generateCode(name);
      for (var i = 0; i < 5; i++) {
        final existing =
            await _societies.where('code', isEqualTo: code).limit(1).get();
        if (existing.docs.isEmpty) break;
        code = _generateCode(name);
      }

      final societyRef = _societies.doc();
      final communityId = societyRef.id;
      final now = FieldValue.serverTimestamp();

      final batch = _firestore.batch();
      batch.set(societyRef, {
        'communityId': communityId,
        'name': name.trim(),
        'normalizedName': name.trim().toLowerCase(),
        'code': code,
        'address': address.trim(),
        'locality': locality.trim(),
        'city': city.trim(),
        'state': state.trim(),
        'country': country.trim(),
        'logoUrl': logoUrl,
        'description': description.trim(),
        'communityType': communityType,
        'societyType': societyType,
        'status':
            communityType == AppConstants.privateCommunity ? 'verified' : 'unverified',
        'ownerId': uid,
        'approvalMode': 'adminApproval',
        'memberCount': 1,
        'blocks': blocks,
        'settings': const CommunitySettings().toMap(),
        'createdAt': now,
        'updatedAt': now,
      });

      batch.set(
        societyRef.collection(AppConstants.membersSubcollection).doc(uid),
        {
          'userId': uid,
          'displayName': userData['displayName'] ?? '',
          'username': userData['username'] ?? '',
          'photoUrl': userData['photoUrl'],
          'role': 'owner',
          'membershipStatus': 'active',
          'block': blocks.isNotEmpty ? blocks.first : '',
          'flatNumber': '',
          'memberType': 'resident',
          'joinedAt': now,
          'approvedBy': uid,
          'approvedAt': now,
        },
      );

      batch.set(
        _firestore
            .collection(AppConstants.usersCollection)
            .doc(uid)
            .collection(AppConstants.membershipsSubcollection)
            .doc(communityId),
        {
          'communityId': communityId,
          'communityName': name.trim(),
          'communityType': communityType,
          'role': 'owner',
          'membershipStatus': 'active',
          'logoUrl': logoUrl,
          'joinedAt': now,
        },
      );

      batch.update(
        _firestore.collection(AppConstants.usersCollection).doc(uid),
        {
          'lastActiveCommunityId': communityId,
          'lastActiveCommunityType': communityType,
          'updatedAt': now,
        },
      );

      await batch.commit();
      return (communityId: communityId, code: code);
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Stream<Community?> watchCommunity(String communityId) {
    return _societies
        .doc(communityId)
        .snapshots()
        .map((doc) => doc.exists ? Community.fromFirestore(doc) : null);
  }

  Future<Community?> getCommunity(String communityId) async {
    final doc = await _societies.doc(communityId).get();
    return doc.exists ? Community.fromFirestore(doc) : null;
  }

  Future<Community?> findByCode(String code) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return null;
    final snap =
        await _societies.where('code', isEqualTo: normalized).limit(1).get();
    if (snap.docs.isEmpty) return null;
    return Community.fromFirestore(snap.docs.first);
  }

  Future<List<Community>> searchCommunities({
    String query = '',
    String city = '',
  }) async {
    try {
      Query<Map<String, dynamic>> q = _societies.limit(30);
      final trimmedCity = city.trim();
      if (trimmedCity.isNotEmpty) {
        q = q.where('city', isEqualTo: trimmedCity);
      }
      final snap = await q.get();
      final all = snap.docs.map(Community.fromFirestore).toList();
      final term = query.trim().toLowerCase();
      if (term.isEmpty) return all;
      return all.where((c) {
        return c.normalizedName.contains(term) ||
            c.code.toLowerCase().contains(term) ||
            c.locality.toLowerCase().contains(term) ||
            c.city.toLowerCase().contains(term);
      }).toList();
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<String> submitJoinRequest({
    required String communityId,
    String block = '',
    String flatNumber = '',
    String memberType = 'resident',
    String invitationSource = 'search',
  }) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) throw AppException('Authentication required.');

      final societyRef = _societies.doc(communityId);
      final [societySnap, userSnap, memberSnap, existingReqSnap] =
          await Future.wait([
        societyRef.get(),
        _firestore.collection(AppConstants.usersCollection).doc(uid).get(),
        societyRef.collection(AppConstants.membersSubcollection).doc(uid).get(),
        societyRef
            .collection(AppConstants.joinRequestsSubcollection)
            .where('userId', isEqualTo: uid)
            .where('status', isEqualTo: 'pending')
            .limit(1)
            .get(),
      ]);

      final sSnap = societySnap as DocumentSnapshot<Map<String, dynamic>>;
      final uSnap = userSnap as DocumentSnapshot<Map<String, dynamic>>;
      final mSnap = memberSnap as DocumentSnapshot<Map<String, dynamic>>;
      final rSnap = existingReqSnap as QuerySnapshot<Map<String, dynamic>>;

      if (!sSnap.exists) throw AppException('Community not found.');
      if (!uSnap.exists) throw AppException('Complete your profile first.');
      if (mSnap.exists && mSnap.data()?['membershipStatus'] == 'active') {
        throw AppException('You are already an active member.');
      }
      if (rSnap.docs.isNotEmpty) {
        throw AppException('You already have a pending join request.');
      }

      final society = sSnap.data()!;
      if (society['approvalMode'] == 'inviteOnly' &&
          invitationSource == 'search') {
        throw AppException('This community is invite-only.');
      }

      final userData = uSnap.data()!;
      final now = FieldValue.serverTimestamp();

      if (society['approvalMode'] == 'open') {
        final batch = _firestore.batch();
        batch.set(
          societyRef.collection(AppConstants.membersSubcollection).doc(uid),
          {
            'userId': uid,
            'displayName': userData['displayName'],
            'username': userData['username'],
            'photoUrl': userData['photoUrl'],
            'role': 'member',
            'membershipStatus': 'active',
            'block': block.trim(),
            'flatNumber': flatNumber.trim(),
            'memberType': memberType,
            'joinedAt': now,
            'approvedBy': 'system_open_join',
            'approvedAt': now,
          },
        );
        batch.set(
          _firestore
              .collection(AppConstants.usersCollection)
              .doc(uid)
              .collection(AppConstants.membershipsSubcollection)
              .doc(communityId),
          {
            'communityId': communityId,
            'communityName': society['name'],
            'communityType': society['communityType'],
            'role': 'member',
            'membershipStatus': 'active',
            'logoUrl': society['logoUrl'],
            'joinedAt': now,
          },
        );
        batch.update(societyRef, {'memberCount': FieldValue.increment(1)});
        await batch.commit();
        return 'approved';
      }

      final reqRef =
          societyRef.collection(AppConstants.joinRequestsSubcollection).doc();
      await reqRef.set({
        'requestId': reqRef.id,
        'userId': uid,
        'displayName': userData['displayName'],
        'username': userData['username'],
        'photoUrl': userData['photoUrl'],
        'requestedBlock': block.trim(),
        'flatNumber': flatNumber.trim(),
        'memberType': memberType,
        'invitationSource': invitationSource,
        'status': 'pending',
        'requestedAt': now,
        'reviewedBy': null,
        'reviewedAt': null,
        'rejectionReason': null,
      });
      return 'pending';
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> cancelJoinRequest(String communityId, String requestId) async {
    try {
      await _societies
          .doc(communityId)
          .collection(AppConstants.joinRequestsSubcollection)
          .doc(requestId)
          .update({'status': 'cancelled'});
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Stream<List<JoinRequest>> watchUserJoinRequests(
    String communityId,
    String userId,
  ) {
    return _societies
        .doc(communityId)
        .collection(AppConstants.joinRequestsSubcollection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snap) => snap.docs.map(JoinRequest.fromFirestore).toList());
  }

  Stream<List<JoinRequest>> watchPendingJoinRequests(String communityId) {
    return _societies
        .doc(communityId)
        .collection(AppConstants.joinRequestsSubcollection)
        .where('status', isEqualTo: 'pending')
        .orderBy('requestedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(JoinRequest.fromFirestore).toList());
  }

  Future<void> reviewJoinRequest({
    required String communityId,
    required String requestId,
    required String decision,
    String rejectionReason = '',
  }) async {
    try {
      final reviewerId = _auth.currentUser?.uid;
      if (reviewerId == null) throw AppException('Authentication required.');

      final societyRef = _societies.doc(communityId);
      final reqRef =
          societyRef.collection(AppConstants.joinRequestsSubcollection).doc(requestId);

      await _firestore.runTransaction((tx) async {
        final [societySnap, reqSnap] = await Future.wait([
          tx.get(societyRef),
          tx.get(reqRef),
        ]);
        if (!societySnap.exists || !reqSnap.exists) {
          throw AppException('Join request or community not found.');
        }
        final reqData = reqSnap.data()!;
        if (reqData['status'] != 'pending') {
          throw AppException('Request has already been reviewed.');
        }

        final now = FieldValue.serverTimestamp();
        tx.update(reqRef, {
          'status': decision,
          'reviewedBy': reviewerId,
          'reviewedAt': now,
          'rejectionReason':
              decision == 'rejected' && rejectionReason.trim().isNotEmpty
                  ? rejectionReason.trim()
                  : null,
        });

        if (decision == 'approved') {
          final society = societySnap.data()!;
          final targetUid = reqData['userId'] as String;
          tx.set(
            societyRef
                .collection(AppConstants.membersSubcollection)
                .doc(targetUid),
            {
              'userId': targetUid,
              'displayName': reqData['displayName'],
              'username': reqData['username'],
              'photoUrl': reqData['photoUrl'],
              'role': 'member',
              'membershipStatus': 'active',
              'block': reqData['requestedBlock'] ?? '',
              'flatNumber': reqData['flatNumber'] ?? '',
              'memberType': reqData['memberType'] ?? 'resident',
              'joinedAt': now,
              'approvedBy': reviewerId,
              'approvedAt': now,
            },
          );
          tx.set(
            _firestore
                .collection(AppConstants.usersCollection)
                .doc(targetUid)
                .collection(AppConstants.membershipsSubcollection)
                .doc(communityId),
            {
              'communityId': communityId,
              'communityName': society['name'],
              'communityType': society['communityType'],
              'role': 'member',
              'membershipStatus': 'active',
              'logoUrl': society['logoUrl'],
              'joinedAt': now,
            },
          );
          tx.update(societyRef, {'memberCount': FieldValue.increment(1)});
        }
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Stream<List<CommunityMember>> watchMembers(String communityId) {
    return _societies
        .doc(communityId)
        .collection(AppConstants.membersSubcollection)
        .snapshots()
        .map((snap) => snap.docs.map(CommunityMember.fromFirestore).toList());
  }

  Stream<CommunityMember?> watchMyMembership(
    String communityId,
    String userId,
  ) {
    return _societies
        .doc(communityId)
        .collection(AppConstants.membersSubcollection)
        .doc(userId)
        .snapshots()
        .map((doc) => doc.exists ? CommunityMember.fromFirestore(doc) : null);
  }

  Future<void> assignMemberRole({
    required String communityId,
    required String targetUserId,
    required String role,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.update(
        _societies
            .doc(communityId)
            .collection(AppConstants.membersSubcollection)
            .doc(targetUserId),
        {'role': role},
      );
      batch.update(
        _firestore
            .collection(AppConstants.usersCollection)
            .doc(targetUserId)
            .collection(AppConstants.membershipsSubcollection)
            .doc(communityId),
        {'role': role},
      );
      await batch.commit();
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> removeOrSuspendMember({
    required String communityId,
    required String targetUserId,
    required String action,
  }) async {
    try {
      final societyRef = _societies.doc(communityId);
      final targetRef =
          societyRef.collection(AppConstants.membersSubcollection).doc(targetUserId);
      final targetSnap = await targetRef.get();
      if (!targetSnap.exists) throw AppException('Member not found.');

      final newStatus = action == 'suspend' ? 'suspended' : 'removed';
      final batch = _firestore.batch();
      batch.update(targetRef, {'membershipStatus': newStatus});
      batch.delete(
        _firestore
            .collection(AppConstants.usersCollection)
            .doc(targetUserId)
            .collection(AppConstants.membershipsSubcollection)
            .doc(communityId),
      );
      if (targetSnap.data()?['membershipStatus'] == 'active') {
        batch.update(societyRef, {'memberCount': FieldValue.increment(-1)});
      }
      await batch.commit();
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> transferOwnership({
    required String communityId,
    required String newOwnerId,
  }) async {
    try {
      final actorId = _auth.currentUser?.uid;
      if (actorId == null) throw AppException('Authentication required.');

      final societyRef = _societies.doc(communityId);
      final batch = _firestore.batch();
      batch.update(societyRef, {
        'ownerId': newOwnerId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(
        societyRef.collection(AppConstants.membersSubcollection).doc(actorId),
        {'role': 'admin'},
      );
      batch.update(
        societyRef.collection(AppConstants.membersSubcollection).doc(newOwnerId),
        {'role': 'owner'},
      );
      batch.update(
        _firestore
            .collection(AppConstants.usersCollection)
            .doc(actorId)
            .collection(AppConstants.membershipsSubcollection)
            .doc(communityId),
        {'role': 'admin'},
      );
      batch.update(
        _firestore
            .collection(AppConstants.usersCollection)
            .doc(newOwnerId)
            .collection(AppConstants.membershipsSubcollection)
            .doc(communityId),
        {'role': 'owner'},
      );
      await batch.commit();
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> updateCommunitySettings({
    required String communityId,
    String? name,
    String? description,
    String? address,
    String? logoUrl,
    String? approvalMode,
    List<String>? blocks,
    CommunitySettings? settings,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (name != null) {
        updates['name'] = name.trim();
        updates['normalizedName'] = name.trim().toLowerCase();
      }
      if (description != null) updates['description'] = description.trim();
      if (address != null) updates['address'] = address.trim();
      if (logoUrl != null) updates['logoUrl'] = logoUrl;
      if (approvalMode != null) updates['approvalMode'] = approvalMode;
      if (blocks != null) updates['blocks'] = blocks;
      if (settings != null) updates['settings'] = settings.toMap();

      await _societies.doc(communityId).update(updates);
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Stream<List<Invitation>> watchInvitations(String communityId) {
    return _societies
        .doc(communityId)
        .collection(AppConstants.invitationsSubcollection)
        .snapshots()
        .map((snap) => snap.docs.map(Invitation.fromFirestore).toList());
  }

  Future<Invitation> createInvitation({
    required String communityId,
    required String createdBy,
    String invitationType = 'society',
    String? targetGroupId,
    int maxUses = 25,
    int validDays = 7,
    bool approvalRequired = true,
  }) async {
    try {
      final ref = _societies
          .doc(communityId)
          .collection(AppConstants.invitationsSubcollection)
          .doc();
      final expiresAt = DateTime.now().add(Duration(days: validDays));
      await ref.set({
        'invitationId': ref.id,
        'communityId': communityId,
        'invitationType': invitationType,
        'targetGroupId': ?targetGroupId,
        'createdBy': createdBy,
        'expiresAt': Timestamp.fromDate(expiresAt),
        'maxUses': maxUses,
        'currentUses': 0,
        'approvalRequired': approvalRequired,
        'status': 'active',
      });
      final snap = await ref.get();
      return Invitation.fromFirestore(snap);
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> revokeInvitation(String communityId, String invitationId) async {
    try {
      await _societies
          .doc(communityId)
          .collection(AppConstants.invitationsSubcollection)
          .doc(invitationId)
          .update({'status': 'revoked'});
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<Map<String, dynamic>> redeemInvitation({
    required String communityId,
    required String invitationId,
  }) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) throw AppException('Authentication required.');

      final societyRef = _societies.doc(communityId);
      final invRef =
          societyRef.collection(AppConstants.invitationsSubcollection).doc(invitationId);
      final userRef = _firestore.collection(AppConstants.usersCollection).doc(uid);

      return await _firestore.runTransaction((tx) async {
        final [societySnap, invSnap, userSnap, memberSnap] = await Future.wait([
          tx.get(societyRef),
          tx.get(invRef),
          tx.get(userRef),
          tx.get(societyRef.collection(AppConstants.membersSubcollection).doc(uid)),
        ]);

        if (!societySnap.exists || !invSnap.exists) {
          throw AppException('Invitation not found.');
        }
        if (!userSnap.exists) {
          throw AppException('Complete your profile first.');
        }

        final inv = invSnap.data()!;
        if (inv['status'] != 'active') {
          throw AppException('This invitation is no longer active.');
        }
        final expiresAt = inv['expiresAt'] as Timestamp?;
        if (expiresAt != null && expiresAt.toDate().isBefore(DateTime.now())) {
          throw AppException('This invitation has expired.');
        }
        final maxUses = (inv['maxUses'] as num?)?.toInt();
        final currentUses = (inv['currentUses'] as num?)?.toInt() ?? 0;
        if (maxUses != null && currentUses >= maxUses) {
          throw AppException('Invitation usage limit reached.');
        }

        final now = FieldValue.serverTimestamp();
        final society = societySnap.data()!;
        final userData = userSnap.data()!;

        tx.update(invRef, {'currentUses': FieldValue.increment(1)});

        if (memberSnap.exists &&
            memberSnap.data()?['membershipStatus'] == 'active') {
          return {'status': 'already_member', 'communityId': communityId};
        }

        if (inv['approvalRequired'] == true) {
          final reqRef = societyRef
              .collection(AppConstants.joinRequestsSubcollection)
              .doc();
          tx.set(reqRef, {
            'requestId': reqRef.id,
            'userId': uid,
            'displayName': userData['displayName'],
            'username': userData['username'],
            'photoUrl': userData['photoUrl'],
            'requestedBlock': '',
            'flatNumber': '',
            'memberType': 'resident',
            'invitationSource': 'invitation:$invitationId',
            'status': 'pending',
            'requestedAt': now,
            'reviewedBy': null,
            'reviewedAt': null,
            'rejectionReason': null,
          });
          return {'status': 'pending', 'communityId': communityId};
        }

        tx.set(
          societyRef.collection(AppConstants.membersSubcollection).doc(uid),
          {
            'userId': uid,
            'displayName': userData['displayName'],
            'username': userData['username'],
            'photoUrl': userData['photoUrl'],
            'role': 'member',
            'membershipStatus': 'active',
            'block': '',
            'flatNumber': '',
            'memberType': 'resident',
            'joinedAt': now,
            'approvedBy': 'invitation:$invitationId',
            'approvedAt': now,
          },
        );
        tx.set(
          userRef
              .collection(AppConstants.membershipsSubcollection)
              .doc(communityId),
          {
            'communityId': communityId,
            'communityName': society['name'],
            'communityType': society['communityType'],
            'role': 'member',
            'membershipStatus': 'active',
            'logoUrl': society['logoUrl'],
            'joinedAt': now,
          },
        );
        tx.update(societyRef, {'memberCount': FieldValue.increment(1)});
        return {'status': 'approved', 'communityId': communityId};
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }
}
