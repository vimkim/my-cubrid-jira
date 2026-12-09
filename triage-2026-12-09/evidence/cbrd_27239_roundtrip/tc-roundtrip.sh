#!/bin/bash
:<<'DESCRIPTION'
Issue: CBRD-27239
Test: unloaddb --data-format=1 writes the rows of a class as binary, and --data-format=2 as binary in LZ4 blocks with an
XXH32 checksum; loaddb loads both in SA and CS mode with the same data as the source. The refused and damaged files
are in cbrd_27239_errors.
  1. setup: the source data is as created (answer file)
  2. layout: the binary classes have "%format 1|2 3 64 0" after "%class"; OBJECT reference classes, and a class with a
     collection of no element domain, which may hold OBJECT references, stay text
  3. format 2 is smaller than format 1
  4. unloaddb -S/-C x format 1/2 x loaddb -S/-C: the loaded data equals the source (answer files); after an SA load,
     the OBJECT references too
  5. format 2 with unloaddb -t 0 and -t 4 (SA load), and loaddb -C --periodic-commit=2: the data loads the same
     (a batch of format 2 is cut on a block boundary, which this TC does not count)
  6. a value too long for the target column: the same error as the text form, and the same rows under
     --error-control-file
  7. the unloaddb logs of the SA, CS, -t 0, and -t 4 runs hold exactly the warnings that t_par, t_ref, and t_any stay
     text and which options are ignored for each (5 verdicts, the last of the TC)
The NUMERIC values of t_fnum have a scale below zero or above their precision, which loaddb takes as they are: the
columns NUMERIC (10,-2), (3,5), (38,-84) and (38,127), and floating ones (1e200 is held with precision 40 and scale
-161).
DESCRIPTION

. $init_path/init.sh
init test

src=cbrd_27239_s
dst=cbrd_27239_d
# the strings hold Korean, so both databases are UTF-8
set_CUBRID_CHARSET en_US.utf8

cleanup ()
{
  cubrid server stop $src > /dev/null 2>&1
  cubrid server stop $dst > /dev/null 2>&1
  cubrid deletedb $src < /dev/null
  cubrid deletedb $dst < /dev/null
  rm -rf $src $dst lob_bak u_* *.cls *.sql *.out *.log *.txt *_temp_diff csql.access csql.err listdrv
}

abort ()
{
  write_nok "$1"
  cleanup
  finish
  exit 1
}

# run_check <mode> <sql file> <out file>: one csql session, its output normalized; a DELETE prints no fixed line
run_check ()
{
  csql -u dba -$1 $dst -i $2 > $3 2>&1
  format_csql_output $3
  sed -i '/rows\{0,1\} affected\./d' $3
}

# load_and_check <mode> <object file> <label> [loaddb options]: loads the file into the empty target, compares the
# data with the answer of the mode and empties the target again in the same csql session. A csql in SA mode starts
# the database every time, which is what this TC spends most of its time on.
load_and_check ()
{
  local mode=$1 file=$2 label=$3
  shift 3
  # a LOB value names a file of the source database, which emptying the target can remove
  cp -an lob_bak/. $src/lob/
  cubrid loaddb -$mode -u dba "$@" -d $file $dst > load_$label.log 2>&1
  run_check $mode check_$mode.sql data_$label.out
  compare_result_between_files cbrd_27239_roundtrip_$mode.answer data_$label.out
}

# warn_check <unload log> <what the options are called for t_ref and t_any>: unloaddb warns, in this order, about the
# class that an object column refers to, the class with an object column, and the collection of no element type, and
# says which options it ignores for each class. The whole log is compared, so any other line, such as a
# warning about another class, fails the verdict. The data of those classes is checked by the loads below.
warn_check ()
{
  local opts="$2"
  {
    echo "warning: [dba.t_par] is referenced by an object type."
    echo "So for class [dba.t_par], '--data-format' option is ignored."
    echo "warning: [dba.t_ref] has object type."
    echo "So for class [dba.t_ref], $opts."
    echo "warning: [dba.t_any] has set type of no element type."
    echo "So for class [dba.t_any], $opts."
  } > warn_expected.txt
  if cmp -s warn_expected.txt $1; then
    write_ok
  else
    write_nok "$1 should hold the warnings of warn_expected.txt: $(cat $1)"
  fi
}

cubrid server stop $src > /dev/null 2>&1
cubrid server stop $dst > /dev/null 2>&1
cubrid deletedb $src > /dev/null 2>&1 < /dev/null
cubrid deletedb $dst > /dev/null 2>&1 < /dev/null
rm -rf $src $dst lob_bak u_*
mkdir $src $dst
(cd $src && cubrid_createdb --db-volume-size=20M --log-volume-size=20M $src) > /dev/null 2>&1 \
  || abort "createdb $src failed"
# an object file names a LOB by its path under the LOB base path of the source, in the text form too, so the target
# shares that base path to read the LOB values it loads
lob_path=$(pwd)/$src/lob
mkdir -p $lob_path
(cd $dst && cubrid_createdb --db-volume-size=20M --log-volume-size=20M --lob-base-path=$lob_path $dst) \
  > /dev/null 2>&1 || abort "createdb $dst failed"

cat > schema.sql <<'EOF'
create table t_val (id int, si smallint, i int, bi bigint, f float, d double, n numeric(38,10), nf numeric,
  m monetary, dt date, tm time, ts timestamp, dtt datetime, tz timestamptz, dz datetimetz,
  ch char(5), vc varchar(100), b bit(16), vb bit varying(64), e enum('red', 'green', 'blue'), j json,
  s set(int), l list(varchar(10)), ms multiset(numeric(10,2)));
create table t_any (id int, o set);
create table t_lob (id int, b blob, c clob);
create table t_par (id int, name varchar(10)) dont_reuse_oid;
create table t_ref (id int, p t_par);
create table t_big (id int, v varchar);
create table t_rnd (id int, mark varchar(16), r bit varying);
create table t_fnum (id int, a numeric(10,-2), b numeric(3,5), c numeric(38,-84), d numeric(38,127), nf numeric);
EOF
# 70000 bytes of a Park-Miller generator, which LZ4 cannot make smaller, so their block is stored raw; the integer
# arithmetic stays exact in the doubles of awk, so the bytes are the same on every machine
hex=$(awk 'BEGIN {x = 20260514; for (i = 0; i < 70000; i++) {x = (x * 16807) % 2147483647; printf "%02x", int(x / 8388608) % 256}}')
{
  cat schema.sql
  echo "create table t_conv (id int, v varchar(20));"
  cat <<'EOF'
insert into t_val values (1, 32767, 2147483647, 9223372036854775807, 3.25, -1.5e300,
  1234567890123456789012345678.0123456789, 12345.678, $12.34, date '2024-02-29', time '23:59:59',
  timestamp '2024-01-01 09:00:00', datetime '2024-01-01 09:00:00.123',
  timestamptz '2024-07-01 10:00:00 Asia/Seoul', datetimetz '2024-11-03 01:30:00.000 America/New_York EDT',
  'ab', '한글 문자열', B'1010101010101010', X'0aff', 'green', '{"a":[1,2,{"b":null}]}',
  {3, 1, 2}, {'x', '', 'y'}, {1.50, 1.50, -2.25});
insert into t_val values (2, -32768, -2147483648, -9223372036854775807 - 1, 0, 0,
  -0.0000000001, -0.00001, \100, date '0001-01-01', time '00:00:00',
  timestamp '2000-01-01 00:00:01', datetime '9999-12-31 23:59:59.999',
  timestamptz '2024-01-01 00:00:00 +09:00', datetimetz '2024-01-01 00:00:00.000 -05:30',
  '', '', B'0', X'', 'red', '[]', {}, {}, {});
insert into t_val (id) values (3);
insert into t_any values (1, {1, 'a', 2.5}), (2, {}), (3, null);
insert into t_lob values (1, bit_to_blob (X'0a0b0c'), char_to_clob ('hello clob')), (2, null, null);
insert into t_par values (1, 'one'), (2, 'two');
insert into t_ref select 10, p from t_par p where p.id = 1;
insert into t_ref select 20, p from t_par p where p.id = 2;
insert into t_ref values (30, null);
insert into t_big values (0, repeat ('abc', 30000));
insert into t_big select rownum, 'row-' || rownum from db_attribute a, db_attribute b where rownum <= 5000;
insert into t_conv values (1, 'short'), (2, 'too long value'), (3, 'ok');
insert into t_fnum values (1, 123456789, 0.00012, 1e100, 1e-100, 1e200), (2, -1234500, -0.00999, -5e120, 0, 1e-40),
  (3, null, null, null, null, -1.5e-100), (4, 0, 0, 0, 0, 12345678901234567890123456789012345678e50);
EOF
  echo "insert into t_rnd values (1, 'MARK-A', X'$hex');"
} > setup_src.sql
csql -u dba -S $src -i setup_src.sql > setup_src.log 2>&1
{
  cat schema.sql
  echo "create table t_conv (id int, v varchar(5));"
} > setup_dst.sql
csql -u dba -S $dst -i setup_dst.sql > setup_dst.log 2>&1
cp -a $src/lob lob_bak

cat > check.sql <<'EOF'
select id, si, i, bi, f, d, n, nf, m, dt, tm, ts, dtt, tz, dz, ch, vc, b, vb, e, j, s, l, ms from t_val order by id;
select id, blob_to_bit (b), clob_to_char (c) from t_lob order by id;
select id, decode (v, repeat ('abc', 30000), 'PASS', 'FAIL') from t_big where id = 0;
select count(*) from t_big where id between 1 and 5000 and v = 'row-' || id;
select id, mark, octet_length (r), md5 (cast (r as varchar(140000))) from t_rnd order by id;
select id, o from t_any order by id;
select id, a, b, c, d, nf from t_fnum order by id;
EOF
cat > clear.sql <<'EOF'
delete from t_ref;
delete from t_par;
delete from t_val;
delete from t_any;
delete from t_lob;
delete from t_big;
delete from t_rnd;
delete from t_fnum;
EOF
# SA loads the OBJECT references too, CS loads none of them, in the text form either
{
  cat check.sql
  echo "select r.id, r.p.id, r.p.name from t_ref r order by 1;"
  cat clear.sql
} > check_S.sql
cat check.sql clear.sql > check_C.sql
printf 'dba.t_conv\n' > ignore_S.txt
printf 'dba.t_conv\ndba.t_par\ndba.t_ref\n' > ignore_C.txt

# unload with each format, in SA mode and then in CS mode
mkdir u_S0 u_S1 u_S2 u_S2t0 u_S2t4 u_C1 u_C2 u_conv0 u_conv2
for f in 0 1 2; do
  cubrid unloaddb -S -u dba -d --data-format=$f -O u_S$f $src > u_S$f.log 2>&1
done
cubrid unloaddb -S -u dba -d --data-format=2 -t 0 -O u_S2t0 $src > u_S2t0.log 2>&1
cubrid unloaddb -S -u dba -d --data-format=2 -t 4 -O u_S2t4 $src > u_S2t4.log 2>&1
echo "dba.t_conv" > conv.cls
for f in 0 2; do
  cubrid unloaddb -S -u dba -d --data-format=$f -i conv.cls --input-class-only -O u_conv$f $src > u_conv$f.log 2>&1
done
cubrid server start $src > /dev/null 2>&1 || abort "server start $src failed"
for f in 1 2; do
  cubrid unloaddb -C -u dba -d --data-format=$f -O u_C$f $src > u_C$f.log 2>&1
done

# 1. the source data is as created
csql -u dba -C $src -i check.sql > data_src.out 2>&1
format_csql_output data_src.out
compare_result_between_files cbrd_27239_roundtrip_C.answer data_src.out
cubrid server stop $src > /dev/null 2>&1

# 2. the binary classes have the %format line; the classes of OBJECT references, and t_any, whose collection of no
#    element domain may hold OBJECT references, stay text
for f in 1 2; do
  layout=$(LC_ALL=C awk '/^%class/ {c = $2; getline n; print c "=" (n ~ /^%format/ ? n : "text")}' u_S$f/${src}_objects \
    | sort | tr ' ' '_' | xargs)
  expected="[dba].[t_any]=text [dba].[t_big]=%format_${f}_3_64_0 [dba].[t_conv]=%format_${f}_3_64_0"
  expected="$expected [dba].[t_fnum]=%format_${f}_3_64_0"
  expected="$expected [dba].[t_lob]=%format_${f}_3_64_0"
  expected="$expected [dba].[t_par]=text [dba].[t_ref]=text [dba].[t_rnd]=%format_${f}_3_64_0"
  expected="$expected [dba].[t_val]=%format_${f}_3_64_0"
  if [ "$layout" = "$expected" ]; then
    write_ok
  else
    write_nok "format $f: expected the layout '$expected', got '$layout'"
  fi
done

# 3. format 2 is smaller than format 1
size1=$(stat -c %s u_S1/${src}_objects 2> /dev/null)
size2=$(stat -c %s u_S2/${src}_objects 2> /dev/null)
if [ "${size2:-0}" -gt 0 ] && [ "${size2:-0}" -lt "${size1:-0}" ]; then
  write_ok
else
  write_nok "format 2 should be smaller than format 1: format 1 '$size1' bytes, format 2 '$size2' bytes"
fi

# 4, 5. each unload loaded in SA mode, and format 2 written by one thread and by four
for u in S1 S2 C1 C2 S2t0 S2t4; do
  load_and_check S u_$u/${src}_objects S_$u --ignore-class-file=ignore_S.txt
done

cubrid server start $dst > /dev/null 2>&1 || abort "server start $dst failed"

# 4. each unload loaded in CS mode
for u in S1 S2 C1 C2; do
  load_and_check C u_$u/${src}_objects C_$u --ignore-class-file=ignore_C.txt
done

# 5. format 2 under --periodic-commit=2, whose batches end on block boundaries: only the data loaded is compared
load_and_check C u_S2/${src}_objects C_S2_pc2 --ignore-class-file=ignore_C.txt --periodic-commit=2

# 6. a value too long for the target column: the error of the text form, and the rows it loads under
#    --error-control-file. The binary file has one line more, its %format line, so the line numbers differ.
echo "-427" > ec_427.txt
cat > conv.sql <<'EOF'
select id, v from t_conv order by id;
delete from t_conv;
EOF
for m in C S; do
  [ $m = S ] && cubrid server stop $dst > /dev/null 2>&1
  for f in 0 2; do
    cubrid loaddb -$m -u dba --error-control-file=ec_427.txt -d u_conv$f/${src}_objects $dst > load_conv_ec_${m}_$f.log 2>&1
    run_check $m conv.sql conv_rows_${m}_$f.out
  done
  # the error itself, without --error-control-file; the rows CS loads before it are removed for the SA run
  for f in 0 2; do
    cubrid loaddb -$m -u dba -d u_conv$f/${src}_objects $dst > load_conv_${m}_$f.log 2>&1
    grep -a '^Line [0-9]*:Data overflow' load_conv_${m}_$f.log | sed 's/^Line [0-9]*://' > conv_${m}_$f.out
  done
  [ $m = C ] && csql -u dba -C $dst -c "delete from t_conv" > /dev/null 2>&1
  if [ -s conv_${m}_2.out ] && grep -qx 'Data overflow on data type "character varying".' conv_${m}_2.out; then
    compare_result_between_files conv_${m}_0.out conv_${m}_2.out
  else
    write_nok "$m: format 2 should report the overflow as text does; $(cat load_conv_${m}_2.log)"
  fi
  if grep -qE "^ +3 +'ok' *$" conv_rows_${m}_2.out; then
    compare_result_between_files conv_rows_${m}_0.out conv_rows_${m}_2.out
  else
    write_nok conv_rows_${m}_2.out
  fi
done

# 7. the classes that stay text are named in the warnings of unloaddb (logs written above): -t 1 and -t 4 ignore
#    --thread-count and --data-format for t_ref and t_any, -t 0 only --data-format; the CS unload warns the same
for u in S1 S2 S2t4 C1; do
  warn_check u_$u.log "'--thread-count' and '--data-format' options are ignored"
done
warn_check u_S2t0.log "'--data-format' option is ignored"

cleanup
finish
