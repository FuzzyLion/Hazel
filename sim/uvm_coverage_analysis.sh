#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

SIM_BUILD_DIR="$SCRIPT_DIR/build/reg_file_uvm"
seeds=(1 42 2026)

cd "$REPO_ROOT"

# Find command verilator_coverage, find in hidden path /dev/bull
command -v verilator_coverage >/dev/null
for seed in "${seeds[@]}"; do
  if [[ ! -s "$SIM_BUILD_DIR/coverage_seed${seed}.dat" ]]; then
    printf 'Missing or empty coverage data: %s\nRun bash sim/run_reg_file_uvm.sh first.\n' \
      "$SIM_BUILD_DIR/coverage_seed${seed}.dat" >&2
    exit 1
  fi
done

for seed in "${seeds[@]}"; do
  printf '\n=== seed %s ===\n' "$seed"
  out="$SIM_BUILD_DIR/report_seed${seed}"
  mkdir -p "$out"

  # Keep DUT code coverage; the UVM covergroup is reported separately.
  awk 'NR == 1 || index($0, "\002rtl/core/datapath/reg_file.sv\001")' \
    "$SIM_BUILD_DIR/coverage_seed${seed}.dat" > "$out/reg_file${seed}.dat"

  # No type filter: show every coverage type available in the DUT data.
  verilator_coverage --annotate-min 1 --report summary \
    "$out/reg_file${seed}.dat" | tee "$out/summary.txt"

  for coverage_type in branch expr line toggle; do
    verilator_coverage --filter-type "$coverage_type" \
      --annotate-all --annotate-points --annotate-min 1 \
      --annotate "$out/$coverage_type" "$out/reg_file${seed}.dat" \
      > "$out/${coverage_type}_summary.txt"
    printf '%s report: %s\n' "$coverage_type" "$out/$coverage_type/reg_file.sv"
  done
done

# Use less comand or click the file to read the report
