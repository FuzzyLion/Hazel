module data_mem
    import core_types_pkg::*;
#(
    parameter string INIT_FILE = ""
)(
    input logic clk,
    /* 
    DO NOT CREATE THE DECLARATION LIKE THIS:
    input logic reset,

    CPU reset does not clear data memory!
    Initialization is handled separately to preserve RAM inference!
    */

    input logic data_mem_write,

    input logic [WORD_WIDTH - 1:0] dmem_req_addr,
    input logic [WORD_WIDTH - 1:0] dmem_req_wdata,

    input logic [3:0] dmem_req_wstrb,

    output logic [WORD_WIDTH - 1:0] dmem_rsp_rdata
    // 8 bits word index into data memory
    // output logic [MEM_ADDR_WIDTH - 1:0] word_idx
);

    /* 
    Regs are always 32 bits large in RV32, so it will have 2^32 kinds of byte address.
    
    Relationship:
    byte address 0..3       -> mem[0]
    byte address 4..7       -> mem[1]
    ...
    byte address 1020..1023 -> mem[255]
    */
    logic [WORD_WIDTH - 1:0] mem [0:MEM_WORDS - 1]; // 256 entries, each entry stores one 32-bit word
    logic [MEM_ADDR_WIDTH - 1:0] word_idx;

    initial begin
        /*
        Synthesis semantics of initial depend on the target platform: 
        Used for register/RAM power-up initialization in FPGAs, 
        but typically unsupported in ASICs.
        */
        for (int i = 0; i < MEM_WORDS; i++) begin
            mem[i] = '0;
        end

        // Used for LB/LH/LW/LBU/LHU instructions
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end
    end

    /* 
    ISA view:
    RISC-V memory is byte-addressed. For lw/sw, alu_result_M is the byte address,
    and the access starts at that byte address and covers 4 consecutive bytes.

    This Verilog model:
    mem is organized as 32-bit words. Each mem entry already contains 4 bytes,
    so the byte address must be divided by 4 to become a word-array index.

    For MEM_WORDS = 256, MEM_ADDR_WIDTH = 8, so word_idx uses alu_result_M[9:2].
    */

    assign word_idx = dmem_req_addr[MEM_ADDR_WIDTH + 1:2]; 
    // Combinational read from the selected memory word

    always_ff @(posedge clk) begin
        dmem_rsp_rdata <= mem[word_idx];
    end

    always @(posedge clk) begin // Synchronous write
    // always_ff stipulate the inner variables can only be write in this section
    
        if (data_mem_write) begin
            
            // When the specific byte lanes are enable, update the pointed bytes
            if (dmem_req_wstrb[0]) begin
                mem[word_idx][7:0] <= dmem_req_wdata[7:0];
            end
            if (dmem_req_wstrb[1]) begin
                mem[word_idx][15:8] <= dmem_req_wdata[15:8];
            end
            if (dmem_req_wstrb[2]) begin
                mem[word_idx][23:16] <= dmem_req_wdata[23:16];
            end
            if (dmem_req_wstrb[3]) begin
                mem[word_idx][31:24] <= dmem_req_wdata[31:24];
            end

        end
    end
    
endmodule
