`include "uvm_macros.svh"

package regfile_monitor_pkg;
    import uvm_pkg::*;
    import regfile_pkg::regfile_item;

    class regfile_monitor extends uvm_monitor;
        `uvm_component_utils(regfile_monitor)

        virtual regfile_if vif;
        uvm_analysis_port #(regfile_item) ap;

        function new(string name = "regfile_monitor", uvm_component parent);
            super.new(name, parent);
        endfunction //new()

        virtual function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            ap = new("ap", this);

            if (!uvm_config_db#(virtual regfile_if)::get(this, "", "vif", vif)) begin
                // Bind this virtual interface handle to the shared physical interface in tb_top
                `uvm_fatal("NOVIF", "regfile_monitor could not get vif from uvm_config_db")
            end
        endfunction

        virtual task automatic run_phase(uvm_phase phase);
            regfile_item item;
            vif.mon_sample_count = '0;

            forever begin
                item = regfile_item::type_id::create("item");

                @(negedge vif.clk);
                #1ns;

                // Use blocking assignments so all sampled fields are updated before ap.write(item)
                item.clk_edge = 1'b0;
                item.reset = vif.reset;
                item.we = vif.we;
                item.rd = vif.rd;
                item.wdata = vif.wdata;
                item.rs1 = vif.rs1;
                item.rs2 = vif.rs2;
                item.rs1_val = vif.rs1_val;
                item.rs2_val = vif.rs2_val;

                // The following lines are for the degugging
                vif.mon_rs1_sample = vif.rs1_val;
                vif.mon_rs2_sample = vif.rs2_val;
                vif.mon_sample_count = vif.mon_sample_count + 1;

                item.print();
                ap.write(item);

                /*
                Wait another rising edge to qualify the meaning of the function 
                on_rising_edge() which has been used in the scoreboard write()
                */
                item = regfile_item::type_id::create("item");
                
                @(posedge vif.clk);
                #1ns;

                item.clk_edge = 1'b1;
                item.reset = vif.reset;
                item.we = vif.we;
                item.rd = vif.rd;
                item.wdata = vif.wdata;
                item.rs1 = vif.rs1;
                item.rs2 = vif.rs2;
                item.rs1_val = vif.rs1_val;
                item.rs2_val = vif.rs2_val;

                // The following lines are for the degugging
                vif.mon_rs1_sample = vif.rs1_val;
                vif.mon_rs2_sample = vif.rs2_val;
                vif.mon_sample_count = vif.mon_sample_count + 1;


                item.print();
                ap.write(item); // Scoreboard will run when the system is running this command
                
            end
        endtask //automatic

    endclass //regfile_monitor
endpackage : regfile_monitor_pkg
