-- F-E1 re-check (attempt 6): ADD with an attached INHERIT resolution
create table a6_a (x bit(8));
create table a6_b (x bit(1600));
create table a6_c under a6_a, a6_b (id int, v int, content bit varying storage force_inline) inherit x of a6_a;
insert into a6_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table a6_c add attribute z int inherit x of a6_b;
select 'A6_COLS', attr_name, prec, from_class_name from db_attribute where class_name = 'a6_c' and attr_name in ('x', 'z') order by 2;
update a6_c set v = v + 1;
select 'A6_V', v from a6_c;
-- control: the same INHERIT alone is rejected
create table a6_ia (x bit(8));
create table a6_ib (x bit(1600));
create table a6_ic under a6_ia, a6_ib (id int, v int, content bit varying storage force_inline) inherit x of a6_ia;
insert into a6_ic (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table a6_ic inherit x of a6_ib;
select 'A6_CTRL_X', prec, from_class_name from db_attribute where class_name = 'a6_ic' and attr_name = 'x';
