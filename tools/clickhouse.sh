#!/usr/bin/env bash
# Opens ClickHouse for the extra after Day 95. It runs as one program (clickhouse local), with no server to start,
# and keeps its tables beside the other course databases, so `tools/devdb.sh reset` deletes them too.
#
#   tools/clickhouse.sh                       a prompt
#   tools/clickhouse.sh < 2-x.sql             run a file, the way the tests do
#   tools/clickhouse.sh -q "SHOW TABLES"      run one statement
#
# Only one copy can use the tables at a time, so leave the prompt (exit) before running a file.
set -euo pipefail
data="${DBMS_DEVDB_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/dbms-course}/clickhouse"
mkdir -p "$data"
exec clickhouse local --path "$data" "$@"
