# Timing constraints for rv32i_pipeline_top (initial 50 MHz / 20 ns baseline)
set clk_period 21.0

create_clock -name clk -period $clk_period [get_ports clk]
set_clock_uncertainty 0.25 [get_clocks clk]

set_input_delay  2.0 -clock clk [get_ports {rst_n}]
set_output_delay 2.0 -clock clk [get_ports {pc_out stall_out flush_out}]
set_output_delay 0.0 -clock clk [get_ports {ex_alu_result_out}]
set_false_path -hold -from [get_ports {rst_n}]
