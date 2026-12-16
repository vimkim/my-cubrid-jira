#!/bin/sh
. $init_path/init.sh
init test

function wait_loaddb_start
{
  for ((i=0;i<10;i++))
  do
    sleep 2
    if [ $OS == "Windows_NT" ]
    then
        cnt=`ps -W |grep 'cub_admin'|grep -v 'grep'|wc -l`
    else
        cnt=`ps ux |grep 'cubrid loaddb --no-user-specified-name -udba -C -s tdb_schema -d tdb_objects'|grep -v 'grep'|wc -l`
    fi
	
    if [ $cnt -gt 0 ]
    then
        break
    fi
  done
}

#column without auto_increment 
set +x
cp tdb_objects_org tdb_objects
for ((i=1;i<1000001;i++))
do
    echo "$i 'abc$i'">>tdb_objects
done

set -x

#scenario 1: load without '-i tdb_indexes'
cubrid deletedb db1
rm -rf db1
mkdir db1
cd db1
cubrid_createdb db1
cd ..

cubrid server start db1
cubrid loaddb --no-user-specified-name -udba -C -s tdb_schema -d tdb_objects db1 > load1.log 2>&1 &
pid=$!
wait_loaddb_start

csql -u dba db1 -C -c "delete from foo where id=1" > data1.log 2>&1
csql -u dba db1 -C -c "select count(*) from foo" >> data1.log 2>&1
csql -u dba db1 -C -c "update foo set id=3 where id=2" >> data1.log 2>&1
csql -u dba db1 -C -c "update foo set name='new_name' where id=5" >> data1.log 2>&1
csql -u dba db1 -C -c "insert into foo values (2000000, 'name_2000000')" >> data1.log 2>&1

sed -i "s/[0-9]*|[0-9]*|[0-9]*//g" data1.log

wait $pid
echo ";sc foo" | csql -u dba db1 > schema1.log 2>&1
csql -u dba db1 -c "select count(*) from foo" > data2.log 2>&1
csql -u dba db1 -c "select * from foo where id<6 or id>1000000 order by id" >> data2.log 2>&1

compare_result_between_files schema1.answer schema1.log

sed -i "s/(.* sec)/( sec)/g" data*.log
compare_result_between_files data1.answer data1.log
compare_result_between_files data2.answer data2.log

cubrid service stop
cubrid deletedb db1
rm -rf db1

#scenario 2: load with '-i tdb_indexes'
cubrid deletedb db2
rm -rf db2
mkdir db2
cd db2
cubrid_createdb db2
cd ..

cubrid server start db2
cubrid loaddb --no-user-specified-name -udba -C -s tdb_schema -d tdb_objects -i tdb_indexes db2 > load2.log 2>&1 &
pid=$!
wait_loaddb_start

csql -u dba db2 -C -c "delete from foo where id=1" > data3.log 2>&1
csql -u dba db2 -C -c "select count(*) from foo" >> data3.log 2>&1
csql -u dba db2 -C -c "update foo set id=3 where id=2" >> data3.log 2>&1
csql -u dba db2 -C -c "update foo set name='new_name' where id=5" >> data3.log 2>&1
csql -u dba db2 -C -c "insert into foo values (2000000, 'name_2000000')" >> data3.log 2>&1

sed -i "s/[0-9]*|[0-9]*|[0-9]*//g" data3.log
sed -i "s/@${HOSTNAME}|[0-9]*/@/g" data3.log
sed -i 's/index [0-9]*/index /g' data3.log

wait $pid
echo ";sc foo" | csql -u dba db2 > schema2.log 2>&1
csql -u dba db2 -c "select count(*) from foo" > data4.log 2>&1
csql -u dba db2 -c "select * from foo where id<6 or id>1000000 order by id" >> data4.log 2>&1

compare_result_between_files schema2.answer schema2.log

sed -i "s/(.* sec)/( sec)/g" data*.log
compare_result_between_files data3.answer data3.log
compare_result_between_files data4.answer data4.log

cubrid service stop
cubrid deletedb db2
rm -rf db2 *.log csql.err *diff

finish

