# AXI4-Lite to APB Bridge — UVM Verification & Coverage Closure

**Tech Stack:** `SystemVerilog` • `UVM 1.2` • `SVA (Assertions)` • `Synopsys VCS / QuestaSim` • `Verdi / Debussy (FSDB/VCD)`

---

## Overview
A complete, modular **UVM 1.2 verification environment** for a synthesizable **AXI4-Lite Slave to APB3/APB4 Master Bridge** (`rtl/axi4lite_to_apb_bridge.sv`). Built to validate protocol compliance, wait-state stall handling (`PREADY`), error propagation (`PSLVERR` → `SLVERR`), and functional/code coverage closure.

## Repository Structure
- `rtl/axi4lite_to_apb_bridge.sv` — Synthesizable FSM bridge supporting single-beat read/write translation, wait states, and `SLVERR` response mapping.
- `sva/axi_apb_assertions.sv` — Protocol compliance assertions (`PENABLE` gated by `PSEL`, setup-to-access transition, signal stability during wait states, AXI `BVALID`/`RVALID` handshake retention).
- `tb/axi_apb_if.sv` — Combined AXI4-Lite and APB SystemVerilog interface.
- `tb/axi_apb_uvm_pkg.sv` — UVM 1.2 package containing transaction item, constrained-random sequence, active driver (AXI master + APB slave responder with wait states & error injection), functional coverage collector, scoreboard, environment, and base test.
- `tb/tb_top.sv` — Top-level simulation harness with 100 MHz clock, active-low reset, SVA binding, and VCD waveform dump.
- `Makefile` — One-command targets for **Synopsys VCS** (with code coverage `-cm line+cond+fsm+tgl+branch`) and **QuestaSim**.

## How to Run
```bash
# Synopsys VCS (with coverage)
make vcs

# Mentor QuestaSim
make questa
```
