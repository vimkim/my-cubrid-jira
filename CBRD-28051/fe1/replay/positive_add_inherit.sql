-- F-E1 positive: ADD with an attached INHERIT that widens x from bit(8) to bit(1600); the FORCE_INLINE row (8000 bytes) still fits, so the ALTER is accepted
create table fp_a (x bit(8));
create table fp_b (x bit(1600));
create table fp_c under fp_a, fp_b (id int, v int, content bit varying storage force_inline) inherit x of fp_a;
insert into fp_c (id, v, content) values (1, 0, cast (repeat ('AA', 8000) as bit varying));
alter table fp_c add attribute z int inherit x of fp_b;
select 'FP_COLS', attr_name, prec, from_class_name from db_attribute where class_name = 'fp_c' and attr_name in ('x', 'z') order by 2;
update fp_c set v = v + 1, z = 7 where id = 1;
select 'FP_V', v, z from fp_c;
-- the same with a subclass under fp_c: the subclass widens too and its row fits
create table fq_a (x bit(8));
create table fq_b (x bit(1600));
create table fq_c under fq_a, fq_b (id int, v int) inherit x of fq_a;
create table fq_d under fq_c (content bit varying storage force_inline);
insert into fq_d (id, v, content) values (1, 0, cast (repeat ('AA', 8000) as bit varying));
alter table fq_c add attribute z int inherit x of fq_b;
select 'FQ_COLS', class_name, attr_name, prec, from_class_name from db_attribute where class_name in ('fq_c', 'fq_d') and attr_name in ('x', 'z') order by 2, 3;
update fq_d set v = v + 1;
select 'FQ_V', v from fq_d;
-- negative through a subclass: fr_d holds the large row, fr_c is altered
create table fr_a (x bit(8));
create table fr_b (x bit(1600));
create table fr_c under fr_a, fr_b (id int, v int) inherit x of fr_a;
create table fr_d under fr_c (content bit varying storage force_inline);
insert into fr_d (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table fr_c add attribute z int inherit x of fr_b;
select 'FR_COLS', class_name, attr_name, prec, from_class_name from db_attribute where class_name in ('fr_c', 'fr_d') and attr_name in ('x', 'z') order by 2, 3;
update fr_d set v = v + 1;
select 'FR_V', v from fr_d;
