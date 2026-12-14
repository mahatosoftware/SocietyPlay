class AppConstants {
  AppConstants._();

  static const String appName = 'SocietyPlay';
  static const String tagline = 'Your Society. Your Team. Your Game.';
  static const String packageId = 'in.mahato.societyplay';
  static const String defaultCountry = 'India';

  // Firestore Collections
  static const String usersCollection = 'users';
  static const String membershipsSubcollection = 'memberships';
  static const String usernamesCollection = 'usernames';
  static const String societiesCollection = 'societies';
  static const String membersSubcollection = 'members';
  static const String joinRequestsSubcollection = 'joinRequests';
  static const String invitationsSubcollection = 'invitations';
  static const String groupsSubcollection = 'groups';
  static const String matchesSubcollection = 'matches';
  static const String purchasesSubcollection = 'purchases';
  static const String contributionsSubcollection = 'contributions';
  static const String equipmentSubcollection = 'equipment';
  static const String transactionsSubcollection = 'transactions';

  // Community Types
  static const String residentialSociety = 'residentialSociety';
  static const String privateCommunity = 'privateCommunity';

  // Society Sub-Types
  static const List<String> societyTypes = [
    'apartmentSociety',
    'gatedCommunity',
    'residentialColony',
    'other',
  ];

  static String societyTypeLabel(String type) {
    switch (type) {
      case 'apartmentSociety':
        return 'Apartment Society';
      case 'gatedCommunity':
        return 'Gated Community';
      case 'residentialColony':
        return 'Residential Colony';
      case 'privatePlay':
        return 'Private Play Community';
      default:
        return 'Other Residential Community';
    }
  }

  // Sport Types
  static const List<String> sportTypes = [
    'Cricket',
    'Football',
    'Badminton',
    'Kids Play',
    'Table Tennis',
    'Basketball',
    'Volleyball',
    'Chess',
    'Walking / Running',
    'Other',
  ];

  // Equipment Categories
  static const List<String> equipmentCategories = [
    'Cricket',
    'Football',
    'Badminton',
    'Indoor Games',
    'Fitness',
    'Kids Play',
    'Other',
  ];
}
