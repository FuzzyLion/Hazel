`include "uvm_macros.svh"

package regfile_scoreboard_pkg;
    import uvm_pkg::*;
    import core_types_pkg::WORD_WIDTH;
    import regfile_pkg::regfile_item;
    import regfile_reference_model_pkg::regfile_reference_model;

    class regfile_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(regfile_scoreboard)

        // int mode_observe[4] = '{0, 0, 0, 0};

        regfile_reference_model rf;
        // Accecpt data type like regfile_item
        // After received data, regfile_scoreboard provided write()
        uvm_analysis_imp #(regfile_item, regfile_scoreboard) analysis_imp;

        int unsigned round = 0;
        int unsigned mismatch_count = 0;

        function new(string name = "regfile_scoreboard", uvm_component parent);
            super.new(name, parent);
        endfunction

        virtual function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            
            rf = new();
            // Always need parent in creating process for uvm_components_utils
            analysis_imp = new("analysis_imp", this);
        endfunction

        virtual function void write(regfile_item item);
            logic [WORD_WIDTH - 1:0] expected_rs1;
            logic [WORD_WIDTH - 1:0] expected_rs2;

            rf.on_rising_edge(item.clk_edge, item.reset, item.we, item.rd, item.wdata);
            
            expected_rs1 = rf.read(item.rs1, item.rd, item.wdata, item.we);
            expected_rs2 = rf.read(item.rs2, item.rd, item.wdata, item.we);

            // '!==' can also tackle the non-equal problem of X/Z
            if (item.rs1_val !== expected_rs1) begin
                `uvm_error("RS1_MISMATCH",
                $sformatf("rs1=x%0d expected=%0d actual=%0d",
                            item.rs1, expected_rs1, item.rs1_val))

                mismatch_count = mismatch_count + 1;
            end

            if (item.rs2_val !== expected_rs2) begin
                `uvm_error("RS2_MISMATCH",
                $sformatf("rs2=x%0d expected=%0d actual=%0d",
                            item.rs2, expected_rs2, item.rs2_val))

                mismatch_count = mismatch_count + 1;
            end

            // if (regfile_global_pkg::biased_boolean == 1 &&
            //     !item.clk_edge && !item.reset && item.we && item.rd != 0) begin
            //     if (item.rs1 != item.rd && item.rs2 != item.rd) begin
            //         mode_observe[0] += 1;
            //     end
            //     else if (item.rs1 == item.rd && item.rs2 != item.rd) begin
            //         mode_observe[1] += 1;
            //     end
            //     else if (item.rs1 != item.rd && item.rs2 == item.rd) begin
            //         mode_observe[2] += 1;
            //     end
            //     else if (item.rs1 == item.rd && item.rs2 == item.rd) begin
            //         mode_observe[3] += 1;
            //     end
            // end

            round = round + 1;
        endfunction

        virtual function void check_phase(uvm_phase phase);
            /* 
            Override check_phase inherited from uvm_component,
            UVM automatically calls it during the check phase 
            */
            super.check_phase(phase);

            $display("Compared observations=%0d, port checks=%0d",
                    round, 2 * round);

            if (round == 0 || mismatch_count > 0) begin
                $fatal(1, "Scoreboard failed: observations=%0d mismatches=%0d",
                    round, mismatch_count);
            end


            // $display("Monitor observtion two ports miss: %d\n", mode_observe[0]);
            // $display("Monitor observation only rs1 hits: %d\n", mode_observe[1]);
            // $display("Monitor observation only rs2 hits: %d\n", mode_observe[2]);
            // $display("Monitor observation two ports hit: %d", mode_observe[3]);
        endfunction
        
    endclass
endpackage : regfile_scoreboard_pkg
