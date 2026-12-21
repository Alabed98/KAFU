/// Global non-secret constants for KAFU.
abstract final class AppConstants {
  /// Maximum members allowed in a single KAFU group (PRD §1, GRP-3).
  static const int maxGroupMembers = 10;

  /// Required EU Firebase region for Firestore, Storage, and Functions (PRD §6).
  static const String firebaseRegion = 'europe-west3';

  /// Default Firebase project ID for local emulator development.
  static const String localEmulatorProjectId = 'demo-kafu-local';

  /// Maximum size in bytes for avatar and image uploads (10 MB, PRD §6).
  static const int maxAvatarSizeBytes = 10 * 1024 * 1024;
  static const int maxImageSizeBytes = 10 * 1024 * 1024;

  /// Maximum size in bytes for video uploads (100 MB, PRD §6).
  static const int maxVideoSizeBytes = 100 * 1024 * 1024;

  /// Maximum duration in seconds for voice messages (5 minutes, PRD §6).
  static const int maxVoiceDurationSeconds = 5 * 60;

  /// Maximum size in bytes for voice/audio uploads (15 MB, storage.rules).
  static const int maxAudioSizeBytes = 15 * 1024 * 1024;

  /// Canonical document ID of a group's main chat room (CHAT-1).
  static const String groupMainChatId = 'group_main';

  /// Default page sizes for paginated streams and queries (CHAT-6, HOME-4).
  static const int defaultChatPageSize = 30;
  static const int defaultActivityPageSize = 25;

  /// Input length limits aligned with Firestore Security Rules.
  static const int maxChatMessageLength = 4000;
  static const int maxPollQuestionLength = 200;
  static const int minPollOptions = 2;
  static const int maxPollOptions = 10;
  static const int maxEventTitleLength = 120;
  static const int maxEventDescriptionLength = 2000;
  static const int maxEventLocationLength = 200;
  static const int maxEventCommentLength = 1000;

  /// Restaurant voting limits aligned with Firestore & Storage Security Rules (RES-1..3).
  static const int maxRestaurantNameLength = 120;
  static const int maxRestaurantAddressLength = 200;
  static const int maxRestaurantNotesLength = 1000;
  static const int maxRestaurantImages = 5;
  static const int minRestaurantPriceLevel = 1;
  static const int maxRestaurantPriceLevel = 4;
  static const int maxRestaurantRoundTitleLength = 120;
  static const int minRestaurantRoundCandidates = 2;
  static const int maxRestaurantRoundCandidates = 20;

  /// Football prediction & scoring constants (FB-1..7, PRD §4.6).
  static const int minPredictedGoals = 0;
  static const int maxPredictedGoals = 20;
  static const int footballExactPoints = 5;
  static const int footballGoalDiffPoints = 3;
  static const int footballTendencyPoints = 1;
  static const int footballFirstTo100Target = 100;
  static const String footballCompetitionBundesliga = 'bundesliga';
  static const String footballCompetitionChampionsLeague = 'champions_league';
  static const String footballOverallLeaderboardId = 'overall';
  static const String footballChallengeBestMatchdayId = 'best_matchday';
  static const String footballChallengeFirstTo100Id = 'first_to_100';
  static const String footballChallengeMostExactId = 'most_exact';

  /// Notification & FCM token limits aligned with Firestore Security Rules (PRD §4.9).
  static const int maxFcmTokensPerUser = 10;
  static const int defaultNotificationsPageSize = 50;

  /// Default reminder offsets before an event starts (EVT-6, ADR-003).
  static const int eventReminderPrimaryHours = 24;
  static const int eventReminderSecondaryHours = 2;

  /// Validity window for group invitation codes in days (GRP-2).
  static const int invitationValidityDays = 7;

  /// Minimum interactive touch target size in logical pixels (WCAG / PRD §6).
  static const double minTouchTargetSize = 48.0;

  /// Local Firebase Emulator Suite default ports.
  static const int authEmulatorPort = 9099;
  static const int firestoreEmulatorPort = 8080;
  static const int storageEmulatorPort = 9199;
  static const int functionsEmulatorPort = 5001;
}
