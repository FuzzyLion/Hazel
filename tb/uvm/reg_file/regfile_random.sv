package regfile_random_pkg;
    class regfile_random;

        rand bit we;
        rand logic [4:0] rd, rd_without_x0, rs1, rs2, bias;
        rand logic [31:0] wdata;
        /*
        mode = 0: rs1 & rs2 are not equal to rd
        mode = 1: rs1 is equal to rd, while rs2 is not equal to rd
        mode = 2: rs1 is not equal to rd, while rs2 is equal to rd
        mode = 3: rs1 & rs2 are both equal to rd
        */ 
        rand int mode;

        constraint c_valid {
            rd_without_x0 != 5'd0;
            mode inside {[0:3]};
            bias inside {[5'd1:5'd10]};
        }

    endclass //regfile_random
    
endpackage : regfile_random_pkg
