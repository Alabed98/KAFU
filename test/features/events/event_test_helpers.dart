import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/group_event.dart';
import 'package:kafu/models/group_member.dart';
import 'package:kafu/models/user_profile.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/event_providers.dart';
import 'package:kafu/providers/group_providers.dart';
import 'package:kafu/repositories/event_repository.dart';
import 'package:kafu/repositories/group_repository.dart';
import 'package:kafu/theme/kafu_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class MockEventRepository extends Mock implements EventRepository {}

class MockGroupRepository extends Mock implements GroupRepository {}

AppSessionState buildTestSession({
  String uid = 'uid-creator',
  String displayName = 'Alex',
  String groupId = 'grp-1',
}) {
  final now = DateTime.utc(2026, 12, 8, 12, 0);
  final profile = UserProfile(
    uid: uid,
    username: displayName.toLowerCase(),
    displayName: displayName,
    activeGroupId: groupId,
    createdAt: now,
    updatedAt: now,
  );
  return AppSessionState.authenticated(
    uid: uid,
    profile: profile,
    activeGroupId: groupId,
  );
}

GroupEvent buildTestEvent({
  String id = 'evt-1',
  String groupId = 'grp-1',
  String title = 'Freitagabend in der Altstadt',
  String description = 'Treffen vor dem Brunnen.',
  EventCategory category = EventCategory.downtown,
  DateTime? startAt,
  String location = 'Marktplatz',
  int? budgetCents = 2500,
  String createdBy = 'uid-creator',
  String createdByName = 'Alex',
}) {
  final now = DateTime.utc(2026, 12, 8, 12, 0);
  return GroupEvent(
    id: id,
    groupId: groupId,
    title: title,
    description: description,
    category: category,
    startAt: startAt ?? DateTime.now().toUtc().add(const Duration(days: 3)),
    location: location,
    budgetCents: budgetCents,
    createdBy: createdBy,
    createdByName: createdByName,
    createdAt: now,
    updatedAt: now,
  );
}

List<GroupMember> buildTestMembers() {
  final joined = DateTime.utc(2026, 1, 10, 12, 0);
  return <GroupMember>[
    GroupMember(
      uid: 'uid-admin',
      role: GroupMemberRole.admin,
      displayName: 'Samira',
      username: 'samira',
      joinedAt: joined,
    ),
    GroupMember(
      uid: 'uid-creator',
      role: GroupMemberRole.member,
      displayName: 'Alex',
      username: 'alex',
      joinedAt: joined,
    ),
    GroupMember(
      uid: 'uid-member',
      role: GroupMemberRole.member,
      displayName: 'Lukas',
      username: 'lukas',
      joinedAt: joined,
    ),
  ];
}

Widget wrapWithProviders({
  required Widget child,
  required AppSessionState session,
  required MockEventRepository eventRepository,
  MockGroupRepository? groupRepository,
}) {
  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(session),
      eventRepositoryProvider.overrideWithValue(eventRepository),
      if (groupRepository != null)
        groupRepositoryProvider.overrideWithValue(groupRepository),
    ],
    child: MaterialApp(
      theme: KafuTheme.dark(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

Widget wrapWithRouter({
  required GoRouter router,
  required AppSessionState session,
  required MockEventRepository eventRepository,
  MockGroupRepository? groupRepository,
}) {
  return ProviderScope(
    overrides: [
      appSessionProvider.overrideWithValue(session),
      eventRepositoryProvider.overrideWithValue(eventRepository),
      if (groupRepository != null)
        groupRepositoryProvider.overrideWithValue(groupRepository),
    ],
    child: MaterialApp.router(
      theme: KafuTheme.dark(),
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}
