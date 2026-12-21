import { onDocumentCreated } from 'firebase-functions/v2/firestore';
import { KAFU_REGION } from '../config/region';
import { getDb } from '../utils/firebase';
import {
  normalizeActivityDisplayName,
  resolveMemberDisplayName,
  truncateActivityText,
  writeGroupActivity,
} from './activityTriggers';

/**
 * HOME-4 / RES-1: Records an activity item when a member proposes a new restaurant.
 */
export const onRestaurantProposedActivity = onDocumentCreated(
  {
    document: 'groups/{groupId}/restaurants/{restaurantId}',
    region: KAFU_REGION,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const { groupId, restaurantId } = event.params;
    const data = snap.data();
    const actorId = typeof data.createdBy === 'string' ? data.createdBy : '';
    if (!actorId) return;

    const db = getDb();
    const actorDisplayName =
      typeof data.createdByName === 'string' && data.createdByName.trim().length > 0
        ? normalizeActivityDisplayName(data.createdByName)
        : await resolveMemberDisplayName(db, groupId, actorId);

    await writeGroupActivity(db, {
      groupId,
      type: 'restaurant_proposed',
      actorId,
      actorDisplayName,
      title: `${actorDisplayName} hat ein Restaurant vorgeschlagen`,
      subtitle: truncateActivityText(data.name, 120),
      targetId: restaurantId,
      targetRoute: '/restaurants',
    });
  },
);

/**
 * HOME-4 / RES-2: Records an activity item when a member starts a restaurant voting round.
 */
export const onRestaurantRoundCreatedActivity = onDocumentCreated(
  {
    document: 'groups/{groupId}/restaurantRounds/{roundId}',
    region: KAFU_REGION,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const { groupId, roundId } = event.params;
    const data = snap.data();
    const actorId = typeof data.createdBy === 'string' ? data.createdBy : '';
    if (!actorId) return;

    const db = getDb();
    const actorDisplayName =
      typeof data.createdByName === 'string' && data.createdByName.trim().length > 0
        ? normalizeActivityDisplayName(data.createdByName)
        : await resolveMemberDisplayName(db, groupId, actorId);

    await writeGroupActivity(db, {
      groupId,
      type: 'restaurant_round_created',
      actorId,
      actorDisplayName,
      title: `${actorDisplayName} hat eine Restaurant-Abstimmung gestartet`,
      subtitle: truncateActivityText(data.title, 120),
      targetId: roundId,
      targetRoute: `/restaurants/rounds/${roundId}`,
    });
  },
);
