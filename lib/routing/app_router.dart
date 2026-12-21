import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/features/auth/screens/forgot_password_screen.dart';
import 'package:kafu/features/auth/screens/login_screen.dart';
import 'package:kafu/features/auth/screens/profile_setup_screen.dart';
import 'package:kafu/features/auth/screens/register_screen.dart';
import 'package:kafu/features/auth/screens/splash_screen.dart';
import 'package:kafu/features/chat/screens/chat_room_screen.dart';
import 'package:kafu/features/chat/screens/chat_screen.dart';
import 'package:kafu/features/events/screens/event_detail_screen.dart';
import 'package:kafu/features/events/screens/event_form_screen.dart';
import 'package:kafu/features/events/screens/events_screen.dart';
import 'package:kafu/features/football/screens/football_match_detail_screen.dart';
import 'package:kafu/features/football/screens/football_screen.dart';
import 'package:kafu/features/group/screens/create_group_screen.dart';
import 'package:kafu/features/group/screens/group_gate_screen.dart';
import 'package:kafu/features/group/screens/join_group_screen.dart';
import 'package:kafu/features/home/screens/home_screen.dart';
import 'package:kafu/features/kafu/screens/group_management_screen.dart';
import 'package:kafu/features/kafu/screens/kafu_tab_screen.dart';
import 'package:kafu/features/kafu/screens/member_profile_screen.dart';
import 'package:kafu/features/notifications/screens/notification_settings_screen.dart';
import 'package:kafu/features/notifications/screens/notifications_screen.dart';
import 'package:kafu/features/settings/screens/change_password_screen.dart';
import 'package:kafu/features/settings/screens/edit_profile_screen.dart';
import 'package:kafu/features/settings/screens/settings_screen.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/routing/app_routes.dart';
import 'package:kafu/widgets/kafu_app_shell.dart';
import 'package:material_ui/material_ui.dart';

/// Pure redirect resolver for KAFU authentication, profile, and group guards.
///
/// While the session is still resolving, every location is held on the
/// neutral [AppRoutes.splash] screen so protected UI (tab shell, settings)
/// is never rendered before authentication is known.
String? redirectForSession(AppSessionState session, String location) {
  switch (session.status) {
    case AppSessionStatus.loading:
      return location == AppRoutes.splash ? null : AppRoutes.splash;

    case AppSessionStatus.unauthenticated:
      if (AppRoutes.unauthenticatedPaths.contains(location)) {
        return null;
      }
      return AppRoutes.login;

    case AppSessionStatus.needsProfile:
      if (location == AppRoutes.profileSetup) {
        return null;
      }
      return AppRoutes.profileSetup;

    case AppSessionStatus.needsGroup:
      if (AppRoutes.groupOnboardingPaths.contains(location) ||
          AppRoutes.isSettingsPath(location)) {
        return null;
      }
      return AppRoutes.groupGate;

    case AppSessionStatus.authenticated:
      final isAuthOrGate =
          AppRoutes.unauthenticatedPaths.contains(location) ||
          location == AppRoutes.splash ||
          location == AppRoutes.profileSetup ||
          location == AppRoutes.groupGate;
      if (isAuthOrGate) {
        return AppRoutes.home;
      }
      return null;
  }
}

/// Global GoRouter instance with 5 independent tab stacks and session guards.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _SessionRefreshListenable(ref);
  ref.onDispose(refreshListenable.dispose);

  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final homeBranchKey = GlobalKey<NavigatorState>(debugLabel: 'homeBranch');
  final chatBranchKey = GlobalKey<NavigatorState>(debugLabel: 'chatBranch');
  final eventsBranchKey = GlobalKey<NavigatorState>(debugLabel: 'eventsBranch');
  final footballBranchKey = GlobalKey<NavigatorState>(
    debugLabel: 'footballBranch',
  );
  final kafuBranchKey = GlobalKey<NavigatorState>(debugLabel: 'kafuBranch');

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final session = ref.read(appSessionProvider);
      return redirectForSession(session, state.matchedLocation);
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.profileSetup,
        builder: (context, state) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: AppRoutes.groupGate,
        builder: (context, state) => const GroupGateScreen(),
      ),
      GoRoute(
        path: AppRoutes.groupCreate,
        builder: (context, state) => const CreateGroupScreen(),
      ),
      GoRoute(
        path: AppRoutes.groupJoin,
        builder: (context, state) =>
            JoinGroupScreen(initialCode: state.uri.queryParameters['code']),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.settingsProfileSegment,
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) => const EditProfileScreen(),
          ),
          GoRoute(
            path: AppRoutes.settingsPasswordSegment,
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) => const ChangePasswordScreen(),
          ),
          GoRoute(
            path: AppRoutes.settingsNotificationsSegment,
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) => const NotificationSettingsScreen(),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return KafuAppShell(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            navigatorKey: homeBranchKey,
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: chatBranchKey,
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.chat,
                builder: (context, state) => const ChatScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: AppRoutes.chatRoomSegment,
                    builder: (context, state) => ChatRoomScreen(
                      chatId:
                          state.pathParameters['chatId'] ??
                          AppConstants.groupMainChatId,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: eventsBranchKey,
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.events,
                builder: (context, state) => const EventsScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: AppRoutes.eventCreateSegment,
                    builder: (context, state) => const EventFormScreen(),
                  ),
                  GoRoute(
                    path: AppRoutes.eventDetailSegment,
                    builder: (context, state) => EventDetailScreen(
                      eventId: state.pathParameters['eventId'] ?? '',
                    ),
                    routes: <RouteBase>[
                      GoRoute(
                        path: AppRoutes.eventEditSegment,
                        builder: (context, state) => EventFormScreen(
                          eventId: state.pathParameters['eventId'],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: footballBranchKey,
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.football,
                builder: (context, state) => const FootballScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: AppRoutes.footballMatchDetailSegment,
                    builder: (context, state) => FootballMatchDetailScreen(
                      matchId: state.pathParameters['matchId'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: kafuBranchKey,
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.kafu,
                builder: (context, state) => const KafuTabScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: AppRoutes.kafuGroupManagementSegment,
                    builder: (context, state) => const GroupManagementScreen(),
                  ),
                  GoRoute(
                    path: AppRoutes.kafuMemberProfileSegment,
                    builder: (context, state) => MemberProfileScreen(
                      memberUid: state.pathParameters['uid'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

class _SessionRefreshListenable extends ChangeNotifier {
  _SessionRefreshListenable(Ref ref) {
    _subscription = ref.listen<AppSessionState>(
      appSessionProvider,
      (_, _) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AppSessionState> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}
