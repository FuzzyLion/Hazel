module instr_mem
    import core_types_pkg::*;
#(
    parameter string INIT_FILE = "" 
    // Transfer a file, "" means it is an empty string at first,
    // you can add .hex file into the mem when you're using instance
)(
    input logic clk,

    input logic [WORD_WIDTH - 1:0] imem_addr,
    input logic imem_en,

    output logic [WORD_WIDTH - 1:0] imem_rdata,
    output logic imem_error
);

    logic [WORD_WIDTH - 1:0] mem_instr [0:MEM_WORDS - 1];

    initial begin
        for (int i = 0; i < MEM_WORDS; i++) begin
            mem_instr[i] = '0;
        end

        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem_instr);
            /*
            Read file in hexademical form
            $readmemh("file_name.hex", memory_array, 0, 255);
            */
        end
    end

    /*
    ISA view:
    In RV32, pc_F is a 32-bit byte address. Normal RV32I instructions are
    32 bits wide, so each instruction occupies 4 consecutive bytes.

    This Verilog model:
    mem_instr is organized as a word array. Each entry already stores one
    complete 32-bit instruction, so the byte address must be divided by 4
    before it can be used as an array index.

    Example:
    pc_F = 0x00000000 -> word_idx = 0 -> mem_instr[0]
    pc_F = 0x00000004 -> word_idx = 1 -> mem_instr[1]
    pc_F = 0x00000008 -> word_idx = 2 -> mem_instr[2]

    For MEM_WORDS = 256, MEM_ADDR_WIDTH = 8, so word_idx uses pc_F[9:2].
    The low bits pc_F[1:0] are the byte offset inside a 32-bit instruction
    word. In this first RV32I-only instruction memory, valid fetch addresses
    should have pc_F[1:0] == 2'b00. A later exception path can use those bits
    to detect a misaligned instruction fetch.
    */

    always_ff @( posedge clk ) begin : synchronous_read
        if (imem_en) begin

            imem_rdata <= mem_instr[imem_addr[MEM_ADDR_WIDTH + 1:2]]; // Instr_F
            imem_error <= |imem_addr[31:MEM_ADDR_WIDTH + 2];
        
        end
    end

endmodule
