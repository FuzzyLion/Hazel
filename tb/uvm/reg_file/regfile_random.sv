package regfile_random_pkg;
    class regfile_random;

        rand bit we;
        rand logic [4:0] rd, rd_without_x0, rs1, rs2, bias;
        rand logic [31:0] wdata; 
        rand int mode;

        constraint c_valid {
            rd_without_x0 != 5'd0;
            mode inside {[0:3]};
            bias inside {[5'd1:5'd10]};
        }

    endclass //regfile_random
    
endpackage : regfile_random_pkg
