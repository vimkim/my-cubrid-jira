#!/bin/bash
:<<'DESCRIPTION'
Issue: BTS 13355, a bug of the CUBRID issue tracker before JIRA, revised for CUBRIDQA-1136
Test: 30 clients insert 1,000 rows each, a string of 0 to 15,000 characters every 300 ms, into a reuse_oid table, while one client deletes the row with the smallest key 10,000 times. The later inserts reuse the pages of the deleted rows, so the load takes fewer than 13,376 pages of the data volumes; without the reuse the 30,000 inserted rows take more.
  The pages the load takes are the free pages before it minus the free pages after it, because the system catalog takes a number of pages that differs from build to build.
  The verdict also requires the 20,000 rows that remain, so that a client that fails gives NOK instead of the free pages of an empty table.
  The free pages depend on timing: the deletes must keep pace with the inserts, because the pages of a row deleted after the last insert stay with the table and are not counted as free.
The table is created by the dba user, the same user that TestOverflow connects as, because a table that PUBLIC creates is not found as dba.foo by dba.
DESCRIPTION

set -x
. $init_path/init.sh
init test
dbname=db13355

function free_page_count ()
{
    cubrid spacedb $dbname --size-unit=PAGE -s > space.log 2>&1
    cat space.log >&2
    awk '$1 == "PERMANENT" && $2 == "PERMANENT" && $3 == "DATA" {print $6}' space.log
}

cubrid_createdb $dbname
cubrid addvoldb -S --db-volume-size=512M -p data $dbname
cubrid addvoldb -S --db-volume-size=512M -p index $dbname

cubrid server start $dbname
cubrid broker start

csql -u dba -i create.sql $dbname
free_before=$(free_page_count)

port=`get_broker_port_from_shell_config`
javac TestOverflow.java
java TestOverflow localhost $dbname $port

free_page=$(free_page_count)
used_page=$(( ${free_before:-0} - ${free_page:-0} ))
row_count=$(csql -u dba $dbname -c "select count(*) from foo" | awk '/^ *[0-9]+ *$/ {print $1}')
echo "free_before=$free_before free_page=$free_page used_page=$used_page row_count=$row_count"

# used_page is an upper bound, not an exact count: how many pages of deleted rows the inserts reuse depends on timing
# a used_page of 0 or less means that the spacedb before the load printed no free pages
if [ "${row_count:-0}" -eq 20000 ] && [ "$used_page" -gt 0 ] && [ "$used_page" -lt 13376 ]
then
    write_ok
else
    write_nok "row_count=${row_count:-none} free_before=${free_before:-none} free_page=${free_page:-none} used_page=$used_page, expected 20000 rows and fewer than 13376 pages of PERMANENT DATA taken by the load"
fi

cubrid server stop $dbname
cubrid deletedb $dbname
cubrid broker stop
cubrid service stop
rm -f *.class space.log
finish
