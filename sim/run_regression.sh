#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

SIM_BUILD_DIR="$SCRIPT_DIR/build/regression"
mkdir -p "$SIM_BUILD_DIR"

exec > >(tee "$SIM_BUILD_DIR/run.log") 2>&1

tests=(
  "run_control_unit.sh"
  "run_imm_ext.sh"
  "run_alu_op.sh"
  "run_pc_target_gen.sh"
  "run_reg_file.sh"
  "run_reg_file_cocotb.sh"
  "run_reg_file_uvm.sh"
  "run_data_mem.sh"
  "run_hazard_unit.sh"
  "run_basic_smoke.sh"
  "run_smoke_branch.sh"
  "run_smoke_hazard.sh"
  "run_smoke_alu.sh"
  "run_smoke_csr_trap.sh"
  "run_smoke_illegal_trap.sh"
  "run_smoke_unsupported_csr_trap.sh"
  "run_smoke_sync_exception_timer_priority.sh"
  "run_smoke_instr_misaligned_trap.sh"
  "run_smoke_load_misaligned_trap.sh"
  "run_smoke_store_misaligned_trap.sh"
  "run_smoke_timer_interrupt.sh"
  "run_smoke_mmio_readback.sh"
  "run_smoke_mtime_read.sh"
)

echo "Running regression tests..."

for test in "${tests[@]}"; do
    echo "====================================="
    echo "Running $test"
    echo "====================================="
    bash "$SCRIPT_DIR/$test"

    echo "$test PASSED"
done

echo "All regression tests passed!"
