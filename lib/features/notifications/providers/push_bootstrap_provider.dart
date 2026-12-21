import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/models/app_notification.dart';
import 'package:kafu/providers/app_session_provider.dart';
import 'package:kafu/providers/notification_providers.dart';
import 'package:kafu/repositories/notification_repository.dart';

/// Immutable state tracking FCM bootstrap, deep-link requests, and foreground
/// push banners (`PRD §4.9`).
@immutable
class PushBootstrapState {
  const PushBootstrapState({
    this.bootstrappedUid,
    this.isRegistering = false,
    this.hasRegisteredToken = false,
    this.pendingDeepLinkRoute,
    this.latestForegroundMessage,
    this.foregroundMessageSequence = 0,
  });

  final String? bootstrappedUid;
  final bool isRegistering;
  final bool hasRegisteredToken;
  final String? pendingDeepLinkRoute;
  final ForegroundPushMessage? latestForegroundMessage;
  final int foregroundMessageSequence;

  PushBootstrapState copyWith({
    String? bootstrappedUid,
    bool clearBootstrappedUid = false,
    bool? isRegistering,
    bool? hasRegisteredToken,
    String? pendingDeepLinkRoute,
    bool clearPendingDeepLinkRoute = false,
    ForegroundPushMessage? latestForegroundMessage,
    bool clearLatestForegroundMessage = false,
    int? foregroundMessageSequence,
  }) {
    return PushBootstrapState(
      bootstrappedUid: clearBootstrappedUid
          ? null
          : (bootstrappedUid ?? this.bootstrappedUid),
      isRegistering: isRegistering ?? this.isRegistering,
      hasRegisteredToken: hasRegisteredToken ?? this.hasRegisteredToken,
      pendingDeepLinkRoute: clearPendingDeepLinkRoute
          ? null
          : (pendingDeepLinkRoute ?? this.pendingDeepLinkRoute),
      latestForegroundMessage: clearLatestForegroundMessage
          ? null
          : (latestForegroundMessage ?? this.latestForegroundMessage),
      foregroundMessageSequence:
          foregroundMessageSequence ?? this.foregroundMessageSequence,
    );
  }
}

/// Manages FCM permission/token bootstrap, token refresh persistence,
/// foreground notifications, and deep-link tap handling (`PRD §4.9`).
class PushBootstrapController extends Notifier<PushBootstrapState> {
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<String>? _tapRouteSub;
  StreamSubscription<ForegroundPushMessage>? _foregroundSub;
  bool _initialRouteChecked = false;
  bool _notificationsEnabled = true;

  @override
  PushBootstrapState build() {
    ref.onDispose(_cancelSubscriptions);
    return const PushBootstrapState();
  }

  NotificationRepository get _repository =>
      ref.read(notificationRepositoryProvider);

  void _cancelSubscriptions() {
    unawaited(_tokenRefreshSub?.cancel());
    unawaited(_tapRouteSub?.cancel());
    unawaited(_foregroundSub?.cancel());
    _tokenRefreshSub = null;
    _tapRouteSub = null;
    _foregroundSub = null;
  }

  /// Synchronizes push listeners and token registration with [session].
  /// Safe to invoke repeatedly on session/settings updates.
  Future<void> syncForSession({
    required AppSessionState session,
    required bool notificationsEnabled,
  }) async {
    _notificationsEnabled = notificationsEnabled;

    if (session.status != AppSessionStatus.authenticated ||
        session.uid == null ||
        session.uid!.isEmpty) {
      if (state.bootstrappedUid != null || _tokenRefreshSub != null) {
        _cancelSubscriptions();
        state = const PushBootstrapState();
      }
      return;
    }

    final uid = session.uid!;
    if (state.bootstrappedUid == uid) {
      return;
    }

    _cancelSubscriptions();
    state = state.copyWith(bootstrappedUid: uid, isRegistering: true);

    _tokenRefreshSub = _repository.onTokenRefresh.listen((token) {
      if (!_notificationsEnabled || !ref.mounted) {
        return;
      }
      unawaited(
        _repository.saveFcmToken(uid: uid, token: token).catchError((_) {}),
      );
    }, onError: (_) {});

    _tapRouteSub = _repository.onSafeNotificationTapRoute.listen((route) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(pendingDeepLinkRoute: route);
    }, onError: (_) {});

    _foregroundSub = _repository.onForegroundMessage.listen((message) {
      if (!_notificationsEnabled || !ref.mounted) {
        return;
      }
      state = state.copyWith(
        latestForegroundMessage: message,
        foregroundMessageSequence: state.foregroundMessageSequence + 1,
      );
    }, onError: (_) {});

    var registered = false;
    if (notificationsEnabled) {
      try {
        registered = await _repository.registerCurrentFcmToken(
          uid: uid,
          requestPermission: true,
        );
      } catch (_) {
        registered = false;
      }
    }

    String? initialRoute;
    if (!_initialRouteChecked) {
      _initialRouteChecked = true;
      try {
        initialRoute = await _repository.getInitialSafeTargetRoute();
      } catch (_) {
        initialRoute = null;
      }
    }

    if (!ref.mounted || state.bootstrappedUid != uid) {
      return;
    }
    state = state.copyWith(
      isRegistering: false,
      hasRegisteredToken: registered,
      pendingDeepLinkRoute: initialRoute ?? state.pendingDeepLinkRoute,
    );
  }

  /// Explicitly requests permission and registers this device's FCM token.
  Future<bool> registerDevice({required String uid}) async {
    state = state.copyWith(isRegistering: true);
    try {
      final registered = await _repository.registerCurrentFcmToken(
        uid: uid,
        requestPermission: true,
      );
      if (ref.mounted) {
        state = state.copyWith(
          isRegistering: false,
          hasRegisteredToken: registered,
        );
      }
      return registered;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(isRegistering: false);
      }
      rethrow;
    }
  }

  /// Removes this device's FCM token without logging the token value.
  Future<void> unregisterDevice({required String uid}) async {
    state = state.copyWith(isRegistering: true);
    try {
      await _repository.removeCurrentFcmToken(uid: uid);
      if (ref.mounted) {
        state = state.copyWith(isRegistering: false, hasRegisteredToken: false);
      }
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(isRegistering: false);
      }
      rethrow;
    }
  }

  void consumePendingDeepLinkRoute() {
    if (state.pendingDeepLinkRoute != null) {
      state = state.copyWith(clearPendingDeepLinkRoute: true);
    }
  }

  void dismissForegroundMessage() {
    if (state.latestForegroundMessage != null) {
      state = state.copyWith(clearLatestForegroundMessage: true);
    }
  }
}

final pushBootstrapProvider =
    NotifierProvider<PushBootstrapController, PushBootstrapState>(
      PushBootstrapController.new,
    );
