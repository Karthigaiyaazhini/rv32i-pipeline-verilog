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
