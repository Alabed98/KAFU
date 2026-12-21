/// Typed route paths for KAFU GoRouter navigation (PRD §3).
abstract final class AppRoutes {
  // Startup: neutral loading screen while the auth session resolves.
  // Internal only; never a valid deep-link target (see resolveDeepLinkRoute).
  static const String splash = '/splash';

  // Auth
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String profileSetup = '/profile-setup';

  // Group onboarding
  static const String groupGate = '/group-gate';
  static const String groupCreate = '/group-create';
  static const String groupJoin = '/group-join';

  // 5-tab main navigation (PRD §3)
  static const String home = '/home';
  static const String chat = '/chat';
  static const String events = '/events';
  static const String football = '/football';
  static const String kafu = '/kafu';

  // Nested tab sub-routes
  static const String chatRoomSegment = ':chatId';
  static const String chatRoomPattern = '/chat/:chatId';
  static String chatRoom(String chatId) =>
      '$chat/${Uri.encodeComponent(chatId)}';

  static const String eventCreateSegment = 'create';
  static const String eventCreate = '/events/create';
  static const String eventDetailSegment = ':eventId';
  static const String eventDetailPattern = '/events/:eventId';
  static String eventDetail(String eventId) =>
      '$events/${Uri.encodeComponent(eventId)}';
  static const String eventEditSegment = 'edit';
  static const String eventEditPattern = '/events/:eventId/edit';
  static String eventEdit(String eventId) =>
      '$events/${Uri.encodeComponent(eventId)}/$eventEditSegment';

  static const String kafuGroupManagementSegment = 'group-management';
  static const String kafuGroupManagement = '/kafu/group-management';
  static const String kafuMemberProfileSegment = 'members/:uid';
  static const String kafuMemberProfilePattern = '/kafu/members/:uid';
  static String kafuMemberProfile(String uid) =>
      '$kafu/members/${Uri.encodeComponent(uid)}';

  // Phase 3: Restaurant voting (RES-1..3)
  static const String restaurants = '/restaurants';
  static const String restaurantProposeSegment = 'propose';
  static const String restaurantPropose = '/restaurants/propose';
  static const String restaurantRoundDetailSegment = 'rounds/:roundId';
  static const String restaurantRoundDetailPattern =
      '/restaurants/rounds/:roundId';
  static String restaurantRoundDetail(String roundId) =>
      '$restaurants/rounds/${Uri.encodeComponent(roundId)}';

  // Phase 3: Football match detail & predictions (FB-1..7)
  static const String footballMatchDetailSegment = 'matches/:matchId';
  static const String footballMatchDetailPattern = '/football/matches/:matchId';
  static String footballMatchDetail(String matchId) =>
      '$football/matches/${Uri.encodeComponent(matchId)}';

  // Phase 3: Notifications inbox (PRD §4.9)
  static const String notifications = '/notifications';

  // Settings (reachable via top-right profile avatar)
  static const String settings = '/settings';
  static const String settingsProfileSegment = 'profile';
  static const String settingsProfile = '/settings/profile';
  static const String settingsPasswordSegment = 'password';
  static const String settingsPassword = '/settings/password';
  static const String settingsNotificationsSegment = 'notifications';
  static const String settingsNotifications = '/settings/notifications';

  static const Set<String> unauthenticatedPaths = <String>{
    login,
    register,
    forgotPassword,
  };

  static const Set<String> groupOnboardingPaths = <String>{
    groupGate,
    groupCreate,
    groupJoin,
  };

  static bool isSettingsPath(String location) =>
      location == settings || location.startsWith('$settings/');

  static bool isNotificationsPath(String location) =>
      location == notifications || location.startsWith('$notifications/');

  /// Routes pushed above the 5-tab shell on the root navigator.
  static bool isRootOverlayPath(String location) =>
      isSettingsPath(location) || isNotificationsPath(location);

  /// Validates and normalizes an internal deep-link [rawRoute] (e.g. from FCM
  /// push payloads, notification inbox items, or activity feed entries) against
  /// the active KAFU route table.
  ///
  /// Returns the normalized internal route if valid, or `null` if malformed,
  /// external, or pointing to an inactive route.
  static String? resolveDeepLinkRoute(String? rawRoute) {
    if (rawRoute == null) {
      return null;
    }
    final route = rawRoute.trim();
    if (route.isEmpty ||
        !route.startsWith('/') ||
        route.startsWith('//') ||
        route.contains('://') ||
        route.contains('\\') ||
        route.contains('..') ||
        route.contains('?') ||
        route.contains('#') ||
        RegExp(r'[\x00-\x1F\x7F\s]').hasMatch(route)) {
      return null;
    }

    final segments = route
        .split('/')
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    if (segments.isEmpty) {
      return null;
    }

    return switch (segments) {
      ['home'] => home,
      ['chat'] => chat,
      ['chat', final chatId] when chatId.isNotEmpty => '$chat/$chatId',
      ['events'] => events,
      ['events', 'create'] => eventCreate,
      ['events', final eventId] when eventId.isNotEmpty => '$events/$eventId',
      ['events', final eventId, 'edit'] when eventId.isNotEmpty =>
        '$events/$eventId/$eventEditSegment',
      ['football'] => football,
      ['football', 'matches', final matchId] when matchId.isNotEmpty =>
        '$football/matches/$matchId',
      ['kafu'] => kafu,
      ['kafu', 'group-management'] => kafuGroupManagement,
      ['kafu', 'members', final uid] when uid.isNotEmpty =>
        '$kafu/members/$uid',
      ['notifications'] => notifications,
      ['settings'] => settings,
      ['settings', 'profile'] => settingsProfile,
      ['settings', 'password'] => settingsPassword,
      ['settings', 'notifications'] => settingsNotifications,
      _ => null,
    };
  }
}
