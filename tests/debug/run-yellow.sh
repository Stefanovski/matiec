#!/usr/bin/env sh
set -eu

compiler=${1:-../../iec2c}
case "$compiler" in
  /*) ;;
  *) compiler="$(pwd)/$compiler" ;;
esac

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
compiler_dir=$(CDPATH= cd -- "$(dirname -- "$compiler")" && pwd)
work_dir=${TMPDIR:-/tmp}/matiec-debug-yellow-$$
trap 'rm -rf "$work_dir"' EXIT HUP INT TERM
mkdir -p "$work_dir"

"$compiler" -g -I "$compiler_dir/lib" -T "$work_dir" "$source_dir/yellow.st"

grep -q 'PLC_DBG_ENTER' "$work_dir/POUS.c"
grep -q 'PLC_DBG_LEAVE' "$work_dir/POUS.c"
grep -q '(uint32_t)(uintptr_t)data__' "$work_dir/POUS.c"
grep -q '"name": "FB_PUMP", "kind": "function_block"' "$work_dir/program.debug.json"
grep -q '"name": "MAIN", "kind": "program"' "$work_dir/program.debug.json"
grep -q '"type": "function_block_call"' "$work_dir/program.debug.json"
grep -q 'CONFIG0.RES0.INSTANCE0.PUMP1.*FB_PUMP' "$work_dir/VARIABLES.csv"
grep -q 'CONFIG0.RES0.INSTANCE0.PUMP2.COUNTER.*DINT' "$work_dir/VARIABLES.csv"
grep -q 'CONFIG0.RES0.INSTANCE0.GROUP1.PUMP.COUNTER.*DINT' "$work_dir/VARIABLES.csv"
grep -q 'CONFIG0.RES0.INSTANCE0.VALUES.value.table\[0\].*DINT' "$work_dir/VARIABLES.csv"
grep -q 'CONFIG0.RES0.INSTANCE0.CONFIG.LIMIT.*DINT' "$work_dir/VARIABLES.csv"

pointer_enter_count=$(grep -F 'PLC_DBG_ENTER' "$work_dir/POUS.c" | grep -F -c '(uint32_t)(uintptr_t)data__')
test "$pointer_enter_count" -eq 3

echo 'matiec IEC debug yellow test: OK'
