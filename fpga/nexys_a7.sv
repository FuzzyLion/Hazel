module nexys_a7 
#(
    parameter string IMEM_INIT_FILE = ""
) (
    input logic clk,
    input logic reset_n,
    output logic [15:0] led
);
    logic reset;
    (* ASYNC_REG = "TRUE" *) logic [1:0] reset_sync = 2'b11;

    assign reset = !reset_n;

    always_ff @(posedge clk)
        // We hope the synchronizer capture every signal (including reset or release) from the system 
        // Synchronize both reset assertion and release
        reset_sync <= {reset_sync[0], reset};

    top #(
        .IMEM_INIT_FILE(IMEM_INIT_FILE)
    ) soc (
        .clk(clk),
        .reset(reset_sync[1]),
        .led(led)
    );
endmodule
