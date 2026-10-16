import {
  type RiderProfile,
  type UpsertRiderProfileInput,
  UsernameTakenError,
} from './rider-profile';

export interface RiderRepository {
  findByAuthSubject(authSubject: string): Promise<RiderProfile | null>;

  findById(riderId: string): Promise<RiderProfile | null>;

  /** Throws UsernameTakenError when the requested username is in use. */
  upsertProfile(input: UpsertRiderProfileInput): Promise<RiderProfile>;

  /** Optional so test fakes without usernames keep compiling. */
  findByUsername?(username: string): Promise<RiderProfile | null>;
}

interface RiderRow {
  readonly id: string;
  readonly auth_subject: string;
  readonly display_name: string;
  readonly username: string | null;
  readonly callsign: string | null;
  readonly home_area: string | null;
  readonly created_at: string;
  readonly updated_at: string;
}

export class D1RiderRepository implements RiderRepository {
  constructor(private readonly database: D1Database) {}

  async findByAuthSubject(authSubject: string): Promise<RiderProfile | null> {
    const row = await this.database
      .prepare(
        `
        SELECT
          id,
          auth_subject,
          display_name,
          username,
          callsign,
          home_area,
          created_at,
          updated_at
        FROM riders
        WHERE auth_subject = ?
        LIMIT 1
        `,
      )
      .bind(authSubject)
      .first<RiderRow>();

    return row == null ? null : mapRiderRow(row);
  }

  async findById(riderId: string): Promise<RiderProfile | null> {
    const row = await this.database
      .prepare(
        `
        SELECT
          id,
          auth_subject,
          display_name,
          username,
          callsign,
          home_area,
          created_at,
          updated_at
        FROM riders
        WHERE id = ?
        LIMIT 1
        `,
      )
      .bind(riderId)
      .first<RiderRow>();

    return row == null ? null : mapRiderRow(row);
  }

  async upsertProfile(
    input: UpsertRiderProfileInput,
  ): Promise<RiderProfile> {
    const setUsername = input.username !== undefined;
    try {
      await this.database
        .prepare(
          `
          INSERT INTO riders(
            id,
            auth_subject,
            display_name,
            callsign,
            home_area,
            username
          ) VALUES (?1, ?2, ?3, ?4, ?5, CASE WHEN ?7 = 1 THEN ?6 ELSE NULL END)
          ON CONFLICT(auth_subject) DO UPDATE SET
            display_name = excluded.display_name,
            callsign = excluded.callsign,
            home_area = excluded.home_area,
            username = CASE WHEN ?7 = 1 THEN ?6 ELSE riders.username END,
            updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
          `,
        )
        .bind(
          input.newRiderId,
          input.authSubject,
          input.displayName,
          input.callsign,
          input.homeArea,
          input.username ?? null,
          setUsername ? 1 : 0,
        )
        .run();
    } catch (error) {
      if (String(error).includes('UNIQUE') && String(error).includes('username')) {
        throw new UsernameTakenError();
      }
      throw error;
    }

    const profile = await this.findByAuthSubject(input.authSubject);
    if (profile == null) {
      throw new Error('Rider profile was not persisted.');
    }

    return profile;
  }

  async findByUsername(username: string): Promise<RiderProfile | null> {
    const row = await this.database
      .prepare(
        `
        SELECT
          id,
          auth_subject,
          display_name,
          username,
          callsign,
          home_area,
          created_at,
          updated_at
        FROM riders
        WHERE username = ?1 AND deleted_at IS NULL
        LIMIT 1
        `,
      )
      .bind(username)
      .first<RiderRow>();

    return row == null ? null : mapRiderRow(row);
  }
}

function mapRiderRow(row: RiderRow): RiderProfile {
  return {
    id: row.id,
    authSubject: row.auth_subject,
    displayName: row.display_name,
    username: row.username,
    callsign: row.callsign,
    homeArea: row.home_area,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}
