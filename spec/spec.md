# Specification: 5-Stage Pipelined RV32I Core (RTL-to-GDSII Mini Project)

## 1. Overview
Synthesizable 32-bit RISC-V (RV32I) 5-stage pipelined processor core (`IF`, `ID`, `EX`, `MEM`, `WB`) with EX/MEM and MEM/WB data forwarding, load-use hazard stall/bubble insertion, and branch flush control.

## 2. Top-Level Interface (`rv32i_pipeline_top`)
* `clk` (input, 1-bit): System clock.
* `rst_n` (input, 1-bit): Active-low asynchronous reset.
* `pc_out` (output, 32-bit): Current program counter (`IF` stage).
* `ex_alu_result_out` (output, 32-bit): Current `EX` stage ALU output.
* `stall_out` (output, 1-bit): Asserted (`1`) during a 1-cycle load-use hazard stall.
* `flush_out` (output, 1-bit): Asserted (`1`) when flushing `IF/ID` on a taken branch.

## 3. Supported RV32I Instructions & Hazard Behavior
* **ALU & Immediate:** `ADD`, `SUB`, `ADDI`
* **Memory:** `LW`, `SW`
* **Branch:** `BEQ`
* **Hazard Handling:**
  * EX/MEM and MEM/WB forwarding (`forward_a`, `forward_b`) resolves RAW hazards without stalls.
  * Load-use hazard (`id_ex_mem_read` with matching `id_ex_rd != 0`) asserts `stall_out = 1`, holds `PC` and `IF/ID`, and inserts a bubble into `ID/EX`.
  * Taken `BEQ` asserts `branch_taken` and `flush_out = 1`, flushes `IF/ID` and `ID/EX`, and redirects `PC` to `id_ex_pc + imm`.

## 4. Target Timing & Physical Design Baseline
* **Target Clock Period:** `20.0 ns` (`50 MHz` initial baseline for physical design convergence; tightened only after clean DRC/LVS/STA).
* **PDK / Flow:** Open-source SKY130 standard cell library via OpenLane / LibreLane / OpenROAD.
* **Sign-Off Gates:** Zero simulation errors (RTL & GLS), zero DRC violations, zero LVS mismatches, and setup/hold timing slack met.
