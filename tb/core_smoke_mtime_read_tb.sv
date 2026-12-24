`timescale 1ns/1ps

module core_smoke_mtime_read_tb
    import core_types_pkg::*;
    import soc_addr_map_pkg::*;
();

    logic clk;
    logic reset;
    logic [15:0] led;

    top #(
        .IMEM_INIT_FILE("programs/hex/smoke_mtime_read.hex")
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
            $dumpvars(0, core_smoke_mtime_read_tb);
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

    int unsigned reads;
    logic [63:0] normal_sample, retry_sample;
    wire read_accepted = dut.dmem_req_valid && dut.dmem_req_ready && !dut.dmem_req_write;

    // Three High-Low-High attempts: normal, torn, retry.
    always @(posedge clk) begin
        if (reset) begin
            reads <= 0;
        end
        else if (read_accepted) begin
            case (reads)
                0, 2, 3: begin
                    check_word("high address", dut.dmem_req_addr, MTIME_HIGH_ADDR);
                    check_word("high before carry", dut.mtime[63:32], 0);
                end
                1: begin
                    check_word("normal low address", dut.dmem_req_addr, MTIME_LOW_ADDR);
                    normal_sample <= dut.mtime;
                end
                4: begin
                    check_word("torn low address", dut.dmem_req_addr, MTIME_LOW_ADDR);
                    check_word("low before carry", dut.mtime[31:0], 32'hffff_fffe);
                end
                5, 6, 8: begin
                    check_word("high address", dut.dmem_req_addr, MTIME_HIGH_ADDR);
                    check_word("high after carry", dut.mtime[63:32], 1);
                end
                7: begin
                    check_word("retry low address", dut.dmem_req_addr, MTIME_LOW_ADDR);
                    retry_sample <= dut.mtime;
                end
                default: $fatal(1, "Unexpected read after retry");
            endcase
            reads <= reads + 1;
        end
    end

    initial begin : test_sequence
        wait (!reset);
        // Leave two ticks for the timer to carry before the next high read.
        do @(negedge clk); while (!(reads == 4 && read_accepted));
        // Seed the timer between edges, outside its always_ff reset path.
        force dut.machine_timer1.mtime = 64'h0000_0000_ffff_fffe;
        #1;
        release dut.machine_timer1.mtime;

        wait (dut.core_processor.id_stage1.reg_file1.regs[31] != '0);
        #1;
        check_word("completion code", dut.core_processor.id_stage1.reg_file1.regs[31], PASS_VALUE);
        check_word("accepted reads", reads, 9);
        check_word("normal low", dut.core_processor.id_stage1.reg_file1.regs[8], normal_sample[31:0]);
        check_word("normal high", dut.core_processor.id_stage1.reg_file1.regs[9], normal_sample[63:32]);
        check_word("retry low", dut.core_processor.id_stage1.reg_file1.regs[10], retry_sample[31:0]);
        check_word("retry high", dut.core_processor.id_stage1.reg_file1.regs[11], retry_sample[63:32]);

        $display("SMOKE PASS: mtime normal=%016h retry=%016h reads=%0d", normal_sample, retry_sample, reads);
        $finish;
    end

    initial begin : timeout_guard
        repeat (TIMEOUT_CYCLES) @(posedge clk);
        $fatal(1, "SMOKE MTIME READ TB TIMEOUT");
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
