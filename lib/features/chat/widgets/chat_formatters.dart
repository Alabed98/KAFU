import 'package:kafu/core/constants/app_constants.dart';
import 'package:kafu/l10n/generated/app_localizations.dart';
import 'package:kafu/models/chat_message.dart';
import 'package:kafu/models/chat_room.dart';
import 'package:kafu/models/group_member.dart';

/// Quick reaction emojis offered in the message action sheet (`CHAT-3`).
const List<String> kChatQuickReactionEmojis = <String>[
  '👍',
  '❤️',
  '😂',
  '🔥',
  '😮',
  '🎉',
];

/// Quick-insert emojis offered in the composer emoji tray (`CHAT-2`).
const List<String> kChatComposerQuickEmojis = <String>[
  '😀',
  '😂',
  '❤️',
  '👍',
  '🔥',
  '🎉',
  '🍻',
  '⚽',
  '🍕',
  '🙌',
  '😎',
  '🙏',
];

/// Formats a UTC [DateTime] into local German time (`HH:mm` for today,
/// `dd.MM. HH:mm` for the current year, `dd.MM.yyyy HH:mm` otherwise).
String formatChatTimestamp(DateTime utcDateTime, {DateTime? nowLocal}) {
  final local = utcDateTime.toLocal();
  final reference = nowLocal ?? DateTime.now();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  final timePart = '$hour:$minute';

  final isSameDay =
      local.year == reference.year &&
      local.month == reference.month &&
      local.day == reference.day;
  if (isSameDay) {
    return timePart;
  }

  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  if (local.year == reference.year) {
    return '$day.$month. $timePart';
  }
  return '$day.$month.${local.year} $timePart';
}

/// Formats a duration in seconds as `MM:SS`.
String formatDurationSeconds(int? seconds) {
  final safeSeconds = (seconds ?? 0).clamp(0, 35999);
  final minutes = (safeSeconds ~/ 60).toString().padLeft(2, '0');
  final remainder = (safeSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$remainder';
}

/// Formats a [Duration] as `MM:SS`.
String formatDuration(Duration duration) =>
    formatDurationSeconds(duration.inSeconds);

/// Formats remaining voice recording time against the 5-minute limit (`PRD §6`).
String formatVoiceCountdown(Duration elapsed) {
  final remainingSeconds =
      (AppConstants.maxVoiceDurationSeconds - elapsed.inSeconds).clamp(
        0,
        AppConstants.maxVoiceDurationSeconds,
      );
  return '${formatDuration(elapsed)} / -${formatDurationSeconds(remainingSeconds)}';
}

/// Formats byte counts cleanly for German UI labels (e.g., `1,4 MB`).
String formatFileSize(int? bytes) {
  if (bytes == null || bytes <= 0) {
    return '';
  }
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    final kb = (bytes / 1024).round();
    return '$kb KB';
  }
  final mb = (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');
  return '$mb MB';
}

/// Extracts 1–2 uppercase initials for avatar fallbacks.
String initialsForName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    return '?';
  }
  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}

/// Resolves the sender name honestly, respecting `AUTH-3` anonymization.
String resolveMessageSenderName(
  ChatMessage message,
  Map<String, GroupMember> membersByUid,
  AppLocalizations l10n,
) {
  if (message.isAnonymized) {
    return l10n.chatMessageAnonymizedAuthor;
  }
  final embedded = message.senderDisplayName.trim();
  if (embedded.isNotEmpty) {
    return embedded;
  }
  final member = membersByUid[message.senderId];
  if (member != null && member.displayName.trim().isNotEmpty) {
    return member.displayName.trim();
  }
  return l10n.chatMessageAnonymizedAuthor;
}

/// Builds a concise single-line preview snippet for replies and pinned banners.
String buildMessageSnippet(ChatMessage message, AppLocalizations l10n) {
  if (message.isDeleted) {
    return l10n.chatMessageDeleted;
  }
  final text = message.text.trim();
  if (text.isNotEmpty) {
    return text.length <= 100 ? text : '${text.substring(0, 97)}…';
  }
  return switch (message.type) {
    ChatMessageType.image => l10n.chatMediaImageLabel,
    ChatMessageType.video => l10n.chatMediaVideoLabel,
    ChatMessageType.audio => l10n.chatMediaAudioLabel,
    ChatMessageType.poll => l10n.pollTitle,
    ChatMessageType.text => '',
  };
}

/// Returns whether [currentUid] may edit [message] (`PRD §4.3`).
///
/// Only the author may edit non-deleted, non-anonymized text messages.
bool canEditChatMessage({
  required ChatMessage message,
  required String currentUid,
}) {
  if (currentUid.isEmpty || message.isDeleted || message.isAnonymized) {
    return false;
  }
  return message.senderId == currentUid && message.type == ChatMessageType.text;
}

/// Returns whether [currentUid] may delete [message] (`PRD §4.3`, `ADR-006`).
///
/// - Author may delete their own non-deleted message in group & private chats.
/// - Group admins may additionally delete other members' messages ONLY when
///   `room?.type == ChatRoomType.group` (strictly NO admin bypass in private
///   1:1 chats, and fail-closed when `room` is unknown).
bool canDeleteChatMessage({
  required ChatMessage message,
  required ChatRoom? room,
  required String currentUid,
  required bool isGroupAdmin,
}) {
  if (currentUid.isEmpty || message.isDeleted) {
    return false;
  }
  if (message.senderId == currentUid) {
    return true;
  }
  return isGroupAdmin && room?.type == ChatRoomType.group;
}
