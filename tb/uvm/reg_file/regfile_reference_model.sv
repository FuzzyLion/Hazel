package regfile_reference_model_pkg;
    import core_types_pkg::WORD_WIDTH;
    import core_types_pkg::ADDR_WIDTH;

    class regfile_reference_model;
        logic [WORD_WIDTH - 1 :0] regs [31:0];

        function void on_rising_edge(
            logic clk_edge, logic reset, logic we, 
            logic [ADDR_WIDTH - 1:0] rd, 
            logic [WORD_WIDTH - 1:0] wdata
            );

            if (clk_edge) begin
                if (reset) begin
                    for (int idx = 0; idx < 32; idx++) begin
                        regs[idx] = '0;
                    end
                end
                else begin
                    if (we && (rd != 5'b0)) begin
                        regs[rd] = wdata;
                    end
                end
            end
        endfunction

        // Default return type is 1-bit logic
        function logic [WORD_WIDTH - 1:0] read( 
            logic [ADDR_WIDTH - 1:0] rs, 
            logic [ADDR_WIDTH - 1:0] rd, 
            logic [WORD_WIDTH - 1:0] wdata,
            logic we
            );

            logic [WORD_WIDTH - 1:0] rs_val;

            if (rs == '0) begin
                rs_val = '0;
            end
            else if (we && (rs == rd)) begin
                rs_val = wdata;
            end
            else rs_val = regs[rs];

            return rs_val;
        endfunction

    endclass 
endpackage : regfile_reference_model_pkg
