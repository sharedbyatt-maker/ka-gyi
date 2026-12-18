-- The displayed code only identifies a request. The phone keeps the bearer secret.
CREATE TABLE pairing(
 code TEXT PRIMARY KEY, owner TEXT NOT NULL, installation TEXT NOT NULL,
 digest TEXT NOT NULL UNIQUE, expires INTEGER NOT NULL,
 approved TEXT, sale_id TEXT, provider TEXT, reference TEXT, amount INTEGER
);
CREATE INDEX pairing_expiry ON pairing(expires);
CREATE INDEX pairing_owner ON pairing(owner);
CREATE TRIGGER prune_requests AFTER INSERT ON limits BEGIN
 DELETE FROM pairing WHERE rowid IN (SELECT rowid FROM pairing WHERE expires<=unixepoch() ORDER BY expires LIMIT 8);
END;
-- One atomic statement consumes the code, records a verified sale if needed
-- and reserves a device. Quota failures roll the entire operation back.
CREATE TRIGGER approve_pair AFTER UPDATE OF approved ON pairing WHEN NEW.approved IS NOT NULL BEGIN
 SELECT CASE WHEN NEW.expires<=unixepoch() THEN RAISE(ABORT,'pairExpired') END;
 SELECT CASE WHEN NEW.provider IS NULL AND NOT EXISTS(
   SELECT 1 FROM sales WHERE id=NEW.sale_id AND email=NEW.approved AND active=1
 ) THEN RAISE(ABORT,'inactiveSale') END;
 SELECT CASE WHEN NEW.provider IS NOT NULL AND EXISTS(
   SELECT 1 FROM sales WHERE provider=NEW.provider AND reference=NEW.reference
 ) THEN RAISE(ABORT,'duplicateSale') END;
 SELECT CASE WHEN NEW.provider IS NOT NULL AND EXISTS(
   SELECT 1 FROM sales WHERE email=NEW.approved AND active=1
 ) THEN RAISE(ABORT,'alreadyActive') END;
 SELECT CASE WHEN (SELECT count(*) FROM sessions WHERE email=NEW.approved
   AND installation<>NEW.installation AND expires>unixepoch())>=3 THEN RAISE(ABORT,'deviceLimit') END;
 INSERT INTO sales(id,email,provider,reference,amount,created)
   SELECT NEW.sale_id,NEW.approved,NEW.provider,NEW.reference,NEW.amount,unixepoch() WHERE NEW.provider IS NOT NULL;
 INSERT INTO sessions(digest,email,installation,expires,device_id)
 VALUES(NEW.digest,NEW.approved,NEW.installation,unixepoch()+15552000,lower(hex(randomblob(16))))
 ON CONFLICT(email,installation) DO UPDATE SET digest=excluded.digest,expires=excluded.expires,device_id=excluded.device_id;
 INSERT INTO audit(sale_id,action,created) VALUES(NEW.sale_id,'device-approved',unixepoch());
 DELETE FROM pairing WHERE code=NEW.code;
END;
ALTER TABLE sales ADD COLUMN deletion_requested INTEGER;
-- A deletion request is not a revocation. Record the two separately.
DROP TRIGGER changed;
CREATE TRIGGER changed AFTER UPDATE OF email,active ON sales
WHEN OLD.email IS NOT NEW.email OR OLD.active<>NEW.active
BEGIN
 INSERT INTO audit(sale_id,action,created)
 VALUES(NEW.id,CASE WHEN NEW.email IS NULL THEN 'erased' ELSE 'revoked' END,unixepoch());
END;
CREATE TRIGGER deletion_review AFTER UPDATE OF deletion_requested ON sales
WHEN OLD.deletion_requested IS NULL AND NEW.deletion_requested IS NOT NULL
BEGIN
 INSERT INTO audit(sale_id,action,created) VALUES(NEW.id,'deletion-requested',unixepoch());
END;
