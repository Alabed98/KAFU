import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/restaurant.dart';
import 'package:kafu/services/restaurant_service.dart';
import 'package:kafu/services/storage_service.dart';

/// Immutable locally selected image ready for upload to a restaurant proposal
/// (`RES-1`).
@immutable
class PickedRestaurantImage {
  const PickedRestaurantImage({
    required this.bytes,
    required this.fileName,
    this.contentType,
  });

  final Uint8List bytes;
  final String fileName;
  final String? contentType;
}

/// Shared repository for restaurant proposals, voting rounds, and votes
/// (`RES-1..3`, ADR-013).
class RestaurantRepository {
  const RestaurantRepository({
    required this._restaurantService,
    required this._storageService,
  });

  final RestaurantService _restaurantService;
  final StorageService _storageService;

  static String? validateName(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Bitte gib den Namen des Restaurants ein.';
    }
    if (trimmed.length > AppConstants.maxRestaurantNameLength) {
      return 'Der Restaurantname darf maximal ${AppConstants.maxRestaurantNameLength} Zeichen lang sein.';
    }
    return null;
  }

  static String? validateAddress(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Bitte gib die Adresse des Restaurants ein.';
    }
    if (trimmed.length > AppConstants.maxRestaurantAddressLength) {
      return 'Die Adresse darf maximal ${AppConstants.maxRestaurantAddressLength} Zeichen lang sein.';
    }
    return null;
  }

  static String? validatePriceLevel(int priceLevel) {
    if (priceLevel < AppConstants.minRestaurantPriceLevel ||
        priceLevel > AppConstants.maxRestaurantPriceLevel) {
      return 'Bitte wähle ein Preisniveau zwischen 1 und 4.';
    }
    return null;
  }

  static String? validateNotes(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.length > AppConstants.maxRestaurantNotesLength) {
      return 'Die Infos dürfen maximal ${AppConstants.maxRestaurantNotesLength} Zeichen lang sein.';
    }
    return null;
  }

  static String? validateRoundTitle(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Bitte gib einen Titel für die Abstimmungsrunde ein.';
    }
    if (trimmed.length > AppConstants.maxRestaurantRoundTitleLength) {
      return 'Der Rundentitel darf maximal ${AppConstants.maxRestaurantRoundTitleLength} Zeichen lang sein.';
    }
    return null;
  }

  static String? validateRoundRestaurantIds(List<String> rawIds) {
    final uniqueIds = rawIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    if (uniqueIds.length < AppConstants.minRestaurantRoundCandidates) {
      return 'Bitte wähle mindestens ${AppConstants.minRestaurantRoundCandidates} Restaurants aus.';
    }
    if (uniqueIds.length > AppConstants.maxRestaurantRoundCandidates) {
      return 'Maximal ${AppConstants.maxRestaurantRoundCandidates} Restaurants pro Runde sind erlaubt.';
    }
    return null;
  }

  static String? validateRoundClosesAt(DateTime closesAt, {DateTime? nowUtc}) {
    final clock = (nowUtc ?? DateTime.now().toUtc()).toUtc();
    if (!closesAt.toUtc().isAfter(clock)) {
      return 'Das Ende der Abstimmungsrunde muss in der Zukunft liegen.';
    }
    return null;
  }

  static AppFailure mapError(Object error) {
    if (error is AppFailure) {
      return error;
    }
    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      return switch (code) {
        'unauthenticated' => UnauthorizedFailure(debugCode: code),
        'permission-denied' ||
        'unauthorized' => ForbiddenFailure(debugCode: code),
        'unavailable' ||
        'network-request-failed' ||
        'deadline-exceeded' => NetworkFailure(debugCode: code),
        _ => UnknownFailure(debugCode: code),
      };
    }
    return const UnknownFailure(debugCode: 'restaurant-unexpected');
  }

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } catch (error) {
      throw mapError(error);
    }
  }

  Stream<List<Restaurant>> watchGroupRestaurants(String groupId) {
    return _restaurantService.watchGroupRestaurants(groupId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<List<RestaurantRound>> watchRestaurantRounds(String groupId) {
    return _restaurantService.watchRestaurantRounds(groupId).handleError((
      Object error,
      StackTrace stackTrace,
    ) {
      Error.throwWithStackTrace(mapError(error), stackTrace);
    });
  }

  Stream<RestaurantRound?> watchRestaurantRound({
    required String groupId,
    required String roundId,
  }) {
    return _restaurantService
        .watchRestaurantRound(groupId: groupId, roundId: roundId)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  Stream<List<RestaurantVote>> watchRestaurantVotes({
    required String groupId,
    required String roundId,
  }) {
    return _restaurantService
        .watchRestaurantVotes(groupId: groupId, roundId: roundId)
        .handleError((Object error, StackTrace stackTrace) {
          Error.throwWithStackTrace(mapError(error), stackTrace);
        });
  }

  /// Creates a restaurant proposal and uploads up to 5 validated raster images.
  Future<Restaurant> createRestaurant({
    required String groupId,
    required String name,
    required String address,
    required int priceLevel,
    String notes = '',
    List<PickedRestaurantImage> images = const <PickedRestaurantImage>[],
    required String createdBy,
    required String createdByName,
  }) {
    final validationError =
        validateName(name) ??
        validateAddress(address) ??
        validatePriceLevel(priceLevel) ??
        validateNotes(notes);
    if (validationError != null) {
      return Future<Restaurant>.error(
        ValidationFailure(validationError, debugCode: 'invalid-restaurant'),
      );
    }
    if (images.length > AppConstants.maxRestaurantImages) {
      return Future<Restaurant>.error(
        const ValidationFailure(
          'Maximal ${AppConstants.maxRestaurantImages} Bilder pro Restaurant sind erlaubt.',
          debugCode: 'too-many-restaurant-images',
        ),
      );
    }
    for (final image in images) {
      StorageService.validateRestaurantImage(
        bytes: image.bytes,
        fileName: image.fileName,
        contentType: image.contentType,
      );
    }

    return _guard(() async {
      final restaurantId = _restaurantService.newRestaurantId(groupId);
      final uploadedUrls = <String>[];
      final uploadedPaths = <String>[];

      try {
        for (final image in images) {
          final uploaded = await _storageService.uploadRestaurantImage(
            groupId: groupId,
            restaurantId: restaurantId,
            uploaderUid: createdBy,
            bytes: image.bytes,
            fileName: image.fileName,
            contentType: image.contentType,
          );
          uploadedUrls.add(uploaded.downloadUrl);
          uploadedPaths.add(uploaded.storagePath);
        }

        return await _restaurantService.createRestaurant(
          groupId: groupId,
          restaurantId: restaurantId,
          name: name.trim(),
          address: address.trim(),
          priceLevel: priceLevel,
          notes: notes.trim(),
          imageUrls: uploadedUrls,
          imageStoragePaths: uploadedPaths,
          createdBy: createdBy,
          createdByName: createdByName,
        );
      } catch (_) {
        for (final path in uploadedPaths) {
          try {
            await _storageService.deleteStoragePath(path);
          } catch (_) {
            // Best-effort orphan cleanup.
          }
        }
        rethrow;
      }
    });
  }

  /// Updates restaurant proposal details and optionally appends/removes images.
  Future<void> updateRestaurant({
    required String groupId,
    required String restaurantId,
    required String uploaderUid,
    required String name,
    required String address,
    required int priceLevel,
    String notes = '',
    List<String>? existingImageUrls,
    List<String>? existingImageStoragePaths,
    List<PickedRestaurantImage> addedImages = const <PickedRestaurantImage>[],
    List<String> removedStoragePaths = const <String>[],
  }) {
    final validationError =
        validateName(name) ??
        validateAddress(address) ??
        validatePriceLevel(priceLevel) ??
        validateNotes(notes);
    if (validationError != null) {
      return Future<void>.error(
        ValidationFailure(validationError, debugCode: 'invalid-restaurant'),
      );
    }
    final baseUrls = existingImageUrls ?? const <String>[];
    if (baseUrls.length + addedImages.length >
        AppConstants.maxRestaurantImages) {
      return Future<void>.error(
        const ValidationFailure(
          'Maximal ${AppConstants.maxRestaurantImages} Bilder pro Restaurant sind erlaubt.',
          debugCode: 'too-many-restaurant-images',
        ),
      );
    }
    for (final image in addedImages) {
      StorageService.validateRestaurantImage(
        bytes: image.bytes,
        fileName: image.fileName,
        contentType: image.contentType,
      );
    }

    return _guard(() async {
      final hasImageChanges =
          existingImageUrls != null ||
          existingImageStoragePaths != null ||
          addedImages.isNotEmpty ||
          removedStoragePaths.isNotEmpty;

      final nextUrls = existingImageUrls == null
          ? <String>[]
          : List<String>.of(existingImageUrls);
      final nextPaths = existingImageStoragePaths == null
          ? <String>[]
          : List<String>.of(existingImageStoragePaths);
      final newlyUploadedPaths = <String>[];

      try {
        for (final image in addedImages) {
          final uploaded = await _storageService.uploadRestaurantImage(
            groupId: groupId,
            restaurantId: restaurantId,
            uploaderUid: uploaderUid,
            bytes: image.bytes,
            fileName: image.fileName,
            contentType: image.contentType,
          );
          nextUrls.add(uploaded.downloadUrl);
          nextPaths.add(uploaded.storagePath);
          newlyUploadedPaths.add(uploaded.storagePath);
        }

        await _restaurantService.updateRestaurant(
          groupId: groupId,
          restaurantId: restaurantId,
          name: name.trim(),
          address: address.trim(),
          priceLevel: priceLevel,
          notes: notes.trim(),
          imageUrls: hasImageChanges ? nextUrls : null,
          imageStoragePaths: hasImageChanges ? nextPaths : null,
        );
      } catch (_) {
        for (final path in newlyUploadedPaths) {
          try {
            await _storageService.deleteStoragePath(path);
          } catch (_) {
            // Best-effort orphan cleanup.
          }
        }
        rethrow;
      }

      for (final removed in removedStoragePaths) {
        try {
          await _storageService.deleteStoragePath(removed);
        } catch (_) {
          // Best-effort storage cleanup after Firestore update.
        }
      }
    });
  }

  /// Deletes a restaurant proposal and cleans up its Cloud Storage images.
  Future<void> deleteRestaurant({
    required String groupId,
    required String restaurantId,
    List<String> imageStoragePaths = const <String>[],
  }) {
    return _guard(() async {
      await _restaurantService.deleteRestaurant(
        groupId: groupId,
        restaurantId: restaurantId,
      );
      for (final path in imageStoragePaths) {
        try {
          await _storageService.deleteStoragePath(path);
        } catch (_) {
          // Best-effort cleanup.
        }
      }
    });
  }

  Future<RestaurantRound> createRound({
    required String groupId,
    required String title,
    required List<String> restaurantIds,
    required DateTime closesAt,
    required String createdBy,
    required String createdByName,
    DateTime? nowUtc,
  }) {
    final validationError =
        validateRoundTitle(title) ??
        validateRoundRestaurantIds(restaurantIds) ??
        validateRoundClosesAt(closesAt, nowUtc: nowUtc);
    if (validationError != null) {
      return Future<RestaurantRound>.error(
        ValidationFailure(validationError, debugCode: 'invalid-round'),
      );
    }

    final uniqueOrdered = <String>[];
    final seen = <String>{};
    for (final rawId in restaurantIds) {
      final trimmed = rawId.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        uniqueOrdered.add(trimmed);
      }
    }

    return _guard(
      () => _restaurantService.createRound(
        groupId: groupId,
        title: title.trim(),
        restaurantIds: uniqueOrdered,
        closesAtUtc: closesAt.toUtc(),
        createdBy: createdBy,
        createdByName: createdByName,
      ),
    );
  }

  Future<void> closeRound({required String groupId, required String roundId}) =>
      _guard(
        () => _restaurantService.closeRound(groupId: groupId, roundId: roundId),
      );

  Future<void> castVote({
    required String groupId,
    required String roundId,
    required String uid,
    required String restaurantId,
    RestaurantRound? round,
    DateTime? nowUtc,
  }) {
    final trimmedRestaurantId = restaurantId.trim();
    if (trimmedRestaurantId.isEmpty) {
      return Future<void>.error(
        const ValidationFailure(
          'Bitte wähle ein Restaurant für deine Stimme aus.',
          debugCode: 'empty-restaurant-vote',
        ),
      );
    }
    if (round != null) {
      final clock = (nowUtc ?? DateTime.now().toUtc()).toUtc();
      if (!round.isOpenAt(clock)) {
        return Future<void>.error(
          const ValidationFailure(
            'Diese Abstimmungsrunde ist bereits beendet.',
            debugCode: 'round-closed',
          ),
        );
      }
      if (!round.restaurantIds.contains(trimmedRestaurantId)) {
        return Future<void>.error(
          const ValidationFailure(
            'Dieses Restaurant gehört nicht zu dieser Abstimmungsrunde.',
            debugCode: 'invalid-round-candidate',
          ),
        );
      }
    }

    return _guard(
      () => _restaurantService.castVote(
        groupId: groupId,
        roundId: roundId,
        uid: uid,
        restaurantId: trimmedRestaurantId,
      ),
    );
  }
}
