-- DROP of a superclass that switches a subclass's inherited column to a wider one, with a FORCE_INLINE row
create table r_a (x bit(8));
create table r_b (x bit(1600));
create table r_c under r_a, r_b (id int, v int, content bit varying storage force_inline) inherit x of r_a;
insert into r_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
update r_c set v = v + 1 where id = 1;
drop table r_a;
select 'R_C_X', data_type, prec, from_class_name from db_attribute where class_name = 'r_c' and attr_name = 'x';
update r_c set v = v + 1 where id = 1;
select 'R_C_V', v from r_c;
