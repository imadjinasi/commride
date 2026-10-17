-- One active join code per Ride, shared by the Leader (e.g. in a WhatsApp
-- group). Resetting replaces the row, which invalidates the previous code.
-- Joining through a code makes the Rider a Ride participant only; Club
-- membership is unchanged (guest participant).
CREATE TABLE ride_join_links (
  ride_id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  created_at TEXT NOT NULL,
  FOREIGN KEY (ride_id) REFERENCES rides(id) ON DELETE CASCADE
);
