`include "uvm_macros.svh"

package regfile_sequence_pkg;
    import uvm_pkg::*;
    import regfile_pkg::regfile_item;
    import core_types_pkg::ADDR_WIDTH;

    class regfile_smoke_sequence extends uvm_sequence #(regfile_item);
        `uvm_object_utils(regfile_smoke_sequence)

        int unsigned idx;
//        int unsigned round;
//        regfile_item item;

        function new(string name = "regfile_smoke_sequence");
            super.new(name);
        endfunction //new()

        virtual task automatic body();
            // Initial test for every regs
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b1;
            req.we = 1'b0;
            req.rd = 5'd0;
            req.wdata = 32'd0;
            req.rs1 = 5'd0;
            req.rs2 = 5'd0;
            finish_item(req);

            for (idx = 1; idx < 32; idx++) begin
                req = regfile_item::type_id::create("req");
                start_item(req);
                req.reset = 1'b0;
                req.we = 1'b1;
                req.rd = ADDR_WIDTH'(idx);
                req.wdata = 32'hA500_0000 | idx;
                req.rs1 = ADDR_WIDTH'(idx);
                req.rs2 = ADDR_WIDTH'(31 - idx);
                finish_item(req);

                req = regfile_item::type_id::create("req");
                start_item(req);
                req.reset = 1'b0;
                req.we = 1'b0;
                req.rd = ADDR_WIDTH'(idx);
                req.wdata = 32'hA500_0000 | idx;
                req.rs1 = ADDR_WIDTH'(idx);
                req.rs2 = ADDR_WIDTH'(31 - idx);
                finish_item(req);
            end

            // Reset function test
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b1;
            req.we = 1'b0;
            req.rd = 5'd0;
            req.wdata = 32'd0;
            req.rs1 = 5'd0;
            req.rs2 = 5'd0;
            finish_item(req);

            for (idx = 0; idx < 32; idx++) begin
                req = regfile_item::type_id::create("req");
                start_item(req);
                req.reset = 1'b0;
                req.we = 1'b0;
                req.rd = ADDR_WIDTH'(idx);
                req.wdata = 32'h0;
                req.rs1 = ADDR_WIDTH'(idx);
                req.rs2 = ADDR_WIDTH'(31 - idx);
                finish_item(req);
            end

            // Synchronous Write Check
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b1;
            req.rd = 5'd7;
            req.wdata = 32'd100;
            req.rs1 = 5'd7;
            req.rs2 = 5'd0;
            finish_item(req);

            // Bypass Check Port rs1 - we = 1
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b1;
            req.rd = 5'd7;
            req.wdata = 32'd200;
            req.rs1 = 5'd7;
            req.rs2 = 5'd0;
            finish_item(req);

            // Bypass Check Port rs1 - we = 0
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b0;
            req.rd = 5'd7;
            req.wdata = 32'd0;
            req.rs1 = 5'd7;
            req.rs2 = 5'd0;
            finish_item(req);
            
            // Bypass Check Port rs2 - we = 1
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b1;
            req.rd = 5'd7;
            req.wdata = 32'd300;
            req.rs1 = 5'd0;
            req.rs2 = 5'd7;
            finish_item(req);

            // Bypass Check Port rs2 - we = 0
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b0;
            req.rd = 5'd7;
            req.wdata = 32'd0;
            req.rs1 = 5'd0;
            req.rs2 = 5'd7;
            finish_item(req);

            // Bypass Check Double Ports - we = 1
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b1;
            req.rd = 5'd7;
            req.wdata = 32'd400;
            req.rs1 = 5'd7;
            req.rs2 = 5'd7;
            finish_item(req);

            // Bypass Check Double Ports - we = 0
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b0;
            req.rd = 5'd7;
            req.wdata = 32'd0;
            req.rs1 = 5'd7;
            req.rs2 = 5'd7;
            finish_item(req);

            // Change wdata while disable we - bypass should also disable
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b0;
            req.rd = 5'd3;
            req.wdata = 32'd12345;
            req.rs1 = 5'd3;
            req.rs2 = 5'd3;
            finish_item(req);

            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b0;
            req.rd = 5'd0;
            req.wdata = 32'd0;
            req.rs1 = 5'd3;
            req.rs2 = 5'd3;
            finish_item(req);

            // x0 Priority Check
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b1;
            req.rd = 5'd0;
            req.wdata = 32'd50;
            req.rs1 = 5'd0;
            req.rs2 = 5'd0;
            finish_item(req);

            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b0;
            req.rd = 5'd0;
            req.wdata = 32'd50;
            req.rs1 = 5'd0;
            req.rs2 = 5'd0;
            finish_item(req);

            // Reset Priority Check
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b1;
            req.rd = 5'd7;
            req.wdata = 32'd20;
            req.rs1 = 5'd7;
            req.rs2 = 5'd7;
            finish_item(req);

            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b1;
            req.we = 1'b1;
            req.rd = 5'd7;
            req.wdata = 32'd30;
            req.rs1 = 5'd7;
            req.rs2 = 5'd7;
            finish_item(req);

            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b0;
            req.we = 1'b0;
            req.rd = 5'd7;
            req.wdata = 32'd30;
            req.rs1 = 5'd7;
            req.rs2 = 5'd7;
            finish_item(req);

            // With Random Inputs - Uniform Random
            // to be continue...

        endtask //automatic

    endclass
endpackage : regfile_sequence_pkg
