-- hornetmj repro (PR review comment 4770581375): ADD COLUMN vs ADD SUPERCLASS on a FORCE_INLINE row
create table f1_add (id int, v int, content bit varying storage force_inline);
insert into f1_add values (1, 0, cast (repeat ('AA', 16100) as bit varying));
alter table f1_add add column pad bit(1600);
select 'ADD_COLUMN_ATTRS', count(*) from db_attribute where class_name = 'f1_add' and attr_name = 'pad';
update f1_add set v = v + 1 where id = 1;
create table f1_sub (id int, v int, content bit varying storage force_inline);
insert into f1_sub values (1, 0, cast (repeat ('AA', 16100) as bit varying));
create table f1_sup (pad bit(1600));
alter table f1_sub add superclass f1_sup;
select 'ADD_SUPER_ATTRS', count(*) from db_attribute where class_name = 'f1_sub' and attr_name = 'pad';
update f1_sub set v = v + 1 where id = 1;
select 'F1_SUB_V', v from f1_sub;
