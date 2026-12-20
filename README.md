# RV32I Pipelined RISC-V RTL-to-GDSII Mini Project (`sky130A`)

An RTL-to-GDSII physical design mini project taking an RV32I pipelined RISC-V processor through LibreLane (`OpenROAD`, `Yosys`, `Magic`, `KLayout`, `Netgen`) on the SkyWater `sky130A` PDK inside a Nix development environment.

## Layout & Waveform Visuals

![RV32I Top Layout](docs/rv32i_pipeline_top.png)

![RV32I Pipeline Waveform](docs/rv32i_pipeline_waveform.png)

![RV32I Pipeline Waveform Zoom](docs/rv32i_pipeline_waveform_zoom.png)

## Slow-Corner DRV Comparison (`max_ss_100C_1v60`)

| Metric | `signoff_pass9` (`15%` Targets) | `signoff_pass10` (`20%` Targets) | Change (`pass10` vs. `pass9`) |
| :--- | :---: | :---: | :---: |
| **Max slew violations** | `836` | `910` | `+74` |
| **Max cap violations** | `37` | `40` | `+3` |
| **Max fanout violations** | `0` | `0` | `0` |
| **Worst max-slew slack** | `-0.607 ns` (`_08145_/S`) | `-0.368 ns` (`_08212_/S`) | `+0.239 ns` (improved) |

Raising `DESIGN_REPAIR_MAX_SLEW_PCT` and `DESIGN_REPAIR_MAX_CAP_PCT` from `15%` to `20%` improved worst slew slack on the single worst path (`-0.607 ns` to `-0.368 ns`), but increased total slow-corner violations due to extra buffer/upsizing crowding. `15%` (`signoff_pass9`) remains the cleaner DRV baseline.

## Signoff & Verification Summary

- **Setup & Hold Timing:** `0` setup and `0` hold violations across corners (`+4.062 ns` setup WS and `+0.895 ns` hold WS on `max_ss_100C_1v60`; `+0.122 ns` hold WS on `max_ff_n40C_1v95` in `pass10`).
- **IR Drop:** Worst drop around `0.33 mV` (`1.79967 V` worst `VPWR`).
- **Physical Verification:** Magic DRC, KLayout DRC, XOR, Antenna, and Netgen LVS (`8211` devices / `8201` nets matched uniquely) all passed with `0` errors.
- **Branch & Baseline State:** `pass10-slow-corner-drv` is restored to `15%` repair targets in `flow/config.json`, while `main` (`d0d96a0`) and tag `signoff_pass9-15pct` (`5c25787`) remain preserved.
