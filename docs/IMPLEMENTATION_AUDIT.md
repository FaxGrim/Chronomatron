# Chronomatron — implementation audit (2026-12-08)

**Source compared:** `FaxGrim/Chronomatron` (GitHub `main`, source inspection) and the latest 7-page CPE222 Project Proposal. Work was prepared as a **separate upgrade bundle** and was **not directly pushed or merged** to the public repository. The original ZIP was older than some live GitHub changes; please review the suggested feature branch diff before merging.

## Requested features and delivery status

| Requirement | Outcome in upgrade source | Key files |
| --- | --- | --- |
| Fixed Mode SW15 ON, SW8–SW10 select one of 8 ROM seeds | Implemented in source | `rtl/sequence_rom.v`, `rtl/chronomatron_top.v` |
| Random Mode SW15 OFF, capture counter seed on Start | Implemented in source | `rtl/chronomatron_top.v`, `rtl/game_fsm.v` |
| 16-bit LFSR, 8 unique colors for each level, deterministic | Implemented in source | `rtl/sequence_generator.v`, `scripts/sequence_model.py` |
| Same Random 16-bit seed reproduces every level in Solver | Host-validated | `solver/seed_solver.html`, `scripts/test_upgrade.py` |
| 3 lives, wrong/timeout loses life | Implemented in source | `rtl/game_fsm.v`, `rtl/game_renderer.v` |
| Answer time limit by level | Implemented in source | `rtl/game_fsm.v` (15 s across all levels) |
| All wrong answer positions rather than only first | Implemented in source | `rtl/answer_checker.v`, `rtl/game_renderer.v` |
| Permanent CSV/Excel scoreboard | Host write test passed; UART not hardware-tested | `rtl/score_uart_logger.v`, `rtl/uart_tx.v`, `scripts/scoreboard_logger.py` |
| LED LD0–7 show active color, then switch/used colors | Implemented in source | `rtl/chronomatron_top.v` |
| Used-color frames, n/8 progress, warning if switches ON | Implemented in source | `rtl/game_renderer.v`, `rtl/game_fsm.v` |
| Keyboard and switches usable together | Existing code retained, Esc key mapping reconciled | `rtl/keyboard_controls.v`, `rtl/ps2_receiver.v` |
| Success/failure border flash | Implemented in source | `rtl/game_renderer.v` |
| VGA labels/seed hex/answer timer display | Implemented in source | `rtl/game_renderer.v`, `rtl/font5x7.v` |
| 7-seg displays hexadecimal seed | Updated decoder | `rtl/sevenseg_driver.v` |
| New FSM, UART, video testbenches | Authored; **not executed in Vivado** | `sim/` |
| FSM / Module Diagram / README | Updated | `docs/`, `README.md` |

## Verified in the current environment

- Python reference LFSR cycles through 65,535 nonzero states before repeating.
- Fixed ROM seed table yields 64 distinct eight-color permutations; all eight colors appear exactly once per level.
- JavaScript Seed Solver and Python reference agree on 64 selected combinations (fixed and random examples).
- Persistent CSV/XLSX logger tested on PASS, multi-error WRONG and TIMEOUT records; History and Best Times worksheets verified.
- Nine Python/Node host-side regression tests pass with `python scripts/test_upgrade.py`.
- Project ZIP archive integrity checked.

## Explicitly unverified / must run on developer hardware

- HDL compile/synthesis (no Verilator, Icarus Verilog or Vivado executable was available here).
- XSIM behavioral simulations and on-board UART serial reception.
- FPGA implementation timing, pin constraints, and actual VGA rendering on the borrowed monitor.
- Physical USB keyboard interoperability (USB Boot HID / PS/2 bridge).

**Do not describe this bundle as hardware-verified.** Build and simulate in Vivado and confirm on the Nexys A7-100T before replacing your team's main branch.
