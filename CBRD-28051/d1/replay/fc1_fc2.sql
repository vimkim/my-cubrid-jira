-- A: F-C1 CREATE + boundary
CREATE TABLE t_self (r t_self, a BIT(129600)) DONT_REUSE_OID;
CREATE TABLE t_self_ok (r t_self_ok, a BIT(129536)) DONT_REUSE_OID;
INSERT INTO t_self_ok (a) VALUES (B'1');
UPDATE t_self_ok SET r = (SELECT t FROM t_self_ok t LIMIT 1);
SELECT COUNT(*) FROM t_self_ok WHERE r IS NOT NULL;
-- B: F-C1 ALTER ADD self-ref
CREATE TABLE t_alt (a BIT(129600)) DONT_REUSE_OID;
ALTER TABLE t_alt ADD COLUMN r t_alt;
SELECT attr_name FROM db_attribute WHERE class_name='t_alt' ORDER BY 1;
-- C: F-C1 via subclass
CREATE TABLE p_sr (a INT) DONT_REUSE_OID;
CREATE TABLE c_sr UNDER p_sr (b BIT(129536)) DONT_REUSE_OID;
ALTER TABLE p_sr ADD COLUMN r p_sr;
SELECT attr_name FROM db_attribute WHERE class_name='p_sr' ORDER BY 1;
-- D: F-C2 (prior round repro shape)
CREATE TABLE a_sup (x BIT(8));
CREATE TABLE b_sup (x BIT(129000));
CREATE TABLE c_sub UNDER a_sup, b_sup (c1 BIGINT, c2 BIGINT, c3 BIGINT, c4 BIGINT, c5 BIGINT, c6 BIGINT, c7 BIGINT, c8 BIGINT, c9 BIGINT, c10 BIGINT) INHERIT x OF a_sup;
INSERT INTO c_sub (c1) VALUES (1);
CREATE INDEX i_a ON a_sup (x);
INSERT INTO a_sup VALUES (B'1');
DROP TABLE a_sup;
SELECT class_name FROM db_class WHERE class_name IN ('a_sup','b_sup','c_sub') ORDER BY 1;
SELECT attr_name, data_type, prec, from_class_name FROM db_attribute WHERE class_name='c_sub' AND attr_name='x';
SELECT COUNT(*) FROM ONLY a_sup;
SELECT index_name FROM db_index WHERE class_name='a_sup';
INSERT INTO c_sub (c1) VALUES (2);
SELECT COUNT(*) FROM c_sub;
DROP TABLE b_sup;
DROP TABLE a_sup;
SELECT class_name FROM db_class WHERE class_name IN ('a_sup','b_sup','c_sub') ORDER BY 1;
-- D2: F-C2 in one transaction w/ autocommit off is covered by csql default autocommit on
-- E: ordinary DROP of superclass
CREATE TABLE p2 (a INT, big BIT(120000));
CREATE TABLE c2 UNDER p2 (b INT);
DROP TABLE p2;
SELECT attr_name FROM db_attribute WHERE class_name='c2' ORDER BY 1;
-- E2: DROP superclass with a view subclass-like dependency is N/A; DROP grandfathered legacy-size? not constructible
