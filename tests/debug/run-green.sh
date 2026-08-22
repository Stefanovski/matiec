#!/usr/bin/env sh
set -eu

compiler=${1:-../../iec2c}
case "$compiler" in
  /*) ;;
  *) compiler="$(pwd)/$compiler" ;;
esac

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
compiler_dir=$(CDPATH= cd -- "$(dirname -- "$compiler")" && pwd)
work_dir=${TMPDIR:-/tmp}/matiec-debug-green-$$
debug_dir=$work_dir/debug
production_dir=$work_dir/production
repeat_dir=$work_dir/repeat
statements_dir=$work_dir/statements
include_dir=$work_dir/include
trap 'rm -rf "$work_dir"' EXIT HUP INT TERM
mkdir -p "$debug_dir" "$production_dir" "$repeat_dir" "$statements_dir" "$include_dir"

"$compiler" -g -I "$compiler_dir/lib" -T "$debug_dir" "$source_dir/green.st"
"$compiler" -g -I "$compiler_dir/lib" -T "$repeat_dir" "$source_dir/green.st"
"$compiler" -I "$compiler_dir/lib" -T "$production_dir" "$source_dir/green.st"
"$compiler" -g -I "$compiler_dir/lib" -T "$statements_dir" "$source_dir/statements.st"
(
  cd "$source_dir"
  "$compiler" -g -I "$compiler_dir/lib" -T "$include_dir" include-main.st
)

test -s "$debug_dir/program.debug.json"
grep -q '"format": "eurosonic-plc-debug"' "$debug_dir/program.debug.json"
grep -q '"version": 1' "$debug_dir/program.debug.json"
grep -q '"type": "assignment"' "$debug_dir/program.debug.json"
grep -q '"type": "if_condition"' "$debug_dir/program.debug.json"
grep -Eq '"key": "[^"]+", "name":' "$debug_dir/program.debug.json"
grep -Eq '"key": "[^"]+", "file":' "$debug_dir/program.debug.json"
cmp "$debug_dir/program.debug.json" "$repeat_dir/program.debug.json"

grep -q 'PLC_DBG_ENTER' "$debug_dir/POUS.c"
grep -q 'PLC_DBG_POINT' "$debug_dir/POUS.c"
grep -q 'PLC_DBG_EVAL' "$debug_dir/POUS.c"
grep -q 'PLC_DBG_LEAVE' "$debug_dir/POUS.c"
if grep -Eq 'PLC_DBG_|plc_debug_runtime' "$production_dir/POUS.c"; then
  echo 'production output unexpectedly contains IEC debug instrumentation' >&2
  exit 1
fi

for kind in assignment function_call function_block_call if_condition elsif_condition else_entry \
            case_selector case_arm_entry case_else_entry for_statement while_condition repeat_iteration \
            return exit continue; do
  grep -q "\"type\": \"$kind\"" "$statements_dir/program.debug.json"
done

grep -q 'PLC_DBG_EVAL' "$statements_dir/POUS.c"
grep -q 'PLC_DBG_POINT' "$statements_dir/POUS.c"

grep -q '__SET_VAR(data__->,COUNTER' "$include_dir/POUS.c"
if grep -q '#include "include-body.st"' "$include_dir/POUS.c"; then
  echo 'body-local IEC include leaked into generated C output' >&2
  exit 1
fi
grep -q '"file": "include-body.st"' "$include_dir/program.debug.json"

echo 'matiec IEC debug green test: OK'
