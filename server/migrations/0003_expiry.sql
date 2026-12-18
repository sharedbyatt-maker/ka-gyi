-- A fresh rate-limit bucket drives a small, indexed cleanup. Idle databases
-- retain expired rows until activity resumes. Authorization checks expiry separately.
CREATE INDEX limits_expiry ON limits(expires);
CREATE INDEX challenges_expiry ON challenges(expires);
CREATE TRIGGER prune_expired AFTER INSERT ON limits
BEGIN
  DELETE FROM limits WHERE rowid IN
    (SELECT rowid FROM limits WHERE expires < unixepoch() ORDER BY expires LIMIT 8);
  DELETE FROM challenges WHERE rowid IN
    (SELECT rowid FROM challenges WHERE expires < unixepoch() ORDER BY expires LIMIT 8);
  DELETE FROM sessions WHERE rowid IN
    (SELECT rowid FROM sessions WHERE expires < unixepoch() ORDER BY expires LIMIT 8);
  DELETE FROM admin_sessions WHERE rowid IN
    (SELECT rowid FROM admin_sessions WHERE expires < unixepoch() ORDER BY expires LIMIT 8);
END;
