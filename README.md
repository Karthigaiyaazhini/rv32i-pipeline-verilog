# 5-Stage Pipelined RV32I Processor (Verilog)

Synthesizable 5-stage pipelined RV32I core (`IF` / `ID` / `EX` / `MEM` / `WB`) featuring full data forwarding, load-use hazard detection, and branch flushing.

## Key Features
* **Forwarding Unit** (`rtl/forwarding_unit.v`): Resolves EX/MEM and MEM/WB RAW data hazards without stalling.
* **Hazard Detection Unit** (`rtl/hazard_unit.v`): Detects load-use hazards (1-cycle stall + EX bubble) and flushes IF/ID and ID/EX on taken branches.
* **Self-Checking Testbench** (`tb/tb_rv32i_pipeline.v`): Verifies forwarding, store/load, load-use stall, and branch flush (`0 errors`).

## Run Simulation
Run `make sim` to compile and execute the self-checking testbench with Icarus Verilog, or `make wave` to open `rv32i_pipeline.vcd` in GTKWave.

## Simulation Waveforms
<table>
  <tr>
    <th>Full Pipeline Run</th>
    <th>Hazard / Stall / Flush View</th>
  </tr>
  <tr>
    <td><img src="docs/rv32i_pipeline_waveform.png" alt="Full Pipeline Waveform" width="100%"></td>
    <td><img src="docs/rv32i_pipeline_waveform_zoom.png" alt="Pipeline Waveform View" width="100%"></td>
  </tr>
</table>
