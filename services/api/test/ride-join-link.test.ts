import { beforeEach, describe, expect, it } from 'vitest';

import type {
  AuthenticatedIdentity,
  IdentityVerifier,
} from '../src/auth/identity';
import { D1ClubRideReadRepository } from '../src/clubs-rides/read-repository';
import { D1ClubRideRepository } from '../src/clubs-rides/repository';
import { normalizeJoinCode } from '../src/ride-join-links/handler';
import { D1RideJoinLinkRepository } from '../src/ride-join-links/repository';
import { D1RiderRepository } from '../src/riders/rider-repository';
import { handleRequest } from '../src/router';
import { createSqliteD1, type SqliteD1 } from './support/sqlite-d1';

class TokenIdentityVerifier implements IdentityVerifier {
  async verify(token: string): Promise<AuthenticatedIdentity> {
    return { subject: `firebase-${token}` };
  }
}

describe('Ride join link', () => {
  let db: SqliteD1;
  let codes: string[];
  let call: (
    token: string,
    method: string,
    path: string,
    body?: unknown,
  ) => Promise<Response>;
  let rideId: string;
  let clubId: string;

  beforeEach(async () => {
    db = await createSqliteD1();
    let nextId = 1;
    codes = ['K7P2QX4M', 'ZZ23ABCD'];
    const overrides = {
      identityVerifier: new TokenIdentityVerifier(),
      riderRepository: new D1RiderRepository(db.d1),
      clubRideRepository: new D1ClubRideRepository(db.d1),
      clubRideReadRepository: new D1ClubRideReadRepository(db.d1),
      rideJoinLinkRepository: new D1RideJoinLinkRepository(db.d1),
      joinCodeFactory: () => codes.shift() ?? 'NOCODE22',
      idFactory: () => `id-${nextId++}`,
      now: () => new Date('2026-10-17T08:00:00.000Z'),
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

    for (const [token, name] of [
      ['leader', 'Imad'],
      ['guest', 'Budi'],
    ] as const) {
      expect((await call(token, 'PUT', '/v1/me', { displayName: name })).status)
        .toBe(200);
    }
    const club = await call('leader', 'POST', '/v1/clubs', {
      name: 'Soloist Riders',
      slug: 'soloist',
    });
    expect(club.status).toBe(201);
    clubId = ((await club.json()) as { club: { id: string } }).club.id;
    const ride = await call('leader', 'POST', `/v1/clubs/${clubId}/rides`, {
      title: 'Sunmori Kuningan',
      scheduledStartAt: '2026-10-18T23:00:00.000Z',
    });
    expect(ride.status).toBe(201);
    rideId = ((await ride.json()) as { ride: { id: string } }).ride.id;
  });

  it('lets only the Leader create a stable code, and reset replaces it', async () => {
    const denied = await call('guest', 'POST', `/v1/rides/${rideId}/join-link`);
    expect(denied.status).toBe(403);

    const first = await call('leader', 'POST', `/v1/rides/${rideId}/join-link`);
    expect(await first.json()).toMatchObject({ code: 'K7P2QX4M' });
    const again = await call('leader', 'POST', `/v1/rides/${rideId}/join-link`);
    expect(await again.json()).toMatchObject({ code: 'K7P2QX4M' });

    const reset = await call(
      'leader',
      'POST',
      `/v1/rides/${rideId}/join-link`,
      { reset: true },
    );
    expect(await reset.json()).toMatchObject({ code: 'ZZ23ABCD' });
    expect((await call('guest', 'GET', '/v1/join/K7P2QX4M')).status).toBe(404);
  });

  it('previews then joins as a guest without Club membership', async () => {
    await call('leader', 'POST', `/v1/rides/${rideId}/join-link`);

    const preview = await call('guest', 'GET', '/v1/join/k7p2-qx4m');
    expect(preview.status).toBe(200);
    expect(await preview.json()).toMatchObject({
      ride: {
        title: 'Sunmori Kuningan',
        clubName: 'Soloist Riders',
        leaderName: 'Imad',
        participantCount: 1,
      },
      joined: false,
      closed: false,
    });

    const joined = await call('guest', 'POST', '/v1/join/K7P2QX4M');
    expect(joined.status).toBe(200);
    expect(await joined.json()).toMatchObject({
      membership: { role: 'member', status: 'joined' },
    });

    // Joining twice is harmless.
    expect((await call('guest', 'POST', '/v1/join/K7P2QX4M')).status).toBe(200);

    // Still not a Club member: Club Ride list stays closed…
    expect((await call('guest', 'GET', `/v1/clubs/${clubId}/rides`)).status)
      .toBe(403);
    // …but the Ride appears in the guest's own list.
    const mine = await call('guest', 'GET', '/v1/me/rides');
    expect(await mine.json()).toMatchObject({
      rides: [
        {
          ride: { id: rideId, title: 'Sunmori Kuningan' },
          clubName: 'Soloist Riders',
          membership: { role: 'member', status: 'joined' },
        },
      ],
    });
  });

  it('keeps an invited role and closes joining after the Ride is cancelled', async () => {
    await call('leader', 'POST', `/v1/rides/${rideId}/join-link`);
    const guest = (await (await call('guest', 'GET', '/v1/me')).json()) as {
      rider: { id: string };
    };
    await call('leader', 'POST', `/v1/rides/${rideId}/members/invite`, {
      riderId: guest.rider.id,
      role: 'sweeper',
    });
    const joined = await call('guest', 'POST', '/v1/join/K7P2QX4M');
    expect(await joined.json()).toMatchObject({
      membership: { role: 'sweeper', status: 'joined' },
    });

    await call('leader', 'POST', `/v1/rides/${rideId}/cancel`);
    expect((await call('leader', 'POST', `/v1/rides/${rideId}/join-link`)).status)
      .toBe(409);
    const late = await call('guest', 'GET', '/v1/join/K7P2QX4M');
    expect(await late.json()).toMatchObject({ closed: true });
  });

  it('rejects unknown and malformed codes', async () => {
    expect((await call('guest', 'GET', '/v1/join/AAAAAAAA')).status).toBe(404);
    expect((await call('guest', 'POST', '/v1/join/abc')).status).toBe(404);
    expect(normalizeJoinCode('k7p2 qx4m')).toBe('K7P2QX4M');
    expect(normalizeJoinCode('O0I1L000')).toBeNull();
  });
});
