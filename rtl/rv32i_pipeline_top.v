module rv32i_pipeline_top (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] pc_out,
    output wire [31:0] ex_alu_result_out,
    output wire        stall_out,
    output wire        flush_out
);
    // ---------------------------------------------------------
    // Instruction & Data Memory (64 words each)
    // ---------------------------------------------------------
    reg [31:0] imem [0:63];
    reg [31:0] dmem [0:63];
    reg [31:0] regs [0:31];

    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1) regs[i] = 32'd0;
        for (i = 0; i < 64; i = i + 1) begin
            imem[i] = 32'h0000_0013; // NOP (addi x0, x0, 0)
            dmem[i] = 32'd0;
        end
        // Test program:
        // 0: addi x1, x0, 5        -> x1 = 5
        // 4: addi x2, x0, 7        -> x2 = 7
        // 8: add  x3, x1, x2       -> EX/MEM & MEM/WB forwarding -> x3 = 12
        // C: sw   x3, 0(x0)        -> dmem[0] = 12 (forwards x3)
        // 10: lw  x4, 0(x0)        -> x4 = 12
        // 14: add x5, x4, x1       -> Load-use hazard! Stalls 1 cycle -> x5 = 17
        // 18: beq x5, x5, +8       -> Branch taken! Flushes next instr, jumps to 0x20
        // 1C: addi x6, x0, 99      -> MUST BE FLUSHED (x6 stays 0)
        // 20: addi x7, x0, 42      -> x7 = 42
        imem[0] = 32'h0050_0093;
        imem[1] = 32'h0070_0113;
        imem[2] = 32'h0020_81B3;
        imem[3] = 32'h0030_2023;
        imem[4] = 32'h0000_2203;
        imem[5] = 32'h0012_02B3;
        imem[6] = 32'h0052_8463;
        imem[7] = 32'h0630_0313;
        imem[8] = 32'h02A0_0393;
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
    wire [31:0] if_instr = imem[pc[7:2]];
    assign pc_out = pc;

    // IF/ID Pipeline Register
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
    wire [2:0] id_funct3 = if_id_instr[14:12];
    wire [4:0] id_rs1    = if_id_instr[19:15];
    wire [4:0] id_rs2    = if_id_instr[24:20];
    wire [6:0] id_funct7 = if_id_instr[31:25];

    wire [31:0] id_imm =
        (id_opcode == 7'b0100011) ? {{20{if_id_instr[31]}}, if_id_instr[31:25], if_id_instr[11:7]} : // S-type
        (id_opcode == 7'b1100011) ? {{19{if_id_instr[31]}}, if_id_instr[31], if_id_instr[7], if_id_instr[30:25], if_id_instr[11:8], 1'b0} : // B-type
                                    {{20{if_id_instr[31]}}, if_id_instr[31:20]}; // I-type default

    wire id_reg_write = (id_opcode == 7'b0110011) || (id_opcode == 7'b0010011) || (id_opcode == 7'b0000011);
    wire id_mem_read  = (id_opcode == 7'b0000011);
    wire id_mem_write = (id_opcode == 7'b0100011);
    wire id_alu_src   = (id_opcode == 7'b0010011) || (id_opcode == 7'b0000011) || (id_opcode == 7'b0100011);
    wire id_branch    = (id_opcode == 7'b1100011);

    // Simple WB-to-ID bypass on negedge/same-cycle write
    wire [31:0] wb_data;
    reg  [4:0]  mem_wb_rd;
    reg         mem_wb_reg_write;

    wire [31:0] id_rdata1 = (id_rs1 == 5'd0) ? 32'd0 :
                            (mem_wb_reg_write && (mem_wb_rd == id_rs1)) ? wb_data : regs[id_rs1];
    wire [31:0] id_rdata2 = (id_rs2 == 5'd0) ? 32'd0 :
                            (mem_wb_reg_write && (mem_wb_rd == id_rs2)) ? wb_data : regs[id_rs2];

    // ID/EX Pipeline Register
    reg [31:0] id_ex_pc, id_ex_rdata1, id_ex_rdata2, id_ex_imm;
    reg [4:0]  id_ex_rs1, id_ex_rs2, id_ex_rd;
    reg        id_ex_reg_write, id_ex_mem_read, id_ex_mem_write, id_ex_alu_src, id_ex_branch;
    reg [6:0]  id_ex_funct7;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n || id_ex_flush) begin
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

    wire [31:0] ex_alu_result = (id_ex_funct7 == 7'b0100000 && !id_ex_alu_src)
                                ? (alu_in_a - alu_in_b) : (alu_in_a + alu_in_b);
    assign ex_alu_result_out = ex_alu_result;

    assign branch_taken  = id_ex_branch && (alu_in_a == fwd_b_data);
    assign branch_target = id_ex_pc + id_ex_imm;

    // EX/MEM Pipeline Register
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
    wire [31:0] mem_rdata = ex_mem_mem_read ? dmem[ex_mem_alu_result[7:2]] : 32'd0;

    always @(posedge clk) begin
        if (ex_mem_mem_write)
            dmem[ex_mem_alu_result[7:2]] <= ex_mem_wdata;
    end

    // MEM/WB Pipeline Register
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

    always @(posedge clk) begin
        if (mem_wb_reg_write && (mem_wb_rd != 5'd0))
            regs[mem_wb_rd] <= wb_data;
    end

    // ---------------------------------------------------------
    // Instantiate Hazard & Forwarding Units
    // ---------------------------------------------------------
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
