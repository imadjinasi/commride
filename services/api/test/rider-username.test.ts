import { beforeEach, describe, expect, it } from 'vitest';

import { D1AccountDeletionRepository } from '../src/account-deletion/repository';
import type {
  AuthenticatedIdentity,
  IdentityVerifier,
} from '../src/auth/identity';
import { D1ClubRideRepository } from '../src/clubs-rides/repository';
import { D1RiderRepository } from '../src/riders/rider-repository';
import { handleRequest } from '../src/router';
import { createSqliteD1, type SqliteD1 } from './support/sqlite-d1';

class TokenIdentityVerifier implements IdentityVerifier {
  async verify(token: string): Promise<AuthenticatedIdentity> {
    return { subject: `firebase-${token}` };
  }
}

describe('Rider usernames', () => {
  let db: SqliteD1;
  let call: (
    token: string,
    method: string,
    path: string,
    body?: unknown,
  ) => Promise<Response>;

  beforeEach(async () => {
    db = await createSqliteD1();
    let nextId = 1;
    const overrides = {
      identityVerifier: new TokenIdentityVerifier(),
      riderRepository: new D1RiderRepository(db.d1),
      clubRideRepository: new D1ClubRideRepository(db.d1),
      accountDeletionRepository: new D1AccountDeletionRepository(db.d1),
      idFactory: () => `id-${nextId++}`,
      now: () => new Date('2026-10-16T08:00:00.000Z'),
    };
    call = (token, method, path, body) =>
      handleRequest(
        new Request(`https://api.example.test${path}`, {
          method,
          headers: {
            authorization: `Bearer ${token}`,
            'content-type': 'application/json',
          },
          body: body == null ? undefined : JSON.stringify(body),
        }),
        {} as never,
        overrides,
      );
  });

  it('stores a normalized username and keeps it when omitted later', async () => {
    const created = await call('a', 'PUT', '/v1/me', {
      displayName: 'Imad',
      username: '@Imad_Rider',
    });
    expect(created.status).toBe(200);
    expect(await created.json()).toMatchObject({
      rider: { username: 'imad_rider' },
    });

    const renamed = await call('a', 'PUT', '/v1/me', { displayName: 'Imad J' });
    expect(await renamed.json()).toMatchObject({
      rider: { displayName: 'Imad J', username: 'imad_rider' },
    });
  });

  it('rejects a taken or malformed username', async () => {
    await call('a', 'PUT', '/v1/me', { displayName: 'A', username: 'imad' });

    const taken = await call('b', 'PUT', '/v1/me', {
      displayName: 'B',
      username: 'IMAD',
    });
    expect(taken.status).toBe(409);
    expect(await taken.json()).toMatchObject({
      error: { code: 'username_taken' },
    });

    for (const bad of ['ab', '1imad', 'imad rider', 'x'.repeat(21)]) {
      const response = await call('b', 'PUT', '/v1/me', {
        displayName: 'B',
        username: bad,
      });
      expect(response.status).toBe(400);
    }
  });

  it('invites a Rider by @username', async () => {
    await call('a', 'PUT', '/v1/me', { displayName: 'Owner' });
    await call('b', 'PUT', '/v1/me', { displayName: 'Budi', username: 'budi' });
    const club = (await (
      await call('a', 'POST', '/v1/clubs', {
        name: 'Soloist',
        slug: 'soloist',
      })
    ).json()) as { club: { id: string } };

    const invite = await call(
      'a',
      'POST',
      `/v1/clubs/${club.club.id}/members/invite`,
      { riderId: '@Budi' },
    );

    expect(invite.status).toBe(200);
    expect(
      db.query(
        "SELECT r.username, m.status FROM club_memberships m JOIN riders r ON r.id = m.rider_id WHERE r.username = 'budi'",
      ),
    ).toEqual([{ username: 'budi', status: 'invited' }]);
  });

  it('frees the username when the account is deleted', async () => {
    await call('a', 'PUT', '/v1/me', { displayName: 'A', username: 'imad' });
    expect((await call('a', 'DELETE', '/v1/me')).status).toBe(200);

    const reused = await call('b', 'PUT', '/v1/me', {
      displayName: 'B',
      username: 'imad',
    });
    expect(reused.status).toBe(200);
  });
});
