#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

source "$SCRIPT_DIR/trace.sh"
SIM_BUILD_DIR="$SCRIPT_DIR/build/smoke_store_misaligned_trap"

cd "$REPO_ROOT"

mkdir -p "$SIM_BUILD_DIR"

exec > >(tee "$SIM_BUILD_DIR/run.log") 2>&1

bash "$SCRIPT_DIR/build_hex.sh" \
  programs/asm/smoke_store_misaligned_trap.s \
  programs/hex/smoke_store_misaligned_trap.hex \
  software/runtime/trap_handler.s

run_verilator -sv --timing --binary -Wall -Wno-fatal -Werror-UNOPTFLAT \
  -Wno-DECLFILENAME -Wno-TIMESCALEMOD -Wno-UNUSEDSIGNAL \
  --top-module core_smoke_store_misaligned_trap_tb \
  --Mdir "$SIM_BUILD_DIR/obj_dir" \
  -o core_smoke_store_misaligned_trap \
  -f rtl/filelist.f \
  tb/core_smoke_store_misaligned_trap_tb.sv

run_simulation "$SIM_BUILD_DIR/core_smoke_store_misaligned_trap_tb.vcd" \
  "$SIM_BUILD_DIR/obj_dir/core_smoke_store_misaligned_trap"
