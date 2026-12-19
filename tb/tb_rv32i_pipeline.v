`timescale 1ns/1ps

module tb_rv32i_pipeline;
    reg clk;
    reg rst_n;
    wire [31:0] pc_out;
    wire [31:0] ex_alu_result_out;
    wire stall_out;
    wire flush_out;

    integer errors = 0;

    rv32i_pipeline_top dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .pc_out            (pc_out),
        .ex_alu_result_out (ex_alu_result_out),
        .stall_out         (stall_out),
        .flush_out         (flush_out)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    task check_reg;
        input [4:0]  idx;
        input [31:0] expected;
        begin
            if (dut.regs[idx] !== expected) begin
                $display("FAIL: x%0d = %0d (expected %0d)", idx, dut.regs[idx], expected);
                errors = errors + 1;
            end else begin
                $display("PASS: x%0d = %0d", idx, dut.regs[idx]);
            end
        end
    endtask

    initial begin
        $dumpfile("rv32i_pipeline.vcd");
        $dumpvars(0, tb_rv32i_pipeline);

        rst_n = 0;
        #12 rst_n = 1;

        repeat (32) @(posedge clk);

        check_reg(1, 32'd5);
        check_reg(2, 32'd7);
        check_reg(3, 32'd12);
        check_reg(4, 32'd12);
        check_reg(5, 32'd17);
        check_reg(6, 32'd0);
        check_reg(7, 32'd42);
        check_reg(8, 32'd640);
        check_reg(9, 32'd1);
        check_reg(10, 32'd0);
        check_reg(11, 32'd2);
        check_reg(12, 32'd7);
        check_reg(13, 32'd0);
        check_reg(14, 32'd0);

        if (dut.dmem[0] !== 32'd12) begin
            $display("FAIL: dmem[0] = %0d (expected 12)", dut.dmem[0]);
            errors = errors + 1;
        end else begin
            $display("PASS: dmem[0] = %0d", dut.dmem[0]);
        end

        if (errors == 0)
            $display("=== STEP 2 RTL VERIFICATION PASSED (0 errors) ===");
        else
            $display("=== FAILED with %0d error(s) ===", errors);

        $finish;
    end
endmodule
