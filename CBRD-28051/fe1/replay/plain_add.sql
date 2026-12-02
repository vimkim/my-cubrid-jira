-- plain ADD COLUMN with no INHERIT: behavior unchanged
-- (1) a bit(1600) column that the large FORCE_INLINE row cannot hold: rejected by the ADD COLUMN check
create table pa_t (id int, v int, content bit varying storage force_inline);
insert into pa_t values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table pa_t add column pad bit(1600);
select 'PA_COLS', count(*) from db_attribute where class_name = 'pa_t' and attr_name = 'pad';
-- (2) a small int column that fits: accepted
alter table pa_t add column z int;
select 'PA_Z', count(*) from db_attribute where class_name = 'pa_t' and attr_name = 'z';
update pa_t set v = v + 1, z = 3;
select 'PA_V', v, z from pa_t;
-- (3) plain ADD on a subclass of a multiple-inheritance class (resolution set at CREATE, none in the ALTER): accepted, x stays bit(8)
create table pb_a (x bit(8));
create table pb_b (x bit(1600));
create table pb_c under pb_a, pb_b (id int, v int, content bit varying storage force_inline) inherit x of pb_a;
insert into pb_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table pb_c add attribute z int;
select 'PB_COLS', attr_name, prec, from_class_name from db_attribute where class_name = 'pb_c' and attr_name in ('x', 'z') order by 2;
update pb_c set v = v + 1;
select 'PB_V', v from pb_c;
-- (4) plain ADD of a bit(1600) column to the superclass of the large row: rejected through the hierarchy
create table pc_s (id int);
create table pc_u under pc_s (v int, content bit varying storage force_inline);
insert into pc_u (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table pc_s add column pad bit(1600);
select 'PC_COLS', count(*) from db_attribute where class_name in ('pc_s', 'pc_u') and attr_name = 'pad';
update pc_u set v = v + 1;
select 'PC_V', v from pc_u;
