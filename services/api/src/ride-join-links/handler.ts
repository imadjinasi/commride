import { authenticateRider } from '../auth/authenticated-rider';
import type { IdentityVerifier } from '../auth/identity';
import type { ClubRideRepository } from '../clubs-rides/repository';
import { errorResponse, jsonResponse } from '../http/json';
import type { RiderRepository } from '../riders/rider-repository';
import type { RideJoinLinkRepository } from './repository';

export interface RideJoinLinkHandlerDependencies {
  readonly identityVerifier: IdentityVerifier;
  readonly riderRepository: RiderRepository;
  readonly clubRideRepository: ClubRideRepository;
  readonly rideJoinLinkRepository: RideJoinLinkRepository;
  /** Deterministic codes in tests. */
  readonly codeFactory?: () => string;
  readonly now?: () => Date;
}

/** No 0/O, 1/I/L: codes are read aloud and typed from WhatsApp. */
export const JOIN_CODE_ALPHABET = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const JOIN_CODE_LENGTH = 8;

const LINK_PATH = /^\/v1\/rides\/([^/]+)\/join-link$/;
const JOIN_PATH = /^\/v1\/join\/([^/]+)$/;
const MY_RIDES_PATH = '/v1/me/rides';

type Route =
  | { readonly kind: 'link'; readonly rideId: string }
  | { readonly kind: 'join'; readonly code: string }
  | { readonly kind: 'my_rides' };

function matchRoute(pathname: string): Route | null {
  if (pathname === MY_RIDES_PATH) {
    return { kind: 'my_rides' };
  }
  const link = LINK_PATH.exec(pathname);
  if (link?.[1] != null) {
    return { kind: 'link', rideId: decodeURIComponent(link[1]) };
  }
  const join = JOIN_PATH.exec(pathname);
  if (join?.[1] != null) {
    return { kind: 'join', code: decodeURIComponent(join[1]) };
  }
  return null;
}

export function isRideJoinLinkPath(pathname: string): boolean {
  return matchRoute(pathname) != null;
}

export function generateJoinCode(): string {
  const bytes = new Uint8Array(JOIN_CODE_LENGTH);
  crypto.getRandomValues(bytes);
  let code = '';
  for (const byte of bytes) {
    code += JOIN_CODE_ALPHABET[byte % JOIN_CODE_ALPHABET.length];
  }
  return code;
}

/** Accepts "k7p2-qx4m" or "K7P2QX4M"; returns null for anything else. */
export function normalizeJoinCode(raw: string): string | null {
  const code = raw.toUpperCase().replace(/[\s-]/g, '');
  if (code.length !== JOIN_CODE_LENGTH) {
    return null;
  }
  for (const character of code) {
    if (!JOIN_CODE_ALPHABET.includes(character)) {
      return null;
    }
  }
  return code;
}

export async function handleRideJoinLinkRequest(
  request: Request,
  url: URL,
  requestId: string,
  dependencies: RideJoinLinkHandlerDependencies,
): Promise<Response | null> {
  const route = matchRoute(url.pathname);
  if (route == null) {
    return null;
  }

  const allowed =
    route.kind === 'my_rides'
      ? ['GET']
      : route.kind === 'link'
        ? ['POST']
        : ['GET', 'POST'];
  if (!allowed.includes(request.method)) {
    return errorResponse(
      'method_not_allowed',
      `Only ${allowed.join(' and ')} is supported for this endpoint.`,
      405,
      requestId,
    );
  }

  const authentication = await authenticateRider(
    request,
    dependencies.identityVerifier,
    dependencies.riderRepository,
  );
  if ('error' in authentication) {
    return errorResponse(
      authentication.error,
      authentication.message,
      authentication.status,
      requestId,
    );
  }
  const rider = authentication.rider;
  const links = dependencies.rideJoinLinkRepository;
  const rides = dependencies.clubRideRepository;

  if (route.kind === 'my_rides') {
    const participating = await links.listParticipatingRides(rider.id);
    return jsonResponse({ rides: participating }, 200, requestId);
  }

  if (route.kind === 'link') {
    const membership = await rides.findRideMembership(route.rideId, rider.id);
    if (membership?.role !== 'leader' || membership.status === 'left') {
      return errorResponse(
        'ride_leader_required',
        'Only the Ride Leader can share the join link.',
        403,
        requestId,
      );
    }
    const ride = await rides.findRide(route.rideId);
    if (ride == null) {
      return errorResponse(
        'ride_not_found',
        'The Ride does not exist.',
        404,
        requestId,
      );
    }
    if (ride.status === 'completed' || ride.status === 'cancelled') {
      return errorResponse(
        'ride_state_conflict',
        'This Ride no longer accepts participants.',
        409,
        requestId,
      );
    }

    const body = await readJson(request);
    const reset = body?.['reset'] === true;
    let code = reset ? null : await links.findCodeForRide(route.rideId);
    if (code == null) {
      code = (dependencies.codeFactory ?? generateJoinCode)();
      await links.saveCode(
        route.rideId,
        code,
        (dependencies.now?.() ?? new Date()).toISOString(),
      );
    }
    return jsonResponse({ rideId: route.rideId, code }, 200, requestId);
  }

  const code = normalizeJoinCode(route.code);
  const rideId = code == null ? null : await links.findRideIdByCode(code);
  if (rideId == null) {
    return errorResponse(
      'join_code_not_found',
      'This join code is not valid. Ask the Leader for the latest link.',
      404,
      requestId,
    );
  }

  const preview = await links.preview(rideId);
  if (preview == null) {
    return errorResponse(
      'join_code_not_found',
      'This join code is not valid. Ask the Leader for the latest link.',
      404,
      requestId,
    );
  }

  const existing = await rides.findRideMembership(rideId, rider.id);
  const closed =
    preview.status === 'completed' || preview.status === 'cancelled';

  if (request.method === 'GET') {
    return jsonResponse(
      {
        ride: preview,
        joined: existing != null && existing.status !== 'invited' &&
          existing.status !== 'left',
        closed,
      },
      200,
      requestId,
    );
  }

  if (closed) {
    return errorResponse(
      'ride_state_conflict',
      'This Ride no longer accepts participants.',
      409,
      requestId,
    );
  }

  if (
    existing != null &&
    existing.status !== 'invited' &&
    existing.status !== 'left'
  ) {
    return jsonResponse({ membership: existing }, 200, requestId);
  }

  if (existing == null || existing.status === 'left') {
    await rides.inviteRideMember(rideId, rider.id, 'member');
  }
  const membership = await rides.acceptRideInvite(rideId, rider.id);
  if (membership == null || membership.status === 'invited') {
    return errorResponse(
      'ride_join_failed',
      'The Ride could not be joined. Try again.',
      409,
      requestId,
    );
  }
  return jsonResponse({ membership }, 200, requestId);
}

async function readJson(
  request: Request,
): Promise<Record<string, unknown> | null> {
  try {
    const text = await request.text();
    if (text.trim() === '') {
      return null;
    }
    const value: unknown = JSON.parse(text);
    return typeof value === 'object' && value != null && !Array.isArray(value)
      ? (value as Record<string, unknown>)
      : null;
  } catch {
    return null;
  }
}
