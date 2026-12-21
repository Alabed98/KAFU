import 'package:cloud_firestore/cloud_firestore.dart';

/// Parses a Firestore [Timestamp], [DateTime], epoch millis [int], or ISO-8601
/// [String] into a UTC [DateTime].
DateTime parseUtcDateTime(Object? raw, {required String fieldName}) {
  final parsed = tryParseUtcDateTime(raw);
  if (parsed == null) {
    throw FormatException('Missing or invalid UTC timestamp for "$fieldName".');
  }
  return parsed;
}

/// Parses an optional Firestore timestamp or date representation into UTC.
DateTime? tryParseUtcDateTime(Object? raw) {
  if (raw == null) {
    return null;
  }
  if (raw is Timestamp) {
    return raw.toDate().toUtc();
  }
  if (raw is DateTime) {
    return raw.toUtc();
  }
  if (raw is int) {
    return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
  }
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw)?.toUtc();
  }
  return null;
}

/// Converts a [DateTime] to a UTC Firestore [Timestamp].
Timestamp toUtcTimestamp(DateTime value) => Timestamp.fromDate(value.toUtc());
