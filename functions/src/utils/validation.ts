import { createHash, randomBytes } from 'node:crypto';
import { HttpsError, type CallableRequest } from 'firebase-functions/v2/https';

export type GroupRole = 'admin' | 'member';

const HEX_SHA256_REGEX = /^[a-f0-9]{64}$/;
const DOC_ID_FORBIDDEN_CHARS = /\//;

export function requireAuthUid(request: CallableRequest<unknown>): string {
  const uid = request.auth?.uid;
  if (!uid || typeof uid !== 'string') {
    throw new HttpsError('unauthenticated', 'Anmeldung erforderlich.');
  }
  return uid;
}

export function assertRecord(data: unknown): Record<string, unknown> {
  if (data === null || typeof data !== 'object' || Array.isArray(data)) {
    throw new HttpsError('invalid-argument', 'Ungültige Eingabedaten.');
  }
  return data as Record<string, unknown>;
}

export function assertNonEmptyString(
  value: unknown,
  fieldName: string,
  maxLength: number,
): string {
  if (typeof value !== 'string') {
    throw new HttpsError('invalid-argument', `Feld '${fieldName}' muss ein Text sein.`);
  }
  const trimmed = value.trim();
  if (trimmed.length === 0 || trimmed.length > maxLength) {
    throw new HttpsError(
      'invalid-argument',
      `Feld '${fieldName}' muss zwischen 1 und ${maxLength} Zeichen lang sein.`,
    );
  }
  return trimmed;
}

export function assertDocumentId(value: unknown, fieldName: string): string {
  const id = assertNonEmptyString(value, fieldName, 128);
  if (DOC_ID_FORBIDDEN_CHARS.test(id) || id === '.' || id === '..') {
    throw new HttpsError('invalid-argument', `Ungültige ID für '${fieldName}'.`);
  }
  return id;
}

export function assertCodeHash(value: unknown): string {
  if (typeof value !== 'string' || !HEX_SHA256_REGEX.test(value.trim())) {
    throw new HttpsError('invalid-argument', 'Ungültiger Einladungs-Hash.');
  }
  return value.trim();
}

export function assertRole(value: unknown): GroupRole {
  if (value !== 'admin' && value !== 'member') {
    throw new HttpsError('invalid-argument', "Rolle muss 'admin' oder 'member' sein.");
  }
  return value;
}

export function assertOptionalUrl(value: unknown, fieldName: string): string | null {
  if (value === undefined || value === null) {
    return null;
  }
  if (typeof value !== 'string') {
    throw new HttpsError('invalid-argument', `Feld '${fieldName}' muss eine URL sein.`);
  }
  const trimmed = value.trim();
  if (trimmed.length === 0) {
    return null;
  }
  if (trimmed.length > 2048) {
    throw new HttpsError('invalid-argument', `Feld '${fieldName}' ist zu lang.`);
  }
  if (
    !trimmed.startsWith('https://') &&
    !trimmed.startsWith('http://') &&
    !trimmed.startsWith('gs://')
  ) {
    throw new HttpsError('invalid-argument', `Feld '${fieldName}' hat ein ungültiges URL-Schema.`);
  }
  return trimmed;
}

/**
 * Generates a cryptographically strong URL-safe invite code (96 bits of entropy).
 */
export function generateInviteCode(): string {
  return randomBytes(12).toString('base64url');
}

/**
 * Computes the hex SHA-256 hash of a raw invite code.
 */
export function hashInviteCode(rawCode: string): string {
  return createHash('sha256').update(rawCode, 'utf8').digest('hex');
}
