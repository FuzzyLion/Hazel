// Editor lint only. Keep these empty interfaces out of simulation and synthesis.
// Declare only the parameters and ports used by fpga/nexys_a7.sv.
/* verilator lint_off UNUSEDPARAM */
/* verilator lint_off UNDRIVEN */
module MMCME2_BASE #(
    parameter real CLKIN1_PERIOD = 0.0,
    parameter int DIVCLK_DIVIDE = 1,
    parameter real CLKFBOUT_MULT_F = 5.0,
    parameter real CLKOUT0_DIVIDE_F = 1.0
) (
    input wire CLKIN1, CLKFBIN, RST, PWRDWN,
    output wire CLKOUT0, CLKFBOUT, LOCKED
);
endmodule

module BUFG (input wire I, output wire O);
endmodule
/* verilator lint_on UNDRIVEN */
/* verilator lint_on UNUSEDPARAM */
