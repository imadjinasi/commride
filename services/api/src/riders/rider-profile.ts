export interface RiderProfile {
  readonly id: string;
  readonly authSubject: string;
  readonly displayName: string;
  readonly username?: string | null;
  readonly callsign: string | null;
  readonly homeArea: string | null;
  readonly createdAt: string;
  readonly updatedAt: string;
}

export interface UpsertRiderProfileInput {
  readonly newRiderId: string;
  readonly authSubject: string;
  readonly displayName: string;
  readonly callsign: string | null;
  readonly homeArea: string | null;
  /** Omitted keeps the current username; null clears it. */
  readonly username?: string | null;
}

/** Lowercase letters, digits, '_' and '.', starting with a letter. */
export const USERNAME_PATTERN = /^[a-z][a-z0-9_.]{2,19}$/;

/** "@Imad" and " imad " both become "imad"; null when not a valid handle. */
export function normalizeUsername(value: string): string | null {
  const normalized = value.trim().replace(/^@/, '').toLowerCase();
  return USERNAME_PATTERN.test(normalized) ? normalized : null;
}

export class UsernameTakenError extends Error {
  constructor() {
    super('That username is already used by another Rider.');
    this.name = 'UsernameTakenError';
  }
}
