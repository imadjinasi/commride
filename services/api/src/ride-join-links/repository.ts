import type {
  Ride,
  RideMembership,
  RideRole,
  RideStatus,
  RideMembershipStatus,
} from '../clubs-rides/models';

export interface RideJoinPreview {
  readonly rideId: string;
  readonly title: string;
  readonly status: RideStatus;
  readonly scheduledStartAt: string | null;
  readonly clubName: string;
  readonly leaderName: string | null;
  readonly participantCount: number;
}

/** A Ride the Rider takes part in, with its Club name for guests. */
export interface ParticipatingRide {
  readonly ride: Ride;
  readonly clubName: string;
  readonly membership: RideMembership;
}

export interface RideJoinLinkRepository {
  findCodeForRide(rideId: string): Promise<string | null>;

  /** Inserts or replaces the Ride's code. */
  saveCode(rideId: string, code: string, createdAt: string): Promise<void>;

  findRideIdByCode(code: string): Promise<string | null>;

  preview(rideId: string): Promise<RideJoinPreview | null>;

  /** Rides where the Rider's participation has not been left. */
  listParticipatingRides(
    riderId: string,
  ): Promise<readonly ParticipatingRide[]>;
}

interface PreviewRow {
  readonly id: string;
  readonly title: string;
  readonly status: RideStatus;
  readonly scheduled_start_at: string | null;
  readonly club_name: string;
  readonly leader_name: string | null;
  readonly participant_count: number;
}

interface ParticipatingRow {
  readonly id: string;
  readonly club_id: string;
  readonly club_name: string;
  readonly created_by_rider_id: string;
  readonly title: string;
  readonly status: RideStatus;
  readonly scheduled_start_at: string | null;
  readonly actual_start_at: string | null;
  readonly ended_at: string | null;
  readonly notes: string | null;
  readonly created_at: string;
  readonly updated_at: string;
  readonly role: RideRole;
  readonly membership_status: RideMembershipStatus;
}

export class D1RideJoinLinkRepository implements RideJoinLinkRepository {
  constructor(private readonly database: D1Database) {}

  async findCodeForRide(rideId: string): Promise<string | null> {
    const row = await this.database
      .prepare('SELECT code FROM ride_join_links WHERE ride_id = ?')
      .bind(rideId)
      .first<{ code: string }>();
    return row?.code ?? null;
  }

  async saveCode(
    rideId: string,
    code: string,
    createdAt: string,
  ): Promise<void> {
    await this.database
      .prepare(
        `
        INSERT INTO ride_join_links(ride_id, code, created_at)
        VALUES (?, ?, ?)
        ON CONFLICT(ride_id) DO UPDATE SET
          code = excluded.code,
          created_at = excluded.created_at
        `,
      )
      .bind(rideId, code, createdAt)
      .run();
  }

  async findRideIdByCode(code: string): Promise<string | null> {
    const row = await this.database
      .prepare('SELECT ride_id FROM ride_join_links WHERE code = ?')
      .bind(code)
      .first<{ ride_id: string }>();
    return row?.ride_id ?? null;
  }

  async preview(rideId: string): Promise<RideJoinPreview | null> {
    const row = await this.database
      .prepare(
        `
        SELECT
          r.id,
          r.title,
          r.status,
          r.scheduled_start_at,
          c.name AS club_name,
          (
            SELECT rd.display_name
            FROM ride_memberships lm
            JOIN riders rd ON rd.id = lm.rider_id
            WHERE lm.ride_id = r.id
              AND lm.role = 'leader'
              AND lm.status != 'left'
            LIMIT 1
          ) AS leader_name,
          (
            SELECT COUNT(*)
            FROM ride_memberships pm
            WHERE pm.ride_id = r.id
              AND pm.status NOT IN ('invited', 'left')
          ) AS participant_count
        FROM rides r
        JOIN clubs c ON c.id = r.club_id
        WHERE r.id = ?
        `,
      )
      .bind(rideId)
      .first<PreviewRow>();
    if (row == null) {
      return null;
    }
    return {
      rideId: row.id,
      title: row.title,
      status: row.status,
      scheduledStartAt: row.scheduled_start_at,
      clubName: row.club_name,
      leaderName: row.leader_name,
      participantCount: Number(row.participant_count),
    };
  }

  async listParticipatingRides(
    riderId: string,
  ): Promise<readonly ParticipatingRide[]> {
    const result = await this.database
      .prepare(
        `
        SELECT
          r.id,
          r.club_id,
          c.name AS club_name,
          r.created_by_rider_id,
          r.title,
          r.status,
          r.scheduled_start_at,
          r.actual_start_at,
          r.ended_at,
          r.notes,
          r.created_at,
          r.updated_at,
          m.role,
          m.status AS membership_status
        FROM ride_memberships m
        JOIN rides r ON r.id = m.ride_id
        JOIN clubs c ON c.id = r.club_id
        WHERE m.rider_id = ? AND m.status != 'left'
        ORDER BY
          CASE WHEN r.scheduled_start_at IS NULL THEN 1 ELSE 0 END,
          r.scheduled_start_at ASC,
          r.created_at DESC
        `,
      )
      .bind(riderId)
      .all<ParticipatingRow>();

    return result.results.map((row) => ({
      ride: {
        id: row.id,
        clubId: row.club_id,
        createdByRiderId: row.created_by_rider_id,
        title: row.title,
        status: row.status,
        scheduledStartAt: row.scheduled_start_at,
        actualStartAt: row.actual_start_at,
        endedAt: row.ended_at,
        notes: row.notes,
        createdAt: row.created_at,
        updatedAt: row.updated_at,
      },
      clubName: row.club_name,
      membership: {
        rideId: row.id,
        riderId,
        role: row.role,
        status: row.membership_status,
      },
    }));
  }
}
