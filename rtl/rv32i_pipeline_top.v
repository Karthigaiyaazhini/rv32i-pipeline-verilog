module rv32i_pipeline_top (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] pc_out,
    output wire [31:0] ex_alu_result_out,
    output wire        stall_out,
    output wire        flush_out
);
    // ---------------------------------------------------------
    // Instruction & Data Memory (32 words each for compact ASIC area)
    // ---------------------------------------------------------
    reg [31:0] imem [0:31];
    reg [31:0] dmem [0:31];
    reg [31:0] regs [0:31];

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) regs[i] <= 32'd0;
            for (i = 0; i < 32; i = i + 1) dmem[i] <= 32'd0;
            imem[0] <= 32'h0050_0093; // addi x1, x0, 5
            imem[1] <= 32'h0070_0113; // addi x2, x0, 7
            imem[2] <= 32'h0020_81B3; // add  x3, x1, x2
            imem[3] <= 32'h0030_2023; // sw   x3, 0(x0)
            imem[4] <= 32'h0000_2203; // lw   x4, 0(x0)
            imem[5] <= 32'h0012_02B3; // add  x5, x4, x1
            imem[6] <= 32'h0052_8463; // beq  x5, x5, +8
            imem[7]  <= 32'h0630_0313; // addi x6, x0, 99 (flushed)
            imem[8]  <= 32'h02A0_0393; // addi x7, x0, 42
            imem[9]  <= 32'h0020_9433; // sll  x8, x1, x2   (5 << 7 = 640)
            imem[10] <= 32'h0020_A4B3; // slt  x9, x1, x2   (5 < 7 -> 1)
            imem[11] <= 32'h0011_3533; // sltu x10, x2, x1  (7 < 5 -> 0)
            imem[12] <= 32'h0020_C5B3; // xor  x11, x1, x2  (5 ^ 7 = 2)
            imem[13] <= 32'h0020_E633; // or   x12, x1, x2  (5 | 7 = 7)
            imem[14] <= 32'h0070_F6B3; // and  x13, x1, x7  (5 & 42 = 0)
            imem[15] <= 32'h0020_9463; // bne  x1, x2, +8   (5 != 7 -> taken)
            imem[16] <= 32'h0630_0713; // addi x14, x0, 99  (skipped/flushed)
            for (i = 17; i < 32; i = i + 1)
                imem[i] <= 32'h0000_0013; // NOP
        end else begin
            if (ex_mem_mem_write)
                dmem[ex_mem_alu_result[6:2]] <= ex_mem_wdata;
            if (mem_wb_reg_write && (mem_wb_rd != 5'd0))
                regs[mem_wb_rd] <= wb_data;
        end
    end

    // ---------------------------------------------------------
    // Control / Hazard Wires
    // ---------------------------------------------------------
    wire pc_write, if_id_write, if_id_flush, id_ex_flush;
    wire [1:0] forward_a, forward_b;
    wire branch_taken;
    wire [31:0] branch_target;

    assign stall_out = !pc_write;
    assign flush_out = if_id_flush;

    // ---------------------------------------------------------
    // IF Stage
    // ---------------------------------------------------------
    reg  [31:0] pc;
    wire [31:0] pc_plus4 = pc + 32'd4;
    wire [31:0] if_instr = imem[pc[6:2]];
    assign pc_out = pc;

    reg [31:0] if_id_pc, if_id_instr;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc          <= 32'd0;
            if_id_pc    <= 32'd0;
            if_id_instr <= 32'h0000_0013;
        end else begin
            if (branch_taken)
                pc <= branch_target;
            else if (pc_write)
                pc <= pc_plus4;

            if (if_id_flush) begin
                if_id_pc    <= 32'd0;
                if_id_instr <= 32'h0000_0013;
            end else if (if_id_write) begin
                if_id_pc    <= pc;
                if_id_instr <= if_instr;
            end
        end
    end

    // ---------------------------------------------------------
    // ID Stage
    // ---------------------------------------------------------
    wire [6:0] id_opcode = if_id_instr[6:0];
    wire [4:0] id_rd     = if_id_instr[11:7];
    wire [4:0] id_rs1    = if_id_instr[19:15];
    wire [4:0] id_rs2    = if_id_instr[24:20];
    wire [6:0] id_funct7 = if_id_instr[31:25];
    wire [2:0] id_funct3 = if_id_instr[14:12];

    wire [31:0] id_imm =
        (id_opcode == 7'b0100011) ? {{20{if_id_instr[31]}}, if_id_instr[31:25], if_id_instr[11:7]} :
        (id_opcode == 7'b1100011) ? {{19{if_id_instr[31]}}, if_id_instr[31], if_id_instr[7], if_id_instr[30:25], if_id_instr[11:8], 1'b0} :
                                    {{20{if_id_instr[31]}}, if_id_instr[31:20]};

    wire id_reg_write = (id_opcode == 7'b0110011) || (id_opcode == 7'b0010011) || (id_opcode == 7'b0000011);
    wire id_mem_read  = (id_opcode == 7'b0000011);
    wire id_mem_write = (id_opcode == 7'b0100011);
    wire id_alu_src   = (id_opcode == 7'b0010011) || (id_opcode == 7'b0000011) || (id_opcode == 7'b0100011);
    wire id_branch    = (id_opcode == 7'b1100011);

    wire [31:0] wb_data;
    reg  [4:0]  mem_wb_rd;
    reg         mem_wb_reg_write;

    wire [31:0] id_rdata1 = (id_rs1 == 5'd0) ? 32'd0 :
                            (mem_wb_reg_write && (mem_wb_rd == id_rs1)) ? wb_data : regs[id_rs1];
    wire [31:0] id_rdata2 = (id_rs2 == 5'd0) ? 32'd0 :
                            (mem_wb_reg_write && (mem_wb_rd == id_rs2)) ? wb_data : regs[id_rs2];

    reg [31:0] id_ex_pc, id_ex_rdata1, id_ex_rdata2, id_ex_imm;
    reg [4:0]  id_ex_rs1, id_ex_rs2, id_ex_rd;
    reg        id_ex_reg_write, id_ex_mem_read, id_ex_mem_write, id_ex_alu_src, id_ex_branch;
    reg [6:0]  id_ex_funct7;
    reg [2:0]  id_ex_funct3;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_ex_pc        <= 32'd0;
            id_ex_rdata1    <= 32'd0;
            id_ex_rdata2    <= 32'd0;
            id_ex_imm       <= 32'd0;
            id_ex_rs1       <= 5'd0;
            id_ex_rs2       <= 5'd0;
            id_ex_rd        <= 5'd0;
            id_ex_reg_write <= 1'b0;
            id_ex_mem_read  <= 1'b0;
            id_ex_mem_write <= 1'b0;
            id_ex_alu_src   <= 1'b0;
            id_ex_branch    <= 1'b0;
            id_ex_funct7    <= 7'd0;
            id_ex_funct3    <= 3'd0;
        end else if (id_ex_flush) begin
            id_ex_pc        <= 32'd0;
            id_ex_rdata1    <= 32'd0;
            id_ex_rdata2    <= 32'd0;
            id_ex_imm       <= 32'd0;
            id_ex_rs1       <= 5'd0;
            id_ex_rs2       <= 5'd0;
            id_ex_rd        <= 5'd0;
            id_ex_reg_write <= 1'b0;
            id_ex_mem_read  <= 1'b0;
            id_ex_mem_write <= 1'b0;
            id_ex_alu_src   <= 1'b0;
            id_ex_branch    <= 1'b0;
            id_ex_funct7    <= 7'd0;
            id_ex_funct3    <= 3'd0;
        end else begin
            id_ex_pc        <= if_id_pc;
            id_ex_rdata1    <= id_rdata1;
            id_ex_rdata2    <= id_rdata2;
            id_ex_imm       <= id_imm;
            id_ex_rs1       <= id_rs1;
            id_ex_rs2       <= id_rs2;
            id_ex_rd        <= id_rd;
            id_ex_reg_write <= id_reg_write;
            id_ex_mem_read  <= id_mem_read;
            id_ex_mem_write <= id_mem_write;
            id_ex_alu_src   <= id_alu_src;
            id_ex_branch    <= id_branch;
            id_ex_funct7    <= id_funct7;
            id_ex_funct3    <= id_funct3;
        end
    end

    // ---------------------------------------------------------
    // EX Stage
    // ---------------------------------------------------------
    reg [31:0] ex_mem_alu_result, ex_mem_wdata;
    reg [4:0]  ex_mem_rd;
    reg        ex_mem_reg_write, ex_mem_mem_read, ex_mem_mem_write;

    wire [31:0] alu_in_a =
        (forward_a == 2'b10) ? ex_mem_alu_result :
        (forward_a == 2'b01) ? wb_data : id_ex_rdata1;

    wire [31:0] fwd_b_data =
        (forward_b == 2'b10) ? ex_mem_alu_result :
        (forward_b == 2'b01) ? wb_data : id_ex_rdata2;

    wire [31:0] alu_in_b = id_ex_alu_src ? id_ex_imm : fwd_b_data;

    wire [31:0] ex_alu_result =
        (id_ex_funct3 == 3'b000 && id_ex_funct7 == 7'b0100000 && !id_ex_alu_src) ? (alu_in_a - alu_in_b) :
        (id_ex_funct3 == 3'b000) ? (alu_in_a + alu_in_b) :
        (id_ex_funct3 == 3'b001) ? (alu_in_a << alu_in_b[4:0]) :
        (id_ex_funct3 == 3'b010) ? {{31{1'b0}}, ($signed(alu_in_a) < $signed(alu_in_b))} :
        (id_ex_funct3 == 3'b011) ? {{31{1'b0}}, (alu_in_a < alu_in_b)} :
        (id_ex_funct3 == 3'b100) ? (alu_in_a ^ alu_in_b) :
        (id_ex_funct3 == 3'b110) ? (alu_in_a | alu_in_b) :
        (id_ex_funct3 == 3'b111) ? (alu_in_a & alu_in_b) :
                                    (alu_in_a + alu_in_b);
    reg [31:0] ex_alu_result_out_reg;
    assign ex_alu_result_out = ex_alu_result_out_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_alu_result_out_reg <= 32'd0;
        end else begin
            ex_alu_result_out_reg <= ex_alu_result;
        end
    end

    wire branch_cond =
        (id_ex_funct3 == 3'b001) ? (alu_in_a != fwd_b_data) :
                                    (alu_in_a == fwd_b_data);
    assign branch_taken  = id_ex_branch && branch_cond;
    assign branch_target = id_ex_pc + id_ex_imm;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_mem_alu_result <= 32'd0;
            ex_mem_wdata      <= 32'd0;
            ex_mem_rd         <= 5'd0;
            ex_mem_reg_write  <= 1'b0;
            ex_mem_mem_read   <= 1'b0;
            ex_mem_mem_write  <= 1'b0;
        end else begin
            ex_mem_alu_result <= ex_alu_result;
            ex_mem_wdata      <= fwd_b_data;
            ex_mem_rd         <= id_ex_rd;
            ex_mem_reg_write  <= id_ex_reg_write;
            ex_mem_mem_read   <= id_ex_mem_read;
            ex_mem_mem_write  <= id_ex_mem_write;
        end
    end

    // ---------------------------------------------------------
    // MEM Stage
    // ---------------------------------------------------------
    wire [31:0] mem_rdata = ex_mem_mem_read ? dmem[ex_mem_alu_result[6:2]] : 32'd0;

    reg [31:0] mem_wb_alu_result, mem_wb_rdata;
    reg        mem_wb_mem_to_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_wb_alu_result <= 32'd0;
            mem_wb_rdata      <= 32'd0;
            mem_wb_rd         <= 5'd0;
            mem_wb_reg_write  <= 1'b0;
            mem_wb_mem_to_reg <= 1'b0;
        end else begin
            mem_wb_alu_result <= ex_mem_alu_result;
            mem_wb_rdata      <= mem_rdata;
            mem_wb_rd         <= ex_mem_rd;
            mem_wb_reg_write  <= ex_mem_reg_write;
            mem_wb_mem_to_reg <= ex_mem_mem_read;
        end
    end

    // ---------------------------------------------------------
    // WB Stage
    // ---------------------------------------------------------
    assign wb_data = mem_wb_mem_to_reg ? mem_wb_rdata : mem_wb_alu_result;

    forwarding_unit u_fwd (
        .id_ex_rs1        (id_ex_rs1),
        .id_ex_rs2        (id_ex_rs2),
        .ex_mem_rd        (ex_mem_rd),
        .ex_mem_reg_write (ex_mem_reg_write),
        .mem_wb_rd        (mem_wb_rd),
        .mem_wb_reg_write (mem_wb_reg_write),
        .forward_a        (forward_a),
        .forward_b        (forward_b)
    );

    hazard_unit u_haz (
        .id_ex_mem_read (id_ex_mem_read),
        .id_ex_rd       (id_ex_rd),
        .if_id_rs1      (id_rs1),
        .if_id_rs2      (id_rs2),
        .branch_taken   (branch_taken),
        .pc_write       (pc_write),
        .if_id_write    (if_id_write),
        .if_id_flush    (if_id_flush),
        .id_ex_flush    (id_ex_flush)
    );
endmodule
