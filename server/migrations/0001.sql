CREATE TABLE sales (
  id TEXT PRIMARY KEY, email TEXT, provider TEXT NOT NULL CHECK(provider IN ('KBZPay','WavePay')),
  reference TEXT NOT NULL, amount INTEGER NOT NULL CHECK(amount>0), created INTEGER NOT NULL,
  active INTEGER NOT NULL DEFAULT 1, UNIQUE(provider,reference)
);
CREATE INDEX sales_customer ON sales(email,active);
CREATE TABLE audit(id INTEGER PRIMARY KEY, sale_id TEXT NOT NULL, action TEXT NOT NULL, created INTEGER NOT NULL);
CREATE TRIGGER new_sale AFTER INSERT ON sales BEGIN
  INSERT INTO audit(sale_id,action,created) VALUES(new.id,'issued',unixepoch());
END;
CREATE TRIGGER changed AFTER UPDATE ON sales BEGIN
  INSERT INTO audit(sale_id,action,created) VALUES(new.id,CASE WHEN new.email IS NULL THEN 'erased' ELSE 'revoked' END,unixepoch());
END;
CREATE TABLE sessions(digest TEXT PRIMARY KEY,email TEXT NOT NULL,installation TEXT NOT NULL,expires INTEGER NOT NULL);
CREATE INDEX sessions_email ON sessions(email);
CREATE TABLE challenges(email TEXT PRIMARY KEY,digest TEXT NOT NULL,expires INTEGER NOT NULL,tries INTEGER DEFAULT 0);
CREATE TABLE limits(bucket TEXT PRIMARY KEY, hits INTEGER NOT NULL, expires INTEGER NOT NULL);
CREATE TABLE purchases(digest TEXT PRIMARY KEY,order_id TEXT,checked INTEGER NOT NULL,active INTEGER NOT NULL);
