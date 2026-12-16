`timescale 1ns/1ps

module data_mem_tb
    import core_types_pkg::*;
();
    
    logic clk;

    logic data_mem_write;

    logic [WORD_WIDTH - 1:0] dmem_req_addr;
    logic [WORD_WIDTH - 1:0] dmem_req_wdata;
    logic [3:0] dmem_req_wstrb;

    logic [WORD_WIDTH - 1:0] dmem_rsp_rdata;

    data_mem dut (
        .clk(clk),
        .data_mem_write(data_mem_write),
        .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata),
        .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_rsp_rdata(dmem_rsp_rdata)
    );

    localparam int CLK_PERIOD_NS = 10;
    localparam int TIMEOUT_CYCLES = 80;

`ifdef TRACE_VCD
    // The runner supplies an absolute path only when TRACE=1.
    initial begin : waveform_dump
        string trace_file;
        if ($value$plusargs("trace=%s", trace_file)) begin
            $dumpfile(trace_file);
            $dumpvars(0, data_mem_tb);
        end
    end
`endif

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD_NS / 2) clk = ~clk;
    end

    initial begin : test_sequence
        test_mem_default();
        test_mem_synchronous_write();
        test_mem_synchronous_read();
        test_mem_write_disabled();
        test_low_address_bits_ignored();
        test_byte_lane_write();
        test_word_idx();

        $display("DATA MEM PASS: tb completed");
        $finish;
    end

    initial begin : timeout_guard
        repeat (TIMEOUT_CYCLES) @(posedge clk);

        $fatal(1, "DATA MEM TB TIMEOUT");
    end

    task automatic apply_data_mem_default();
        data_mem_write = 1'b0;
        dmem_req_addr = 32'h0000_0000;
        dmem_req_wdata = 32'b0;
        dmem_req_wstrb = 4'b0000;
    endtask

    task automatic check_read(
        input string name,
        input logic [WORD_WIDTH - 1:0] addr,
        input logic [WORD_WIDTH - 1:0] expected
    );
        @(negedge clk);
        data_mem_write = 1'b0;
        dmem_req_addr = addr;
        @(posedge clk);
        #1;
        check_mem_data(name, expected, dmem_rsp_rdata);
    endtask

    task automatic write_word(
        input logic [WORD_WIDTH - 1:0] addr,
        input logic [WORD_WIDTH - 1:0] value,
        input logic [3:0] lanes = 4'b1111
    );
        @(negedge clk);
        data_mem_write = 1'b1;
        dmem_req_addr = addr;
        dmem_req_wdata = value;
        dmem_req_wstrb = lanes;
        @(posedge clk);
        #1;
        data_mem_write = 1'b0;
    endtask

    task automatic test_mem_default();
        apply_data_mem_default();
        check_read("mem default", 32'h0, 32'd0);
        check_read("mem default with addr 0x10", 32'h10, 32'd0);
        check_read("mem default with addr 0x3fc", 32'h3fc, 32'd0);
    endtask

    task automatic test_mem_synchronous_write();
        check_read("before write", 32'h10, 32'd0);
        write_word(32'h10, 32'd5);
        check_read("synchronous write completed", 32'h10, 32'd5);
    endtask

    task automatic test_mem_synchronous_read();
        check_read("first address", 32'h0, 32'd0);
        @(negedge clk);
        dmem_req_addr = 32'h10;
        #1;
        check_mem_data("read holds until rising edge", 32'd0, dmem_rsp_rdata);
        @(posedge clk);
        #1;
        check_mem_data("read updates after rising edge", 32'd5, dmem_rsp_rdata);
    endtask

    task automatic test_mem_write_disabled();
        write_word(32'h20, 32'd55);
        check_read("before disabled write", 32'h20, 32'd55);
        dmem_req_wdata = 32'd100;
        check_read("disabled write", 32'h20, 32'd55);
        check_read("disabled write preserves memory", 32'h20, 32'd55);
    endtask

    task automatic test_low_address_bits_ignored();
        check_read("before aligned write", 32'h30, 32'd0);
        write_word(32'h30, 32'd10);
        check_read("aligned address read", 32'h30, 32'd10);
        check_read("byte offset 1 aliases same word", 32'h31, 32'd10);
        check_read("byte offset 2 aliases same word", 32'h32, 32'd10);
        check_read("byte offset 3 aliases same word", 32'h33, 32'd10);
    endtask

    task automatic test_byte_lane_write();
        write_word(32'h38, 32'h1122_3344);
        write_word(32'h38, 32'h0000_AA00, 4'b0010);
        check_read("byte lane write preserves other lanes", 32'h38, 32'h1122_AA44);
    endtask

    task automatic test_word_idx();
        write_word(32'h40, 32'd20);
        write_word(32'h44, 32'd30);
        check_read("second adjacent word", 32'h44, 32'd30);
        check_read("first adjacent word remains unchanged", 32'h40, 32'd20);
        check_read("second adjacent word remains unchanged", 32'h44, 32'd30);
    endtask

    task automatic check_mem_data(
        input string name,
        input logic [WORD_WIDTH - 1:0] expected_mem_value,
        input logic [WORD_WIDTH - 1:0] real_mem_value
    );
        if (expected_mem_value !== real_mem_value) begin
            $fatal(1, "%s: memory data expected 0x%08h, got 0x%08h",
                   name, expected_mem_value, real_mem_value);
        end
    endtask 

endmodule
