import type { CallableOptions } from 'firebase-functions/v2/https';

/**
 * Mandatory EU region for all KAFU Cloud Functions (DSGVO / PRD §6).
 */
export const KAFU_REGION = 'europe-west3';

/**
 * Maximum number of members allowed per KAFU group (PRD §1, GRP-3).
 */
export const MAX_GROUP_MEMBERS = 10;

/**
 * Invitation validity period in days (PRD GRP-2).
 */
export const INVITATION_TTL_DAYS = 7;

/**
 * Maximum length for a group display name.
 */
export const MAX_GROUP_NAME_LENGTH = 60;

/**
 * Shared CallableOptions enforcing EU region.
 */
export const KAFU_CALLABLE_OPTIONS: CallableOptions = {
  region: KAFU_REGION,
};
