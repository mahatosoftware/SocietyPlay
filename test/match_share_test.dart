import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/core/constants/app_constants.dart';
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
  });
}
