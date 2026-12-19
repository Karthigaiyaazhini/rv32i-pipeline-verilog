SIM = rv32i_pipeline.vvp
VCD = rv32i_pipeline.vcd
SRCS = rtl/forwarding_unit.v rtl/hazard_unit.v rtl/rv32i_pipeline_top.v tb/tb_rv32i_pipeline.v

all: sim

sim:
	iverilog -o $(SIM) $(SRCS)
	vvp $(SIM)

wave: sim
	gtkwave $(VCD) &

clean:
	rm -f $(SIM) $(VCD)
