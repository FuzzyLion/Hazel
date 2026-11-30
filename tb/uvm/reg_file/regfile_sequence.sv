`include "uvm_macros.svh"

package regfile_sequence_pkg;
    import uvm_pkg::*;
    import regfile_pkg::regfile_item;

    class regfile_smoke_sequence extends uvm_sequence #(regfile_item);
        `uvm_object_utils(regfile_smoke_sequence)

        function new(string name = "regfile_smoke_sequence");
            super.new(name);
        endfunction //new()

        virtual task automatic body();
            req = regfile_item::type_id::create("req");
            start_item(req);
            req.reset = 1'b1;
            req.we = 1'b1;
            req.rd = 5'd7;
            req.wdata = 32'd100;
            req.rs1 = 5'd7;
            req.rs2 = 5'd0;
            finish_item(req);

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

        endtask //automatic

    endclass
endpackage : regfile_sequence_pkg
