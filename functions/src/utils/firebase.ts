import { getApp, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth, type Auth } from 'firebase-admin/auth';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { getMessaging, type Messaging } from 'firebase-admin/messaging';
import { getStorage, type Storage } from 'firebase-admin/storage';

function ensureInitialized(): void {
  if (!getApps().some((app) => app.name === '[DEFAULT]')) {
    initializeApp();
  }
}

export function getDb(): Firestore {
  ensureInitialized();
  return getFirestore();
}

export function getAdminAuth(): Auth {
  ensureInitialized();
  return getAuth();
}

export function getAdminStorage(): Storage {
  ensureInitialized();
  return getStorage();
}

export function getAdminMessaging(): Messaging {
  ensureInitialized();
  return getMessaging();
}

export function getDefaultBucketName(): string | undefined {
  ensureInitialized();
  const app = getApp();
  if (app.options.storageBucket) {
    return app.options.storageBucket;
  }
  const projectId = app.options.projectId ?? process.env.GCLOUD_PROJECT;
  return projectId ? `${projectId}.appspot.com` : undefined;
}
