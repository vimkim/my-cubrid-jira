 #!/bin/bash
set -x

. $init_path/init.sh
init test

dbname=bug_bts_8363
current_pwd=`pwd`

cubrid server stop $dbname
cubrid broker stop
cubrid deletedb $dbname

rm -rf $dbname

mkdir $dbname
cd $dbname
cubrid_createdb --db-volume-size=20M $dbname

change_broker_parameter  "CCI_DEFAULT_AUTOCOMMIT=OFF"

rm -rf $CUBRID/log/broker/sql_log/*
cubrid server start $dbname
cubrid broker start
sleep 5

cd $current_pwd
javac *.java

java Test_Hold_1

sleep 5

broker_log_converter $CUBRID/log/broker/sql_log/broker1_1.sql.log broker1.in
rm -rf $CUBRID/log/broker/sql_log/*
port=`get_broker_port_from_shell_config`
broker_log_runner -I localhost -P $port -d $dbname -u dba -e error.log -o logrun.log -a -Q broker1.in 

sum1=`grep "auto_commit"  $CUBRID/log/broker/sql_log/broker1_1.sql.log | wc -l`
sum2=`grep "auto_commit"  $CUBRID/log/broker/sql_log/query_editor_1.sql.log | wc -l`

if [ $sum1 -ne 0 -o $sum2 -ne 0 ]
then
        write_ok
else
        write_nok
fi

cubrid server stop $dbname
cubrid broker stop
restore_broker_conf

cubrid deletedb $dbname
rm -rf $dbname
rm *.class
rm -rf log*
finish
