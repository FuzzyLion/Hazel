#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

SIM_BUILD_DIR="$SCRIPT_DIR/build/cocotb_reg_file"
mkdir -p "$SIM_BUILD_DIR"

exec > >(tee "$SIM_BUILD_DIR/run.log") 2>&1

cd "$REPO_ROOT/tb/cocotb/reg_file"

for rf_seed in 1 42 2026; do
    RF_SEED="$rf_seed" make sim
done
