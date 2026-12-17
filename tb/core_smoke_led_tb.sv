`timescale 1ns/1ps

module core_smoke_led_tb;
    localparam int CLK_PERIOD_NS = 10;
    localparam int TIMEOUT_CYCLES = 150_000_000;

    logic clk;
    logic reset;
    logic [15:0] led;

    top #(
        .IMEM_INIT_FILE("programs/hex/smoke_led.hex")
    ) dut (
        .clk(clk),
        .reset(reset),
        .led(led)
    );

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD_NS / 2) clk = ~clk;
    end

    initial begin
        logic [15:0] previous;
        logic [15:0] expected;
        int changes;

        reset = 1'b1;
        repeat (3) @(negedge clk);
        if (led !== 16'h0000)
            $fatal(1, "LED reset failed: %h", led);

        previous = led;
        expected = 16'h5555; // The first XOR in smoke_led.s inverts 0xAAAA.
        changes = 0;
        reset = 1'b0;

        // Sample after the rising-edge register updates.
        for (int cycle = 1; cycle <= TIMEOUT_CYCLES; cycle++) begin
            @(negedge clk);
            if (led !== previous) begin
                $display("cycle %0d  led = 0x%04h  %016b", cycle, led, led);
                $fflush(); // Force to print the msg out
                if (led !== expected)
                    $fatal(1, "Expected LED pattern 0x%04h", expected);

                previous = led;
                expected = ~expected;
                changes++;
                if (changes == 3)
                    // For smoke test we only test 3 times here
                    break;
            end
        end
        if (changes != 3)
            $fatal(1, "LED timeout after %0d changes", changes);
        else begin
            $display("SMOKE PASS: LED patterns alternated and repeated");
            $finish;
        end
    end
endmodule
