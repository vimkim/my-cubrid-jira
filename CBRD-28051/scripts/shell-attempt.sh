#!/bin/bash
# usage: shell-attempt.sh <attempt-dir> <shell-corpus> <selection>
set -euo pipefail
ATTEMPT_DIR="$1"; CORPUS="$2"; SEL="$3"
TF=/home/vimkim/.claude/skills/cubrid-common/scripts/testkit-focused.py
SRC_CUBRID=/home/vimkim/.cub/install/CBRD-28051/debug_gcc
SRC_CTP=/home/vimkim/gh/ctp/develop/CTP
TESTKIT=/home/vimkim/.local/share/mise/installs/go-github-com-cubrid-systems-cubrid-testkit-cmd-testkit/f01005295d3f664a7b0795c604cfc5f145f35aa7/bin/testkit
JAVA8=/home/vimkim/.local/share/mise/installs/java/temurin-8.0.462+8
ENV_UNSET="CUBRID_BROKER_CONF_FILE CUBRID_BUILD_DIR CUBRID_CONF_FILE CUBRID_CUBRID_PORT_ID CUBRID_RUNTIME_READY"
mkdir -p "$ATTEMPT_DIR"/{home,conf}
cp -a "$SRC_CUBRID" "$ATTEMPT_DIR/cubrid"
cp -a "$SRC_CTP" "$ATTEMPT_DIR/CTP"
rm -rf "${ATTEMPT_DIR:?}/CTP/result"
if [ -d "$ATTEMPT_DIR/cubrid/databases" ]; then mv "$ATTEMPT_DIR/cubrid/databases" "$ATTEMPT_DIR/cubrid/databases.copied"; fi
mkdir -p "$ATTEMPT_DIR/cubrid/databases" "$ATTEMPT_DIR/cubrid/tmp"
python3 "$TF" quarantine-crash-artifacts --attempt-dir "$ATTEMPT_DIR"
python3 "$TF" prepare-config --suite shell --base-conf "$ATTEMPT_DIR/CTP/conf/shell_ci.conf" --output-conf "$ATTEMPT_DIR/conf/shell.conf" \
  --scenario "$CORPUS" --selection "$SEL" --output-expected-list "$ATTEMPT_DIR/expected-cases.txt"
set +e
env $(printf -- '-u %s ' $ENV_UNSET) \
  CCACHE_DISABLE=1 HOME="$ATTEMPT_DIR/home" CUBRID="$ATTEMPT_DIR/cubrid" CUBRID_DATABASES="$ATTEMPT_DIR/cubrid/databases" \
  CUBRID_TMP="$ATTEMPT_DIR/cubrid/tmp" CTP_HOME="$ATTEMPT_DIR/CTP" JAVA_HOME="$JAVA8" CUBRID_JAVA_HOME="$JAVA8" \
  PATH="$ATTEMPT_DIR/CTP/bin:$ATTEMPT_DIR/CTP/common/script:$ATTEMPT_DIR/cubrid/bin:$JAVA8/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
  LD_LIBRARY_PATH="$ATTEMPT_DIR/cubrid/lib" TESTKIT_NATIVE=shell TESTKIT_CONTAIN=1 \
  "$TESTKIT" shell -c "$ATTEMPT_DIR/conf/shell.conf" >"$ATTEMPT_DIR/run.log" 2>&1
RUNNER_EXIT=$?
set -e
echo "$RUNNER_EXIT" > "$ATTEMPT_DIR/exit.status"
echo "runner_exit=$RUNNER_EXIT"
python3 "$TF" verify --suite shell --result-dir "$ATTEMPT_DIR/CTP/result/shell/current_runtime_logs" --expected-list "$ATTEMPT_DIR/expected-cases.txt" \
  --run-log "$ATTEMPT_DIR/run.log" --runner-exit "$RUNNER_EXIT" 2>&1 | tee "$ATTEMPT_DIR/verify.txt"
