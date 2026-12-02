-- --no-auto-commit: a rejected inheritance DDL rolls back only to its own savepoint
create table t_sub (id int, v int, content bit varying storage force_inline);
insert into t_sub values (1, 0, cast (repeat ('AA', 16100) as bit varying));
create table t_sup (pad bit(1600));
commit;
insert into t_sub values (2, 0, cast (repeat ('AA', 10) as bit varying));
alter table t_sub add superclass t_sup;
drop table t_sup;
commit;
select 'T_ROWS', count(*) from t_sub;
select 'T_SUP_LEFT', count(*) from db_class where class_name = 't_sup';
select 'T_SUB_SUPERS', count(*) from db_direct_super_class where class_name = 't_sub';
update t_sub set v = v + 1;
commit;
