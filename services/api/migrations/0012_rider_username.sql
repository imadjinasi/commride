-- Short, human-friendly Rider handles for invitations ("@imad").
-- Stored lowercase; unique among Riders who chose one.

PRAGMA foreign_keys = ON;

ALTER TABLE riders ADD COLUMN username TEXT
  CHECK (username IS NULL OR length(username) BETWEEN 3 AND 20);

CREATE UNIQUE INDEX idx_riders_username
  ON riders(username)
  WHERE username IS NOT NULL;
