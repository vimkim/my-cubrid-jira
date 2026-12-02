-- D-1 extra clauses with the same cause: DROP or RENAME of a superclass column that a subclass resolved
create table c_a (x bit(8));
create table c_b (x bit(1600));
create table c_c under c_a, c_b (id int, v int, content bit varying storage force_inline) inherit x of c_a;
insert into c_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table c_a drop column x;
select 'C_C_X', prec, from_class_name from db_attribute where class_name = 'c_c' and attr_name = 'x';
update c_c set v = v + 1 where id = 1;
create table e_a (x bit(8));
create table e_b (x bit(1600));
create table e_c under e_a, e_b (id int, v int, content bit varying storage force_inline) inherit x of e_a;
insert into e_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table e_a rename column x as y;
select 'E_C_X', attr_name, prec, from_class_name from db_attribute where class_name = 'e_c' and attr_name in ('x', 'y') order by 2;
update e_c set v = v + 1 where id = 1;
-- a grandchild widened by ADD SUPERCLASS on its parent
create table g_sup (pad bit(1600));
create table g_mid (id int);
create table g_leaf under g_mid (v int, content bit varying storage force_inline);
insert into g_leaf (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table g_mid add superclass g_sup;
select 'G_LEAF_PAD', count(*) from db_attribute where class_name = 'g_leaf' and attr_name = 'pad';
update g_leaf set v = v + 1 where id = 1;
-- dropping the superclass and the widened subclass in one statement is accepted
create table m_a (x bit(8));
create table m_b (x bit(1600));
create table m_c under m_a, m_b (id int, v int, content bit varying storage force_inline) inherit x of m_a;
insert into m_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
drop table m_a, m_c;
select 'M_LEFT', count(*) from db_class where class_name in ('m_a', 'm_b', 'm_c');
-- min size grows on a class without FORCE_INLINE: accepted (no scan)
create table n_sub (id int, v int, content bit varying);
insert into n_sub values (1, 0, cast (repeat ('AA', 16100) as bit varying));
create table n_sup (pad bit(1600));
alter table n_sub add superclass n_sup;
update n_sub set v = v + 1 where id = 1;
select 'N_V', v from n_sub;
-- ADD SUPERCLASS ... INHERIT in one clause
create table h_a (x bit(8));
create table h_b (x bit(1600));
create table h_c under h_a (id int, v int, content bit varying storage force_inline);
insert into h_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table h_c add superclass h_b inherit x of h_b;
select 'H_C', prec, from_class_name from db_attribute where class_name = 'h_c' and attr_name = 'x';
update h_c set v = v + 1 where id = 1;
select 'V', (select v from c_c), (select v from e_c), (select v from g_leaf), (select v from h_c);
