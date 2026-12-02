-- INHERIT and DROP SUPERCLASS switching the resolved column to a wider one, with a FORCE_INLINE row
create table i_a (x bit(8));
create table i_b (x bit(1600));
create table i_c under i_a, i_b (id int, v int, content bit varying storage force_inline) inherit x of i_a;
insert into i_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table i_c inherit x of i_b;
select 'I_C_X', prec, from_class_name from db_attribute where class_name = 'i_c' and attr_name = 'x';
update i_c set v = v + 1 where id = 1;
create table d_a (x bit(8));
create table d_b (x bit(1600));
create table d_c under d_a, d_b (id int, v int, content bit varying storage force_inline) inherit x of d_a;
insert into d_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table d_c drop superclass d_a;
select 'D_C_X', prec, from_class_name from db_attribute where class_name = 'd_c' and attr_name = 'x';
update d_c set v = v + 1 where id = 1;
select 'D_C_V', v from d_c;
