import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/utils/code_generator.dart';
import 'package:societyplay/data/models/sports_models.dart';

void main() {
  group('Match sharing', () {
    test('AppConstants.matchUrl builds shareable URL with matchId and communityId', () {
      final url = AppConstants.matchUrl(
        communityId: 'comm_123',
        matchId: 'match_abc',
      );
      expect(url, 'https://societyplay.mahato.in/games/match_abc?c=comm_123');
    });

    test('MatchEvent.shareUri and shareText include unique matchId and link', () {
      final match = MatchEvent(
        matchId: 'match_xyz_789',
        communityId: 'comm_456',
        groupId: 'general',
        matchName: 'Sunday Box Cricket',
        sportType: 'Cricket',
        location: 'Society Turf',
        scheduledDate: DateTime(2026, 12, 20),
        startTime: '07:00 AM',
        endTime: '09:00 AM',
        organizerId: 'user_1',
        participantLimit: 12,
        participants: const ['user_1', 'user_2'],
        status: 'registrationOpen',
      );

      expect(
        match.shareUri,
        'https://societyplay.mahato.in/games/match_xyz_789?c=comm_456',
      );

      final text = match.shareText(dateLabel: '20 Dec 2026');
      expect(text, contains('Sunday Box Cricket (Cricket)'));
      expect(text, contains('Match ID: match_xyz_789'));
      expect(text, contains('When: 20 Dec 2026 • 07:00 AM - 09:00 AM'));
      expect(text, contains('Location: Society Turf'));
      expect(text, contains('Players: 2/12'));
      expect(
        text,
        contains('Link: https://societyplay.mahato.in/games/match_xyz_789?c=comm_456'),
      );
    });

    test('CodeGenerator.generateId creates 7-char uppercase IDs without confusing chars', () {
      final validPattern = RegExp(r'^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{7}$');
      for (var i = 0; i < 50; i++) {
        final id = CodeGenerator.generateId(length: 7);
        expect(id, matches(validPattern));
        expect(id, isNot(contains(RegExp(r'[01IO]'))));
      }
    });

    test('MatchEvent.isUpcoming and isWithinNextDays exclude past-due matches', () {
      final now = DateTime(2026, 12, 16, 11, 30);

      MatchEvent buildAt(DateTime scheduledDate) => MatchEvent(
            matchId: 'ABC2345',
            communityId: 'comm_1',
            groupId: 'general',
            matchName: 'Test Match',
            sportType: 'Cricket',
            location: 'Turf',
            scheduledDate: scheduledDate,
            startTime: '07:00 AM',
            endTime: '09:00 AM',
            organizerId: 'user_1',
            participantLimit: 12,
            status: 'registrationOpen',
          );

      final yesterday = buildAt(DateTime(2026, 12, 15));
      final todayMidnight = buildAt(DateTime(2026, 12, 16));
      final in7Days = buildAt(DateTime(2026, 12, 23));
      final in8Days = buildAt(DateTime(2026, 12, 24));
      final in30Days = buildAt(DateTime(2027, 1, 15));
      final in90Days = buildAt(DateTime(2027, 3, 16));
      final in365Days = buildAt(DateTime(2027, 12, 16));
      final in366Days = buildAt(DateTime(2027, 12, 17));

      expect(yesterday.isUpcoming(now: now), isFalse);
      expect(yesterday.isWithinNextDays(365, now: now), isFalse);

      expect(todayMidnight.isUpcoming(now: now), isTrue);
      expect(todayMidnight.isWithinNextDays(7, now: now), isTrue);

      expect(in7Days.isWithinNextDays(7, now: now), isTrue);
      expect(in8Days.isWithinNextDays(7, now: now), isFalse);
      expect(in8Days.isWithinNextDays(30, now: now), isTrue);

      expect(in30Days.isWithinNextDays(30, now: now), isTrue);
      expect(in90Days.isWithinNextDays(30, now: now), isFalse);
      expect(in90Days.isWithinNextDays(90, now: now), isTrue);

      expect(in365Days.isWithinNextDays(365, now: now), isTrue);
      expect(in366Days.isWithinNextDays(365, now: now), isFalse);
    });
  });
}
