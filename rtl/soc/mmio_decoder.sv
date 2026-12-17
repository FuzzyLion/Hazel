module mmio_decoder
    import core_types_pkg::*;
    import soc_addr_map_pkg::*;
(
    input logic mem_write_M,

    input logic [WORD_WIDTH - 1:0] dmem_req_addr,
    input logic [WORD_WIDTH - 1:0] store_wdata_M,
    input logic [3:0] store_wstrb_M,

    output logic [WORD_WIDTH - 1:0] mtimecmp_wdata_M,
    output logic [WORD_WIDTH - 1:0] led_wdata_M,

    output logic mtimecmp_high_we,
    output logic mtimecmp_low_we,
    output logic led_we,

    output logic data_mem_write
);

    logic is_mtimecmp_low;
    logic is_mtimecmp_high;
    logic is_led;
    logic ram_hit;

    // Whether is RAM hit
    assign ram_hit = ~|dmem_req_addr[31:MEM_ADDR_WIDTH + 2];

    assign mtimecmp_wdata_M = store_wdata_M;
    assign led_wdata_M = store_wdata_M;

    // Whether it's a mtimecmp_we control
    assign is_mtimecmp_high = (dmem_req_addr == MTIMECMP_HIGH_ADDR);
    assign is_mtimecmp_low = (dmem_req_addr == MTIMECMP_LOW_ADDR);
    assign is_led = (dmem_req_addr == LED_ADDR);

    // mtimecmp_we judgment
    // Restrict only aligned SW can write mtimecmp - (store_wstrb_M = 4'b1111)
    assign mtimecmp_high_we = mem_write_M && is_mtimecmp_high &&
                              (store_wstrb_M == 4'b1111);
    assign mtimecmp_low_we = mem_write_M && is_mtimecmp_low &&
                             (store_wstrb_M == 4'b1111);
    assign led_we = mem_write_M && is_led && (store_wstrb_M == 4'b1111);

    // Whether it's a data memory write
    assign data_mem_write = mem_write_M && ram_hit;
    
endmodule
