import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/models/chat_message.dart';

/// Immutable payload representing a locally selected avatar image ready for
/// validation and upload to Cloud Storage.
@immutable
class AvatarUploadData {
  const AvatarUploadData({
    required this.bytes,
    required this.fileName,
    this.contentType,
  });

  final Uint8List bytes;
  final String fileName;
  final String? contentType;
}

/// Result returned after uploading a validated chat media attachment.
@immutable
class ChatMediaUploadResult {
  const ChatMediaUploadResult({
    required this.downloadUrl,
    required this.storagePath,
    required this.mimeType,
    required this.sizeBytes,
  });

  final String downloadUrl;
  final String storagePath;
  final String mimeType;
  final int sizeBytes;
}

/// Result returned after uploading a validated restaurant image (`RES-1`).
@immutable
class RestaurantImageUploadResult {
  const RestaurantImageUploadResult({
    required this.downloadUrl,
    required this.storagePath,
    required this.mimeType,
    required this.sizeBytes,
  });

  final String downloadUrl;
  final String storagePath;
  final String mimeType;
  final int sizeBytes;
}

/// Handles validated Cloud Storage uploads for user and chat media (PRD §6, storage.rules).
class StorageService {
  StorageService({FirebaseStorage? storage}) : _storageOverride = storage;

  final FirebaseStorage? _storageOverride;

  FirebaseStorage get _storage => _storageOverride ?? FirebaseStorage.instance;

  /// Raster MIME types permitted by `storage.rules` (`isImageUnder10Mb`).
  static const Set<String> allowedAvatarMimeTypes = <String>{
    'image/jpeg',
    'image/jpg',
    'image/png',
    'image/webp',
    'image/heic',
    'image/heif',
  };

  /// Raster image MIME types permitted for chat images (<= 10 MB, no SVG).
  static const Set<String> allowedChatImageMimeTypes = allowedAvatarMimeTypes;

  /// Video MIME types permitted by `storage.rules` (<= 100 MB).
  static const Set<String> allowedChatVideoMimeTypes = <String>{
    'video/mp4',
    'video/quicktime',
    'video/webm',
    'video/3gpp',
  };

  /// Audio MIME types permitted by `storage.rules` (<= 15 MB, <= 300 s).
  static const Set<String> allowedChatAudioMimeTypes = <String>{
    'audio/mp4',
    'audio/m4a',
    'audio/aac',
    'audio/mpeg',
    'audio/ogg',
    'audio/webm',
    'audio/wav',
    'audio/3gpp',
  };

  static const Map<String, String> _extensionToMime = <String, String>{
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'heic': 'image/heic',
    'heif': 'image/heif',
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
    '3gp': 'video/3gpp',
    'm4a': 'audio/m4a',
    'aac': 'audio/aac',
    'mp3': 'audio/mpeg',
    'ogg': 'audio/ogg',
    'wav': 'audio/wav',
  };

  static const Map<String, String> _mimeToExtension = <String, String>{
    'image/jpeg': 'jpg',
    'image/jpg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
    'image/heic': 'heic',
    'image/heif': 'heif',
    'video/mp4': 'mp4',
    'video/quicktime': 'mov',
    'video/webm': 'webm',
    'video/3gpp': '3gp',
    'audio/mp4': 'm4a',
    'audio/m4a': 'm4a',
    'audio/aac': 'aac',
    'audio/mpeg': 'mp3',
    'audio/ogg': 'ogg',
    'audio/webm': 'webm',
    'audio/wav': 'wav',
    'audio/3gpp': '3gp',
  };

  /// Resolves a normalized lowercase MIME type from an explicit [mimeType] or
  /// the [fileName] extension.
  static String? resolveImageContentType({
    String? mimeType,
    required String fileName,
  }) {
    final normalizedMime = mimeType?.trim().toLowerCase();
    if (normalizedMime != null && normalizedMime.isNotEmpty) {
      return normalizedMime == 'image/jpg' ? 'image/jpeg' : normalizedMime;
    }

    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == fileName.length - 1) {
      return null;
    }
    final ext = fileName.substring(dotIndex + 1).trim().toLowerCase();
    return _extensionToMime[ext];
  }

  /// Resolves a normalized MIME type for chat image, video, or audio payloads.
  static String? resolveMediaContentType({
    required ChatMessageType mediaType,
    String? mimeType,
    required String fileName,
  }) {
    final normalizedMime = mimeType?.trim().toLowerCase();
    if (normalizedMime != null && normalizedMime.isNotEmpty) {
      if (normalizedMime == 'image/jpg') {
        return 'image/jpeg';
      }
      if (mediaType == ChatMessageType.audio &&
          normalizedMime == 'audio/x-m4a') {
        return 'audio/m4a';
      }
      return normalizedMime;
    }

    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == fileName.length - 1) {
      return null;
    }
    final ext = fileName.substring(dotIndex + 1).trim().toLowerCase();
    if (mediaType == ChatMessageType.audio && ext == 'webm') {
      return 'audio/webm';
    }
    if (mediaType == ChatMessageType.audio && ext == 'mp4') {
      return 'audio/mp4';
    }
    if (mediaType == ChatMessageType.audio && ext == '3gp') {
      return 'audio/3gpp';
    }
    return _extensionToMime[ext];
  }

  /// Validates avatar bytes and MIME type against PRD §6 (max 10 MB, raster image).
  ///
  /// Returns the normalized MIME type when valid or throws [ValidationFailure].
  static String validateAvatar({
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) {
    if (bytes.isEmpty) {
      throw const ValidationFailure(
        'Die ausgewählte Bilddatei ist leer.',
        debugCode: 'avatar-empty',
      );
    }
    if (bytes.length > AppConstants.maxAvatarSizeBytes) {
      throw const ValidationFailure(
        'Das Profilbild darf maximal 10 MB groß sein.',
        debugCode: 'avatar-too-large',
      );
    }

    final resolvedMime = resolveImageContentType(
      mimeType: contentType,
      fileName: fileName,
    );
    if (resolvedMime == null ||
        !allowedAvatarMimeTypes.contains(resolvedMime)) {
      throw const ValidationFailure(
        'Nur JPG-, PNG-, WebP- oder HEIC-Bilder sind als Profilbild erlaubt.',
        debugCode: 'avatar-invalid-mime',
      );
    }

    return resolvedMime;
  }

  /// Validates a restaurant image against PRD §6 & `storage.rules`
  /// (<= 10 MB, raster MIME allowlist only, no SVG).
  static String validateRestaurantImage({
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) {
    if (bytes.isEmpty) {
      throw const ValidationFailure(
        'Die ausgewählte Bilddatei ist leer.',
        debugCode: 'restaurant-image-empty',
      );
    }
    if (bytes.length > AppConstants.maxImageSizeBytes) {
      throw const ValidationFailure(
        'Restaurant-Bilder dürfen maximal 10 MB groß sein.',
        debugCode: 'restaurant-image-too-large',
      );
    }

    final resolvedMime = resolveImageContentType(
      mimeType: contentType,
      fileName: fileName,
    );
    if (resolvedMime == null ||
        !allowedAvatarMimeTypes.contains(resolvedMime)) {
      throw const ValidationFailure(
        'Nur JPG-, PNG-, WebP- oder HEIC-Bilder sind für Restaurants erlaubt.',
        debugCode: 'restaurant-image-invalid-mime',
      );
    }
    return resolvedMime;
  }

  /// Validates a chat image, video, or voice message against PRD §6 & `storage.rules`.
  ///
  /// Returns the normalized MIME type or throws [ValidationFailure].
  static String validateChatMedia({
    required ChatMessageType mediaType,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
    int? audioDurationSeconds,
  }) {
    if (mediaType != ChatMessageType.image &&
        mediaType != ChatMessageType.video &&
        mediaType != ChatMessageType.audio) {
      throw const ValidationFailure(
        'Dieser Dateityp wird im Chat nicht unterstützt.',
        debugCode: 'media-invalid-type',
      );
    }
    if (bytes.isEmpty) {
      throw const ValidationFailure(
        'Die ausgewählte Mediendatei ist leer.',
        debugCode: 'media-empty',
      );
    }

    final resolvedMime = resolveMediaContentType(
      mediaType: mediaType,
      mimeType: contentType,
      fileName: fileName,
    );

    switch (mediaType) {
      case ChatMessageType.image:
        if (bytes.length > AppConstants.maxImageSizeBytes) {
          throw const ValidationFailure(
            'Bilder dürfen maximal 10 MB groß sein.',
            debugCode: 'image-too-large',
          );
        }
        if (resolvedMime == null ||
            !allowedChatImageMimeTypes.contains(resolvedMime)) {
          throw const ValidationFailure(
            'Nur JPG-, PNG-, WebP- oder HEIC-Bilder sind im Chat erlaubt.',
            debugCode: 'media-invalid-mime',
          );
        }
        return resolvedMime;
      case ChatMessageType.video:
        if (bytes.length > AppConstants.maxVideoSizeBytes) {
          throw const ValidationFailure(
            'Videos dürfen maximal 100 MB groß sein.',
            debugCode: 'video-too-large',
          );
        }
        if (resolvedMime == null ||
            !allowedChatVideoMimeTypes.contains(resolvedMime)) {
          throw const ValidationFailure(
            'Nur MP4-, MOV-, WebM- oder 3GP-Videos sind im Chat erlaubt.',
            debugCode: 'media-invalid-mime',
          );
        }
        return resolvedMime;
      case ChatMessageType.audio:
        if (bytes.length > AppConstants.maxAudioSizeBytes) {
          throw const ValidationFailure(
            'Sprachnachrichten dürfen maximal 15 MB groß sein.',
            debugCode: 'audio-too-large',
          );
        }
        if (audioDurationSeconds != null &&
            (audioDurationSeconds <= 0 ||
                audioDurationSeconds > AppConstants.maxVoiceDurationSeconds)) {
          throw const ValidationFailure(
            'Sprachnachrichten dürfen maximal 5 Minuten lang sein.',
            debugCode: 'audio-too-long',
          );
        }
        if (resolvedMime == null ||
            !allowedChatAudioMimeTypes.contains(resolvedMime)) {
          throw const ValidationFailure(
            'Dieses Audioformat wird für Sprachnachrichten nicht unterstützt.',
            debugCode: 'media-invalid-mime',
          );
        }
        return resolvedMime;
      case ChatMessageType.text:
      case ChatMessageType.poll:
        throw const ValidationFailure(
          'Dieser Dateityp wird im Chat nicht unterstützt.',
          debugCode: 'media-invalid-type',
        );
    }
  }

  /// Produces a flat, path-traversal-safe storage file name matching the MIME type.
  static String sanitizeFileName(
    String fileName, {
    required String contentType,
    String defaultPrefix = 'avatar',
    DateTime? timestamp,
  }) {
    final baseName = fileName.split(RegExp(r'[/\\]')).last;
    final stemRaw = baseName.contains('.')
        ? baseName.substring(0, baseName.lastIndexOf('.'))
        : baseName;
    final cleanStem = stemRaw
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final prefix = cleanStem.isEmpty
        ? defaultPrefix
        : (cleanStem.length > 32 ? cleanStem.substring(0, 32) : cleanStem);
    final ext = _mimeToExtension[contentType] ?? 'bin';
    final epochMs = (timestamp ?? DateTime.now().toUtc())
        .toUtc()
        .millisecondsSinceEpoch;
    return '${prefix}_$epochMs.$ext';
  }

  /// Uploads a validated user avatar to `users/{uid}/avatar/{fileName}` and
  /// returns its download URL.
  Future<String> uploadUserAvatar({
    required String uid,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) async {
    final trimmedUid = uid.trim();
    if (trimmedUid.isEmpty) {
      throw const UnauthorizedFailure(debugCode: 'missing-uid');
    }

    final normalizedMime = validateAvatar(
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
    );
    final safeName = sanitizeFileName(fileName, contentType: normalizedMime);

    try {
      final ref = _storage.ref('users/$trimmedUid/avatar/$safeName');
      await ref.putData(bytes, SettableMetadata(contentType: normalizedMime));
      return await ref.getDownloadURL();
    } on FirebaseException catch (error) {
      throw _mapStorageError(error);
    }
  }

  /// Uploads validated chat media to
  /// `groups/{groupId}/chats/{chatId}/{messageId}/{fileName}` with
  /// `customMetadata.uploaderUid` required by `storage.rules`.
  Future<ChatMediaUploadResult> uploadChatMedia({
    required String groupId,
    required String chatId,
    required String messageId,
    required String uploaderUid,
    required ChatMessageType mediaType,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
    int? audioDurationSeconds,
  }) async {
    final trimmedUid = uploaderUid.trim();
    if (trimmedUid.isEmpty) {
      throw const UnauthorizedFailure(debugCode: 'missing-uid');
    }
    if (groupId.trim().isEmpty ||
        chatId.trim().isEmpty ||
        messageId.trim().isEmpty) {
      throw const ValidationFailure(
        'Ungültige Chat-Zuordnung für den Medien-Upload.',
        debugCode: 'media-missing-ids',
      );
    }

    final normalizedMime = validateChatMedia(
      mediaType: mediaType,
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
      audioDurationSeconds: audioDurationSeconds,
    );
    final safeName = sanitizeFileName(
      fileName,
      contentType: normalizedMime,
      defaultPrefix: mediaType.value,
    );
    final storagePath =
        'groups/${groupId.trim()}/chats/${chatId.trim()}/${messageId.trim()}/$safeName';

    try {
      final ref = _storage.ref(storagePath);
      await ref.putData(
        bytes,
        SettableMetadata(
          contentType: normalizedMime,
          customMetadata: <String, String>{'uploaderUid': trimmedUid},
        ),
      );
      final downloadUrl = await ref.getDownloadURL();
      return ChatMediaUploadResult(
        downloadUrl: downloadUrl,
        storagePath: storagePath,
        mimeType: normalizedMime,
        sizeBytes: bytes.length,
      );
    } on FirebaseException catch (error) {
      throw _mapStorageError(error);
    }
  }

  /// Uploads a validated restaurant image to
  /// `groups/{groupId}/restaurants/{restaurantId}/{fileName}` with
  /// `customMetadata.uploaderUid` required by `storage.rules` (`RES-1`).
  Future<RestaurantImageUploadResult> uploadRestaurantImage({
    required String groupId,
    required String restaurantId,
    required String uploaderUid,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) async {
    final trimmedUid = uploaderUid.trim();
    if (trimmedUid.isEmpty) {
      throw const UnauthorizedFailure(debugCode: 'missing-uid');
    }
    if (groupId.trim().isEmpty || restaurantId.trim().isEmpty) {
      throw const ValidationFailure(
        'Ungültige Restaurant-Zuordnung für den Bild-Upload.',
        debugCode: 'restaurant-missing-ids',
      );
    }

    final normalizedMime = validateRestaurantImage(
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
    );
    final safeName = sanitizeFileName(
      fileName,
      contentType: normalizedMime,
      defaultPrefix: 'restaurant',
    );
    final storagePath =
        'groups/${groupId.trim()}/restaurants/${restaurantId.trim()}/$safeName';

    try {
      final ref = _storage.ref(storagePath);
      await ref.putData(
        bytes,
        SettableMetadata(
          contentType: normalizedMime,
          customMetadata: <String, String>{'uploaderUid': trimmedUid},
        ),
      );
      final downloadUrl = await ref.getDownloadURL();
      return RestaurantImageUploadResult(
        downloadUrl: downloadUrl,
        storagePath: storagePath,
        mimeType: normalizedMime,
        sizeBytes: bytes.length,
      );
    } on FirebaseException catch (error) {
      throw _mapStorageError(error);
    }
  }

  /// Deletes a Cloud Storage object by its storage path. Missing objects are
  /// ignored so cleanup remains idempotent.
  Future<void> deleteStoragePath(String storagePath) async {
    final trimmedPath = storagePath.trim();
    if (trimmedPath.isEmpty) {
      return;
    }
    try {
      await _storage.ref(trimmedPath).delete();
    } on FirebaseException catch (error) {
      if (error.code == 'object-not-found') {
        return;
      }
      throw _mapStorageError(error);
    }
  }

  static AppFailure _mapStorageError(FirebaseException error) {
    switch (error.code) {
      case 'unauthenticated':
        return UnauthorizedFailure(debugCode: error.code);
      case 'unauthorized':
      case 'permission-denied':
        return ForbiddenFailure(debugCode: error.code);
      case 'canceled':
        return ValidationFailure(
          'Der Medien-Upload wurde abgebrochen.',
          debugCode: error.code,
        );
      case 'retry-limit-exceeded':
      case 'unavailable':
      case 'network-request-failed':
        return NetworkFailure(debugCode: error.code);
      default:
        return UnknownFailure(debugCode: error.code);
    }
  }
}
