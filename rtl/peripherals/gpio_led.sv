module gpio_led
    import core_types_pkg::*;
(
    input logic clk,
    input logic reset,

    input logic led_we,
    input logic [WORD_WIDTH - 1:0] led_wdata,

    output logic [15:0] led
);

    always_ff @(posedge clk) begin
        if (reset) begin
            led <= '0;
        end
        else if (led_we) begin
            led <= led_wdata[15:0];
        end
    end
    
endmodule
