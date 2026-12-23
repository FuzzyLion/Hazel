module rdata_mux
    import core_types_pkg::*;
(
    input logic [WORD_WIDTH - 1:0] mmio_rdata_ff,
    input logic mmio_read_hit_ff,

    input logic [WORD_WIDTH - 1:0] ram_rdata,

    output logic [WORD_WIDTH - 1:0] dmem_rsp_rdata
);

    always_comb begin
        dmem_rsp_rdata = '0;

        if (mmio_read_hit_ff)
            dmem_rsp_rdata = mmio_rdata_ff;
        else
            dmem_rsp_rdata = ram_rdata;
    end

endmodule
