`include "uvm_macros.svh"

package regfile_coverage_pkg;
    import uvm_pkg::*;
    import regfile_pkg::regfile_item;

    class regfile_coverage extends uvm_subscriber #(regfile_item);
        `uvm_component_utils(regfile_coverage)

        covergroup bypass_cg with function sample(bit hit_rs1, bit hit_rs2);

            cp_ports: coverpoint {hit_rs1, hit_rs2} {
                bins neither = {2'b00};
                bins rs1_only = {2'b10};
                bins rs2_only = {2'b01};
                bins both = {2'b11};
            }

        endgroup

        function new(string name = "regfile_coverage", uvm_component parent);
            super.new(name, parent);
            bypass_cg = new();
        endfunction //new()

        // Argument name must match the base(parent) class: t
        // This is different with python...
        virtual function void write(regfile_item t);

            if (!t.clk_edge && !t.reset && t.we && t.rd != 0) begin
                bypass_cg.sample(
                    t.rs1 == t.rd,
                    t.rs2 == t.rd
                );
            end

        endfunction

        virtual function void report_phase(uvm_phase phase);
            super.report_phase(phase);

            $display("Bypass functional coverage = %0.2f%%",
                    bypass_cg.get_inst_coverage());
        endfunction

    endclass //regfile_coverage

endpackage : regfile_coverage_pkg
