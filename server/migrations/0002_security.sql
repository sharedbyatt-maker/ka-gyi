-- Retain the latest login per installation and the three most recently active.
DELETE FROM sessions WHERE rowid IN (
  SELECT rowid FROM (SELECT rowid, row_number() OVER (
    PARTITION BY email, installation ORDER BY expires DESC,rowid DESC
  ) AS rank FROM sessions) WHERE rank>1
);
DELETE FROM sessions WHERE rowid IN (
  SELECT rowid FROM (SELECT rowid,row_number() OVER (
    PARTITION BY email ORDER BY expires DESC,rowid DESC
  ) AS rank FROM sessions) WHERE rank>3
);
CREATE UNIQUE INDEX one_session_per_device ON sessions(email,installation);
CREATE INDEX session_expiry ON sessions(expires);
CREATE TABLE admin_sessions(
  step INTEGER PRIMARY KEY, digest TEXT UNIQUE NOT NULL, expires INTEGER NOT NULL
);
CREATE INDEX admin_expiry ON admin_sessions(expires);
CREATE TRIGGER invalidate_last_sale AFTER UPDATE OF active ON sales
WHEN OLD.active=1 AND NEW.active=0 AND NOT EXISTS(
  SELECT 1 FROM sales WHERE email=OLD.email AND active=1
)
BEGIN
  DELETE FROM sessions WHERE email=OLD.email;
  DELETE FROM challenges WHERE email=OLD.email;
END;
ALTER TABLE sessions ADD COLUMN device_id TEXT;
UPDATE sessions SET device_id=lower(hex(randomblob(16)));
CREATE UNIQUE INDEX session_device_id ON sessions(device_id);
