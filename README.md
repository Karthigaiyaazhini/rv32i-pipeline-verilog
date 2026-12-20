# RTL-to-GDSII RV32I Pipeline (`rv32i_pipeline_top`)

Physical design (RTL-to-GDSII) implementation of a 32-bit RISC-V RV32I pipelined processor core (`rv32i_pipeline_top`) on the open-source **SkyWater 130 nm (`sky130`)** process using **LibreLane**.

## Baseline Milestone: `signoff_pass9` (`15%` Repair Targets)
- **Repair Targets:** `15%` max slew and max capacitance repair targets
- **Timing Signoff (All 9 Corners):** `0` setup violations (WS `+2.5009 ns`), `0` hold violations (WS `+0.1199 ns`), `0` `tt`/`ff` max-slew hits
- **Physical Verification:** Antenna, LVS, and DRC clean
- **Slow-Corner DRVs (`max_ss_100C_1v60`):** `836` max-slew and `37` max-cap violations remaining (`0` max-fanout violations)
- **Key Deliverables (`flow/runs/signoff_pass9/final/`):**
  - GDSII: `gds/rv32i_pipeline_top.gds`
  - Netlist: `nl/rv32i_pipeline_top.nl.v`
  - SPEF: `spef/max`, `spef/min`, `spef/nom`
  - Metrics: `metrics.json`
