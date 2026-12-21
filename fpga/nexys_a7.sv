module nexys_a7 
#(
    parameter string IMEM_INIT_FILE = ""
) (
    input logic clk,
    input logic reset_n,
    output logic [15:0] led
);

    logic clk_mmcm;
    logic clk_feedback;
    logic mmcm_locked;
    logic clk_global;

    logic reset_req;

    logic reset;
    (* ASYNC_REG = "TRUE" *)
    logic [1:0] reset_sync = 2'b11;

    assign reset = !reset_n;
    assign reset_req = reset || !mmcm_locked;

    // 2FF Synchronizer - reduce the possibility of the metastability
    always_ff @(posedge clk_global)
        // We hope the synchronizer capture every signal (including reset or release) from the system 
        // Synchronize both reset assertion and release
        reset_sync <= {reset_sync[0], reset_req};

    // Mixed-Mode Clock Manager
    // FVCO = Fin x (M/D); Fout = FVCO/O
    MMCME2_BASE #(
        .CLKIN1_PERIOD(10.0), // Input clk
        .DIVCLK_DIVIDE(1), // D - Input frequency division factor
        .CLKFBOUT_MULT_F(10.0), // M - Feedback frequency multiplication factor
        .CLKOUT0_DIVIDE_F(20.0) // O - Output frequency division factor
    ) MMCME2_BASE1 (
        .CLKIN1(clk),
        .CLKOUT0(clk_mmcm),
        .CLKFBIN(clk_feedback),
        .CLKFBOUT(clk_feedback),
        .LOCKED(mmcm_locked),
        .RST(reset),
        .PWRDWN(1'b0)
    );

    // Global Clock Buffer
    BUFG bufg1 (
        .I(clk_mmcm),
        .O(clk_global)
    );

    top #(
        .IMEM_INIT_FILE(IMEM_INIT_FILE)
    ) soc (
        .clk(clk_global),
        .reset(reset_sync[1]),
        .led(led)
    );
endmodule
