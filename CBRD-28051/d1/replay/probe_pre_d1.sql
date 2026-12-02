-- DROP COLUMN of a superclass attribute that a subclass resolved, so the subclass switches to a wider one
create table c_a (x bit(8));
create table c_b (x bit(1600));
create table c_c under c_a, c_b (id int, v int, content bit varying storage force_inline) inherit x of c_a;
insert into c_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table c_a drop column x;
select 'C_C_X', prec, from_class_name from db_attribute where class_name = 'c_c' and attr_name = 'x';
update c_c set v = v + 1 where id = 1;
-- RENAME COLUMN of the superclass attribute: subclass loses c_a's x and takes e_b's wider x
create table e_a (x bit(8));
create table e_b (x bit(1600));
create table e_c under e_a, e_b (id int, v int, content bit varying storage force_inline) inherit x of e_a;
insert into e_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table e_a rename column x as y;
select 'E_C_X', attr_name, prec, from_class_name from db_attribute where class_name = 'e_c' and attr_name in ('x','y');
update e_c set v = v + 1 where id = 1;
-- MODIFY a superclass column wider (CHANGE/MODIFY path)
create table m_a (x bit(8));
create table m_c under m_a (id int, v int, content bit varying storage force_inline);
insert into m_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table m_a modify x bit(1600);
select 'M_C_X', prec from db_attribute where class_name = 'm_c' and attr_name = 'x';
update m_c set v = v + 1 where id = 1;
