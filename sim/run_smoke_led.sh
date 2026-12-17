#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SIM_BUILD_DIR="$SCRIPT_DIR/build/smoke_led"
cd "$SCRIPT_DIR/.."

mkdir -p "$SIM_BUILD_DIR"
exec > >(tee "$SIM_BUILD_DIR/run.log") 2>&1

# Use the board image as-is, including the full software delay.
if [[ ! -s programs/hex/smoke_led.hex ]]; then
  echo "Missing LED image. Run: bash sim/build_hex.sh programs/asm/smoke_led.s" >&2
  exit 1
fi

verilator -sv --timing --binary -Wall -Wno-fatal -Werror-UNOPTFLAT \
  -Wno-DECLFILENAME -Wno-TIMESCALEMOD -Wno-UNUSEDSIGNAL \
  --top-module core_smoke_led_tb \
  --Mdir "$SIM_BUILD_DIR/obj_dir" \
  -o core_smoke_led \
  -f rtl/filelist.f \
  tb/core_smoke_led_tb.sv

"$SIM_BUILD_DIR/obj_dir/core_smoke_led"
