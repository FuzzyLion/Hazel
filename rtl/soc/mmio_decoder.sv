module mmio_decoder
    import core_types_pkg::*;
    import soc_addr_map_pkg::*;
(
    input logic clk,
    input logic reset,

    input logic mem_write_M,
    input logic mem_read_M,

    input logic [15:0] led,
    input logic [63:0] mtime,

    input logic [WORD_WIDTH - 1:0] dmem_req_addr,
    input logic [WORD_WIDTH - 1:0] store_wdata_M,
    input logic [3:0] store_wstrb_M,

    output logic [WORD_WIDTH - 1:0] mtimecmp_wdata_M,
    output logic [WORD_WIDTH - 1:0] led_wdata_M,

    output logic mtimecmp_high_we,
    output logic mtimecmp_low_we,
    output logic led_we,

    output logic [WORD_WIDTH - 1:0] mmio_rdata_ff,
    output logic mmio_read_hit_ff,

    output logic data_mem_write
);

    logic [WORD_WIDTH - 1:0] mmio_rdata;
    logic mmio_read_hit;

    logic is_mtimecmp_low;
    logic is_mtimecmp_high;
    logic is_mtime_low;
    logic is_mtime_high;
    logic is_led;
    logic ram_hit;

    // RAM starts at zero. Each word occupies four byte addresses.
    assign ram_hit = ~|dmem_req_addr[31:MEM_ADDR_WIDTH + 2];

    assign mtimecmp_wdata_M = store_wdata_M;
    assign led_wdata_M = store_wdata_M;

    // Match the exact byte address of each MMIO register.
    assign is_mtimecmp_high = (dmem_req_addr == MTIMECMP_HIGH_ADDR);
    assign is_mtimecmp_low = (dmem_req_addr == MTIMECMP_LOW_ADDR);
    assign is_mtime_high = (dmem_req_addr == MTIME_HIGH_ADDR);
    assign is_mtime_low = (dmem_req_addr == MTIME_LOW_ADDR);
    assign is_led = (dmem_req_addr == LED_ADDR);

    // Only aligned full-word stores can update mtimecmp or the LEDs.
    assign mtimecmp_high_we = mem_write_M && is_mtimecmp_high &&
                              (store_wstrb_M == 4'b1111);
    assign mtimecmp_low_we = mem_write_M && is_mtimecmp_low &&
                             (store_wstrb_M == 4'b1111);
    assign led_we = mem_write_M && is_led && (store_wstrb_M == 4'b1111);

    // Keep MMIO stores out of RAM even when the low address bits match.
    assign data_mem_write = mem_write_M && ram_hit;

    // Select the LED value or one half of mtime for an accepted read.
    always_comb begin
        mmio_rdata = '0;
        mmio_read_hit = '0;

        if (mem_read_M) begin
            if (is_led) begin
                mmio_rdata = {16'b0, led};
                mmio_read_hit = 1'b1;
            end
            if (is_mtime_high) begin
                mmio_rdata = mtime[63:32];
                mmio_read_hit = 1'b1;
            end
            if (is_mtime_low) begin
                mmio_rdata = mtime[31:0];
                mmio_read_hit = 1'b1;
            end
        end
    end

    // Align the source select and sampled data with the synchronous RAM response.
    // Update the select every cycle so a later RAM read cannot reuse an MMIO hit.
    always_ff @(posedge clk) begin
        if (reset) begin
            mmio_rdata_ff <= '0;
            mmio_read_hit_ff <= 1'b0;
        end
        else begin
            mmio_read_hit_ff <= mmio_read_hit;

            if (mmio_read_hit)
                mmio_rdata_ff <= mmio_rdata;
        end
    end

endmodule
