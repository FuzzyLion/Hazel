// Future for board/SoC wrapper: clock/reset/memory/peripherals

module top 
    import core_types_pkg::*;
#(
    parameter string IMEM_INIT_FILE = ""
) (
    input logic clk,
    input logic reset,

    output logic [15:0] led
);

    // Strike a label!
    logic [WORD_WIDTH - 1:0] imem_addr;
    logic imem_en;
    logic [WORD_WIDTH - 1:0] imem_rdata;
    logic imem_error;

    logic [WORD_WIDTH - 1:0] led_wdata;
    logic led_we;

    logic [63:0] mtime;

    logic [WORD_WIDTH - 1:0] mmio_rdata_ff;
    logic mmio_read_hit_ff;

    logic [WORD_WIDTH - 1:0] ram_rdata;

    logic [WORD_WIDTH - 1:0] mtimecmp_wdata_M;
    logic mtimecmp_high_we;
    logic mtimecmp_low_we;
    logic data_mem_write;

    logic timer_irq;
    logic dmem_req_ready;
    logic [WORD_WIDTH - 1:0] dmem_rsp_rdata;
    logic dmem_rsp_valid;
    logic dmem_rsp_error; // ?

    logic [WORD_WIDTH - 1:0] dmem_req_addr;
    logic [WORD_WIDTH - 1:0] dmem_req_wdata;
    logic [3:0] dmem_req_wstrb;
    logic dmem_req_valid;
    logic dmem_req_write;

    always_ff @(posedge clk) begin
        if (reset) 
            dmem_rsp_valid <= 1'b0;
        else 
            dmem_rsp_valid <= dmem_req_valid;
    end
    assign dmem_req_ready = 1'b1;
    assign dmem_rsp_error = 1'b0;

    core core_processor (
        .clk(clk),
        .reset(reset),
        .imem_rdata(imem_rdata),
        .imem_error(imem_error),
        .timer_irq(timer_irq),
        .dmem_req_ready(dmem_req_ready),
        .dmem_rsp_rdata(dmem_rsp_rdata),
        .dmem_rsp_valid(dmem_rsp_valid),
        .dmem_rsp_error(dmem_rsp_error),
        .imem_addr(imem_addr),
        .imem_en(imem_en),
        .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata),
        .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_req_valid(dmem_req_valid),
        .dmem_req_write(dmem_req_write)
        // Observation Signals in Vivado
        // .observation_wb_data(observation_wb_data),
        // .observation_wb_rf_write(observation_wb_rf_write),
        // .observation_wb_rd_idx(observation_wb_rd_idx),
        // .observation_store_data(observation_store_data),
        // .observation_data_mem(observation_data_mem),
        // .observation_idx_mem(observation_idx_mem)
        // .observation_store_wstrb(observation_store_wstrb)
    );

    //------------------------------Peripheral Components-----------------------------------

    // Instruction Memory
    instr_mem #(
        .INIT_FILE(IMEM_INIT_FILE)
    ) instr_bram (
        .clk(clk),
        .imem_addr(imem_addr),
        .imem_en(imem_en),
        .imem_rdata(imem_rdata),
        .imem_error(imem_error)
    );

    // RAM write enable and MMIO read/write decode
    mmio_decoder mmio_decoder1 (
        .clk(clk),
        .reset(reset),
        .mem_write_M(dmem_req_valid && dmem_req_ready && dmem_req_write),
        .mem_read_M(dmem_req_valid && dmem_req_ready && !dmem_req_write),
        .led(led),
        .mtime(mtime),
        .dmem_req_addr(dmem_req_addr),
        .store_wdata_M(dmem_req_wdata),
        .store_wstrb_M(dmem_req_wstrb),
        .mtimecmp_wdata_M(mtimecmp_wdata_M),
        .led_wdata_M(led_wdata),
        .mtimecmp_high_we(mtimecmp_high_we),
        .mtimecmp_low_we(mtimecmp_low_we),
        .led_we(led_we),
        .mmio_rdata_ff(mmio_rdata_ff),
        .mmio_read_hit_ff(mmio_read_hit_ff),
        .data_mem_write(data_mem_write)
    );

    // Machine Timer
    machine_timer machine_timer1 (
        .clk(clk),
        .reset(reset),
        .mtimecmp_low_we(mtimecmp_low_we),
        .mtimecmp_high_we(mtimecmp_high_we),
        .mtimecmp_wdata(mtimecmp_wdata_M),
        .mtime(mtime),
        .timer_irq(timer_irq)
    );

    // GPIO LED
    gpio_led gpio_led1 (
        .clk(clk),
        .reset(reset),
        .led_we(led_we),
        .led_wdata(led_wdata),
        .led(led)
    );

    // Data Memory
    data_mem data_mem1 (
        .clk(clk),
        .data_mem_write(data_mem_write),
        .dmem_req_addr(dmem_req_addr),
        .dmem_req_wdata(dmem_req_wdata),
        .dmem_req_wstrb(dmem_req_wstrb),
        .dmem_rsp_rdata(ram_rdata)
    );

    // Read Data Mux
    rdata_mux rdata_mux1 (
        .mmio_rdata_ff(mmio_rdata_ff),
        .mmio_read_hit_ff(mmio_read_hit_ff),
        .ram_rdata(ram_rdata),
        .dmem_rsp_rdata(dmem_rsp_rdata)
    );
    
endmodule
