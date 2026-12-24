`timescale 1ns/1ps

module core_smoke_mmio_readback_tb
    import core_types_pkg::*;
    import soc_addr_map_pkg::*;
();

    logic clk;
    logic reset;
    logic [15:0] led;

    top #(
        .IMEM_INIT_FILE("programs/hex/smoke_mmio_readback.hex")
    ) dut (
        .clk(clk),
        .reset(reset),
        .led(led)
    );

    localparam int CLK_PERIOD_NS = 10;
    localparam int TIMEOUT_CYCLES = 160;
    localparam logic [WORD_WIDTH - 1:0] PASS_VALUE = 32'd1;

`ifdef TRACE_VCD
    // The runner supplies an absolute path only when TRACE=1.
    initial begin : waveform_dump
        string trace_file;
        if ($value$plusargs("trace=%s", trace_file)) begin
            $dumpfile(trace_file);
            $dumpvars(0, core_smoke_mmio_readback_tb);
        end
    end
`endif

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD_NS / 2) clk = ~clk;
    end

    initial begin
        reset = 1'b1;
        repeat (3) @(negedge clk);
        reset = 1'b0;
    end

    logic [31:0] expected_low, expected_high;
    int unsigned low_reads, high_reads;

    // Sample before the timer increments on the accepting edge.
    always @(posedge clk) begin
        if (reset) begin
            low_reads <= 0;
            high_reads <= 0;
        end
        else if (dut.dmem_req_valid && dut.dmem_req_ready && !dut.dmem_req_write) begin
            if (dut.dmem_req_addr == MTIME_LOW_ADDR) begin
                expected_low <= dut.mtime[31:0];
                low_reads <= low_reads + 1;
            end
            if (dut.dmem_req_addr == MTIME_HIGH_ADDR) begin
                expected_high <= dut.mtime[63:32];
                high_reads <= high_reads + 1;
            end
        end
    end

    initial begin : test_sequence
        wait (!reset);
        @(negedge clk);
        // Seed the timer between edges, outside its always_ff reset path.
        force dut.machine_timer1.mtime = 64'h9876_5432_0000_1000;
        #1;
        release dut.machine_timer1.mtime;

        wait (dut.core_processor.id_stage1.reg_file1.regs[31] != '0);
        #1;
        check_word("completion code", dut.core_processor.id_stage1.reg_file1.regs[31], PASS_VALUE);
        check_word("RAM before LED store", dut.core_processor.id_stage1.reg_file1.regs[10], 32'h7654_3210);
        check_word("LED pins", {16'b0, led}, 32'h0000_abcd);
        check_word("LED read", dut.core_processor.id_stage1.reg_file1.regs[11], 32'h0000_abcd);
        check_word("RAM after LED store", dut.core_processor.id_stage1.reg_file1.regs[12], 32'h7654_3210);
        check_word("LED after RAM read", dut.core_processor.id_stage1.reg_file1.regs[13], 32'h0000_abcd);
        check_word("low reads", low_reads, 1);
        check_word("high reads", high_reads, 1);
        check_word("timer seed high", expected_high, 32'h9876_5432);
        check_word("mtime low", dut.core_processor.id_stage1.reg_file1.regs[14], expected_low);
        check_word("mtime high", dut.core_processor.id_stage1.reg_file1.regs[15], expected_high);

        $display("SMOKE PASS: RAM, LED, RAM, LED, mtime low=%08h high=%08h", expected_low, expected_high);
        $finish;
    end

    initial begin : timeout_guard
        repeat (TIMEOUT_CYCLES) @(posedge clk);
        $fatal(1, "SMOKE MMIO READBACK TB TIMEOUT");
    end

    task automatic check_word(
        input string name,
        input logic [WORD_WIDTH - 1:0] actual,
        input logic [WORD_WIDTH - 1:0] expected
    );
        if (actual !== expected) begin
            $fatal(1, "SMOKE FAIL: %s expected 0x%08h, got 0x%08h",
                   name, expected, actual);
        end
    endtask

endmodule
