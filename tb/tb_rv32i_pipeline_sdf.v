`timescale 1ns/1ps

module tb_rv32i_pipeline_sdf;
    reg clk;
    reg rst_n;
    wire [31:0] pc_out;
    wire [31:0] ex_alu_result_out;
    wire stall_out;
    wire flush_out;

    rv32i_pipeline_top dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .pc_out            (pc_out),
        .ex_alu_result_out (ex_alu_result_out),
        .stall_out         (stall_out),
        .flush_out         (flush_out)
    );

    initial begin
        $sdf_annotate("flow/runs/RUN_2026-12-19_09-43-56/final/sdf/max_ss_100C_1v60/rv32i_pipeline_top__max_ss_100C_1v60.sdf", dut);
        $dumpfile("build/sim_sdf_max_ss.vcd");
        $dumpvars(0, tb_rv32i_pipeline_sdf);
    end

    // 50 MHz clock (20 ns period, matching spec/constraints.sdc)
    initial clk = 1'b0;
    always #10 clk = ~clk;

    initial begin
        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        repeat (20) begin
            @(posedge clk);
            $display("t=%0t ns | pc=%h | alu=%h | stall=%b | flush=%b",
                     $time, pc_out, ex_alu_result_out, stall_out, flush_out);
        end
        $finish;
    end
endmodule
