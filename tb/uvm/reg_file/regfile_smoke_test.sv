`include "uvm_macros.svh"

package regfile_test_pkg;
    import uvm_pkg::*;
    import regfile_sequence_pkg::regfile_smoke_sequence;
    import regfile_agent_pkg::regfile_agent;
    import regfile_scoreboard_pkg::regfile_scoreboard;
    import regfile_coverage_pkg::regfile_coverage;

    class regfile_smoke_test extends uvm_test;
        `uvm_component_utils(regfile_smoke_test)

        regfile_agent agent;
        regfile_scoreboard sb;
        regfile_coverage cov;

        function new(string name = "regfile_smoke_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        virtual function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            // 'this' means the new declaration component belongs to which parent compments
            cov = regfile_coverage::type_id::create("cov", this);
            agent = regfile_agent::type_id::create("agent", this);
            sb = regfile_scoreboard::type_id::create("sb", this);
        endfunction

        virtual function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);

            agent.mon.ap.connect(cov.analysis_export);
            // Monitor -> sb.analysis_imp -> Automaticly calls sb.write(item)
            agent.mon.ap.connect(sb.analysis_imp);
        endfunction

        virtual task run_phase(uvm_phase phase);
            regfile_smoke_sequence seq = regfile_smoke_sequence::type_id::create("seq");

            phase.raise_objection(this);
            seq.start(agent.sqr);
            #3ns;  // Allow the monitor to finish its final sample
            phase.drop_objection(this);
        endtask
    endclass
endpackage : regfile_test_pkg
