-- F-E1 savepoint scope (run with --no-auto-commit): a rejected ADD ... INHERIT rolls back only to its own savepoint
create table ft_a (x bit(8));
create table ft_b (x bit(1600));
create table ft_c under ft_a, ft_b (id int, v int, content bit varying storage force_inline) inherit x of ft_a;
insert into ft_c (id, v, content) values (1, 0, cast (repeat ('AA', 16100) as bit varying));
commit;
insert into ft_c (id, v, content) values (2, 0, cast (repeat ('AA', 10) as bit varying));
alter table ft_c add attribute z int inherit x of ft_b;
select 'FT_ROWS', count(*) from ft_c;
select 'FT_COLS', attr_name, prec, from_class_name from db_attribute where class_name = 'ft_c' and attr_name in ('x', 'z') order by 2;
update ft_c set v = v + 1;
select 'FT_V', id, v from ft_c order by id;
commit;
