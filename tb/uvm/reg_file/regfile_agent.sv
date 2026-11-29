`include "uvm_macros.svh"

package regfile_agent_pkg;
    import uvm_pkg::*;
    import regfile_pkg::regfile_item;
    import regfile_driver_pkg::regfile_driver;
    import regfile_monitor_pkg::regfile_monitor;
    
    class regfile_agent extends uvm_agent;
        `uvm_component_utils(regfile_agent)

        uvm_sequencer #(regfile_item) sqr;
        regfile_driver drv;
        regfile_monitor mon;

        function new(string name = "regfile_agent", uvm_component parent);
            super.new(name, parent);
        endfunction //new()

        virtual function void build_phase(uvm_phase phase);
            super.build_phase(phase);

            /*
            uvm_agent: Encapsulates interface components (SQR, DRV, MON) for reuse
            UVM_ACTIVE (default): Instantiates SQR + DRV + MON; drives & monitors (standalone unit test)
            UVM_PASSIVE: Instantiates MON only; observes signals without driving (SoC/CPU integration)
            */
            mon = regfile_monitor::type_id::create("mon", this);
            if (get_is_active() == UVM_ACTIVE) begin
                sqr = uvm_sequencer #(regfile_item)::type_id::create("sqr", this);
                drv = regfile_driver::type_id::create("drv", this);
            end
        endfunction

        virtual function void connect_phase(uvm_phase phase);
            if (get_is_active() == UVM_ACTIVE) begin
                drv.seq_item_port.connect(sqr.seq_item_export);
            end
        endfunction

    endclass //regfile_agent
endpackage : regfile_agent_pkg
