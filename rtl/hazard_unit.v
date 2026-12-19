module hazard_unit (
    input  wire       id_ex_mem_read,
    input  wire [4:0] id_ex_rd,
    input  wire [4:0] if_id_rs1,
    input  wire [4:0] if_id_rs2,
    input  wire       branch_taken,
    output wire       pc_write,
    output wire       if_id_write,
    output wire       if_id_flush,
    output wire       id_ex_flush
);
    wire load_use_hazard = id_ex_mem_read &&
                           (id_ex_rd != 5'd0) &&
                           ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2));

    assign pc_write    = !load_use_hazard;
    assign if_id_write = !load_use_hazard;
    assign if_id_flush = branch_taken;
    assign id_ex_flush = load_use_hazard || branch_taken;
endmodule
