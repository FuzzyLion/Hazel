`include "uvm_macros.svh"

package regfile_test_pkg;
    import uvm_pkg::*;
    import regfile_sequence_pkg::regfile_smoke_sequence;
    import regfile_agent_pkg::regfile_agent;

    class regfile_smoke_test extends uvm_test;
        `uvm_component_utils(regfile_smoke_test)

        regfile_agent agent;

        function new(string name = "regfile_smoke_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        virtual function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            agent = regfile_agent::type_id::create("agent", this);
        endfunction

        virtual task run_phase(uvm_phase phase);
            regfile_smoke_sequence seq = regfile_smoke_sequence::type_id::create("seq");

            phase.raise_objection(this);
            seq.start(agent.sqr);
            #2ns;  // Allow the monitor to finish its final sample
            phase.drop_objection(this);
        endtask
    endclass
endpackage : regfile_test_pkg
