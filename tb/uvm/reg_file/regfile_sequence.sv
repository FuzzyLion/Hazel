`include "uvm_macros.svh"

package regfile_sequence_pkg;
    import uvm_pkg::*;
    import regfile_pkg::regfile_item;
    import core_types_pkg::ADDR_WIDTH;
    import core_types_pkg::WORD_WIDTH;
    import regfile_random_pkg::regfile_random;

    class regfile_smoke_sequence extends uvm_sequence #(regfile_item);
        `uvm_object_utils(regfile_smoke_sequence)

        int unsigned idx;
        int unsigned round;
        int mode_count[4] = '{0, 0, 0, 0};

        regfile_random pkt = new();

        function new(string name = "regfile_smoke_sequence");
            super.new(name);
        endfunction //new()

        virtual task automatic assign_seq(
            logic reset, logic we,
            logic [ADDR_WIDTH - 1:0] rd,
            logic [WORD_WIDTH - 1:0] wdata,
            logic [ADDR_WIDTH - 1:0] rs1,
            logic [ADDR_WIDTH - 1:0] rs2
        );
            req = regfile_item::type_id::create("req");

            start_item(req);
            req.reset = reset;
            req.we = we;
            req.rd = rd;
            req.wdata = wdata;
            req.rs1 = rs1;
            req.rs2 = rs2;
            finish_item(req);

        endtask //automatic

        virtual task automatic body();
            // Initial test for every regs
            assign_seq(1'b1, 1'b0, 5'd0, 32'd0, 5'd0, 5'd0);

            for (idx = 1; idx < 32; idx++) begin
                assign_seq(1'b0, 1'b1, ADDR_WIDTH'(idx),
                           32'hA500_0000 | idx, ADDR_WIDTH'(idx), ADDR_WIDTH'(31 - idx));

                assign_seq(1'b0, 1'b0, ADDR_WIDTH'(idx),
                           32'hA500_0000 | idx, ADDR_WIDTH'(idx), ADDR_WIDTH'(31 - idx));
            end

            // Reset function test
            assign_seq(1'b1, 1'b0, 5'd0, 32'd0, 5'd0, 5'd0);

            for (idx = 0; idx < 32; idx++) begin
                assign_seq(1'b0, 1'b0, ADDR_WIDTH'(idx),
                           32'h0, ADDR_WIDTH'(idx), ADDR_WIDTH'(31 - idx));
            end

            // Synchronous Write Check
            assign_seq(1'b0, 1'b1, 5'd7, 32'd100, 5'd7, 5'd0);

            // Bypass Check Port rs1 - we = 1
            assign_seq(1'b0, 1'b1, 5'd7, 32'd200, 5'd7, 5'd0);

            // Bypass Check Port rs1 - we = 0
            assign_seq(1'b0, 1'b0, 5'd7, 32'd0, 5'd7, 5'd0);

            // Bypass Check Port rs2 - we = 1
            assign_seq(1'b0, 1'b1, 5'd7, 32'd300, 5'd0, 5'd7);

            // Bypass Check Port rs2 - we = 0
            assign_seq(1'b0, 1'b0, 5'd7, 32'd0, 5'd0, 5'd7);

            // Bypass Check Double Ports - we = 1
            assign_seq(1'b0, 1'b1, 5'd7, 32'd400, 5'd7, 5'd7);

            // Bypass Check Double Ports - we = 0
            assign_seq(1'b0, 1'b0, 5'd7, 32'd0, 5'd7, 5'd7);

            // Change wdata while disable we - bypass should also disable
            assign_seq(1'b0, 1'b0, 5'd3, 32'd12345, 5'd3, 5'd3);

            assign_seq(1'b0, 1'b0, 5'd0, 32'd0, 5'd3, 5'd3);

            // x0 Priority Check
            assign_seq(1'b0, 1'b1, 5'd0, 32'd50, 5'd0, 5'd0);

            assign_seq(1'b0, 1'b0, 5'd0, 32'd50, 5'd0, 5'd0);

            // Reset Priority Check
            assign_seq(1'b0, 1'b1, 5'd7, 32'd20, 5'd7, 5'd7);

            assign_seq(1'b1, 1'b1, 5'd7, 32'd30, 5'd7, 5'd7);

            assign_seq(1'b0, 1'b0, 5'd7, 32'd30, 5'd7, 5'd7);

            // With Random Inputs - Uniform Random
            for (round = 0; round < 100; round++) begin
                if (pkt.randomize() == 1) begin
                    assign_seq(1'b0, pkt.we, pkt.rd, 
                                pkt.wdata, pkt.rs1, pkt.rs2); 
                end
                else begin
                    $fatal(1, "Random sequence creation failed");
                end
            end

            for (idx = 0; idx < 32; idx++) begin
                assign_seq(1'b0, 1'b0, 5'b0,
                           32'h0 | idx, ADDR_WIDTH'(idx), ADDR_WIDTH'(31 - idx));
            end

            // Biased Random: Read-port Bypass
            regfile_global_pkg::biased_boolean = 1; // clamp

            for (round = 0; round < 100; round++) begin
                if (pkt.randomize() == 1) begin
                    if (pkt.mode == 0) begin
                        mode_count[pkt.mode] += 1;  
                        if (pkt.rs1 == pkt.rd_without_x0) begin
                            pkt.rs1 += pkt.bias;
                        end
                        if (pkt.rs2 == pkt.rd_without_x0) begin
                            pkt.rs2 += pkt.bias;
                        end
                    end
                    else if (pkt.mode == 1) begin
                        pkt.rs1 = pkt.rd_without_x0;
                        mode_count[pkt.mode] += 1;  
                        if (pkt.rs2 == pkt.rd_without_x0) begin
                            pkt.rs2 += pkt.bias;
                        end
                    end
                    else if (pkt.mode == 2) begin
                        pkt.rs2 = pkt.rd_without_x0;
                        mode_count[pkt.mode] += 1;  
                        if (pkt.rs1 == pkt.rd_without_x0) begin
                            pkt.rs1 += pkt.bias;
                        end
                    end
                    else if (pkt.mode == 3) begin
                        pkt.rs1 = pkt.rd_without_x0;
                        pkt.rs2 = pkt.rd_without_x0;
                        mode_count[pkt.mode] += 1;
                    end

                    assign_seq(1'b0, 1'b1, 
                            pkt.rd_without_x0, pkt.wdata, pkt.rs1, pkt.rs2);
                    // rs1 & rs2 will be automatically cutted off here, do not need any protections
                end
                else begin
                    $fatal(1, "Random sequence creation failed");
                end
            end

            regfile_global_pkg::biased_boolean = 0;

            for (idx = 0; idx < 32; idx++) begin
                assign_seq(1'b0, 1'b0, 5'b0,
                           32'h0 | idx, ADDR_WIDTH'(idx), ADDR_WIDTH'(31 - idx));
            end

            $display("Two ports miss: %d\n", mode_count[0]);
            $display("Only rs1 hits: %d\n", mode_count[1]);
            $display("Only rs2 hits: %d\n", mode_count[2]);
            $display("Two ports hit: %d", mode_count[3]);

        endtask //automatic

    endclass
endpackage : regfile_sequence_pkg
