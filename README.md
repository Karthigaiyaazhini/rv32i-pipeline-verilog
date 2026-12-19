# RV32I 5-Stage Pipelined Core — RTL-to-GDSII (`sky130A`)

Mini VLSI physical design flow hardening a 5-stage pipelined RV32I processor (`rv32i_pipeline_top`, targeting `50 MHz` / `20 ns` clock period) onto **SkyWater 130 nm (`sky130A`)** using **LibreLane v3.0.16** (`500 µm × 500 µm` die, `FP_CORE_UTIL = 40`, `PL_TARGET_DENSITY_PCT = 50`).

## Layout Preview

![RV32I Pipeline Top Layout](docs/rv32i_pipeline_top.png)

## Flow & Verification Summary

- **RTL & Verification:** Synthesizable 5-stage RV32I core (`rtl/rv32i_pipeline_top.v`, `rtl/forwarding_unit.v`, `rtl/hazard_unit.v`) with synchronous `id_ex_flush` handling; RTL testbench passed (`0 errors`) and post-synthesis gate-level simulation (`iverilog` + `sky130_fd_sc_hd`) passed (`0 errors`).
- **Synthesis (`Yosys.Synthesis`):** `5,503` standard cells (`86,282.75 µm²` total area, `48,372.64 µm²` sequential / `56.06%`), `6` top-level ports (`68` bits).
- **Baseline Physical Design (`RUN_2026-12-19_09-43-56`, `50%` density):**
  - **DRC / LVS / Antenna:** Passed (`0` violations)
  - **Hold Timing:** `0.00 ns` WNS / TNS across all corners (`0` violations)
  - **Setup Timing:** `0.00 ns` WNS in `ff_n40C_1v95` and `tt_025C_1v80`; worst slow corner (`max_ss_100C_1v60`) at `-1.39 ns` WNS and `-4.82 ns` TNS
  - **Max Slew / Max Cap:** `0` violations in `ff_n40C_1v95` and `tt_025C_1v80`; `637` max slew and `27` max cap violations in `max_ss_100C_1v60`
  - **Deliverables:** `docs/rv32i_pipeline_top.gds` (`16 MB`) and `docs/rv32i_pipeline_top.png` (`76 KB`)
- **Density Sensitivity (`RUN_2026-12-19_09-59-28`, `45%` density):** Lowering target density to `45%` degraded slow-corner setup WNS to `-2.02 ns` (TNS `-8.24 ns`), introduced hold violations (`-0.20 ns` WNS / `-6.18 ns` TNS), and increased max slew (`1,489`) and max cap (`60`) violations, confirming `50%` density as the preferred baseline.
- **Sign-Off Pass 3 (`signoff_pass3`, `main` @ `6aeaa34`):** Set `ex_alu_result_out` output delay to `0.0 ns` with `set_false_path -hold -from [get_ports {rst_n}]` in `spec/constraints.sdc`, and set `DESIGN_REPAIR_MAX_SLEW_PCT` and `DESIGN_REPAIR_MAX_CAP_PCT` to `20` in `flow/config.json` (`50%` target density):
  - **DRC / LVS / Antenna / XOR:** Passed (`0` errors across Magic DRC, KLayout DRC, illegal overlap, XOR, and LVS with `7,660` devices and `7,650` nets matching uniquely; worst `VPWR` IR drop `0.334 mV`)
  - **Hold Timing:** `0.00 ns` WNS / TNS across all corners (`0` violations; `+0.8755 ns` worst hold slack in `max_ss_100C_1v60`)
  - **Setup Timing:** `0.00 ns` WNS in `ff_n40C_1v95` and `tt_025C_1v80`; internal `r2r` setup positive across corners (`+0.9228 ns` in `max_ss_100C_1v60`, `52.42 MHz` / `19.08 ns` min period), with remaining setup violations isolated to `reg-out` paths on `ex_alu_result_out[31:28]` (`-0.9105 ns` WNS / `-2.2846 ns` TNS in `max_ss_100C_1v60`; `-0.5614 ns` WNS / `-0.8217 ns` TNS in `min_ss_100C_1v60`)
  - **Max Slew / Max Cap:** `0` violations in `ff_n40C_1v95` and `tt_025C_1v80`; `547` max slew and `27` max cap in `max_ss_100C_1v60` (`318` max slew and `14` max cap in `min_ss_100C_1v60`)
  - **Deliverables:** Updated `docs/rv32i_pipeline_top.gds` (`16 MB`) and `docs/rv32i_pipeline_top.png` (`76 KB`) from `flow/runs/signoff_pass3/final/`

## Post-PnR Signoff (`signoff_pass4` & `signoff_pass5`) and GLS Summary
- **RTL & Constraints:** Registered `ex_alu_result_out` (`ex_alu_result_out_reg` with async active-low reset) in `rtl/rv32i_pipeline_top.v`; `spec/constraints.sdc` sets a `20.0 ns` (`50 MHz`) clock with `0.25 ns` uncertainty.
- **Physical Signoff (LibreLane / Sky130 HD):** Magic DRC (`0` violations), Netgen LVS (`Circuits match uniquely`), and Antenna checks all passed.
- **Timing & DRVs (`ss_100C_1v60`):** `0` hold violations across all corners; `1` internal setup violation remains on `_7226_/Q -> _8930_/D` (`-0.2833 ns` in `max_ss_100C_1v60`, `-0.1418 ns` in `nom_ss_100C_1v60`), along with `905` max-slew and `34` max-cap violations in `max_ss_100C_1v60` (`tt_025C_1v80` and `ff_n40C_1v95` clean).
- **Gate-Level Simulation:** Functional GLS (`iverilog -g2012 -DFUNCTIONAL -DUNIT_DELAY="#1"`) on `flow/runs/signoff_pass5/final/nl/rv32i_pipeline_top.nl.v` passed with zero `X` states; full timing/SDF back-annotation is not supported by `iverilog` on `sky130_fd_sc_hd` sequential timing checks.
- **Sign-Off Pass 6 (`signoff_pass6`, `21.0 ns` / `~47.62 MHz`):** Updated `set clk_period` to `21.0` in `spec/constraints.sdc` and ran LibreLane (`80/80`):
  - **DRC / LVS / Antenna:** Passed (`0` Magic DRC violations, Netgen LVS matched uniquely with `7,654` devices and `7,641` nets, Antenna passed).
  - **Hold Timing:** `0` hold violations across all corners (`+0.1094 ns` overall worst hold slack; `+0.8754 ns` in `max_ss_100C_1v60`).
  - **Setup Timing:** `0` violations in `tt_025C_1v80` and `ff_n40C_1v95`; `5` `reg-to-reg` violations in `ss_100C_1v60` corners (`max_ss_100C_1v60` WNS `-0.5553 ns`, TNS `-0.7263 ns`, `3` violations; `nom_ss_100C_1v60` WNS `-0.4037 ns`, `1` violation; `min_ss_100C_1v60` WNS `-0.2485 ns`, `1` violation).
  - **Max Slew / Max Cap:** `0` violations in `tt_025C_1v80` and `ff_n40C_1v95`; `max_ss_100C_1v60` has `916` max-slew and `34` max-cap violations (`nom_ss_100C_1v60`: `716` slew / `26` cap; `min_ss_100C_1v60`: `614` slew / `21` cap).
