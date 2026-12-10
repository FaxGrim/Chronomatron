# Chronomatron

Chronomatron is an FPGA-based color-sequence memory game developed for CPE222 Digital Electronics and Logic Design at King Mongkut's University of Technology Thonburi. The game runs on a Digilent Nexys A7-100T using Verilog, a VGA monitor and the board's switches and pushbuttons. Its Prism Silver interface features DJ Prism and a disco-ball color display. A compatible USB Boot HID keyboard is optional.

## Gameplay

Memorize eight distinct colors and reproduce their order. Each correct answer advances the stage; a wrong answer or timeout costs one of three lives. A failed attempt restarts at Stage 1 with the same seed while lives remain. Clearing all eight stages completes the game. Ambiguous simultaneous input triggers a replay rather than an arbitrary answer order.

| Stage | Name | Color display | Answer deadline |
|---:|---|---:|---:|
| 1 | Beginner | 1.5 s | 120 s |
| 2 | Intermediate | 1.4 s | 105 s |
| 3 | High | 1.3 s | 90 s |
| 4 | Grand | 1.2 s | 75 s |
| 5 | Supreme | 1.1 s | 60 s |
| 6 | Transcendent | 1.0 s | 45 s |
| 7 | Metaphysic | 0.8 s | 30 s |
| 8 | Ultrasequencer | 0.6 s | 15 s |

The three-second countdown remains. The eight colors now change directly from one to the next, without an inter-color gap or neutral-color flash. The 17-bit millisecond counters support the full 120-second deadline.

### Controls

| Board | Keyboard | Function |
|---|---|---|
| SW0–SW7 | 1–8 (top number row) | Red, blue, yellow, green, purple, orange, cyan, pink |
| SW8–SW10 | F1–F8 | Select Fixed Seed 1–8 |
| SW15 | — | OFF: Random; ON: Fixed |
| BTND | Enter | Select menu item; start, continue, retry or replay |
| BTNC | Down / Up | Cycle menu selection (keyboard arrows move down/up) |
| BTNC | Esc | Return to the main menu during gameplay |
| CPU_RESETN | — | Hardware reset |

Set SW0–SW7 OFF before each round. During the answer phase, flip each color switch ON once; it need not be switched back OFF until the round ends. A recognized keyboard input changes the on-screen input indicator. At power-on, press BTND, BTNC, or any keyboard key to dismiss the title screen; the first input does not start a run. The interface also contains a small hidden surprise for curious players.

### Seed modes

Fixed mode uses SW10–SW8 as a three-bit address into an eight-entry 16-bit seed ROM. Random mode captures a free-running 16-bit counter at Start. The deterministic 16-bit LFSR and Fisher–Yates generator create an eight-color permutation for each seed and level. The same seed and level reproduce the same order. The random seed is not cryptographically random; the captured hexadecimal value allows reproducibility. Open `solver/seed_solver.html` or `Chronomatron_Seed_Solver.html` for the offline reference solver.

## Build and run

1. Install AMD Vivado with Artix-7 support, connect a Nexys A7-100T (part `xc7a100tcsg324-1`) via USB, and connect a VGA monitor.
2. From the repository root, open Vivado Tcl Console and run:
   ```tcl
   source scripts/create_project.tcl
   ```
   This creates or refreshes the project and checks for the complete source set, including `rtl/prism_ui.vh`, `rtl/prism_map.mem`, `rtl/prism_tiles.mem` and `rtl/prism_logo.mem`. Do not import only individual `.v` files; the memory assets and constraints are required.
3. Run synthesis and implementation, then generate the bitstream. Alternatively, from a Vivado-enabled terminal:
   ```sh
   vivado -mode batch -source scripts/build.tcl
   ```
   The script exports timing and utilization reports under `build/reports/` and checks worst setup/hold slack. A bitstream by itself does not prove timing closure.
4. Open Hardware Manager, connect the board and program `build/chronomatron.runs/impl_1/chronomatron_top.bit`. Use BTND and the menu to start playing.

For simulation, run:

```sh
vivado -mode batch -source scripts/run_sim.tcl
```

Run the Python/JavaScript host reference checks separately:

```sh
python -m pip install openpyxl pyserial
python scripts/test_upgrade.py
python scripts/test_ui_regression.py
```

Node.js is optional for the JavaScript cross-check. The HDL simulations cover the game FSM, sequence generation, response deadlines, VGA raster/renderer, board-pin sync and UART. The visual-data checks read the actual graphics ROMs and validate palette mapping, frame-sampling behavior and timer-bar arithmetic. Host tests are not a replacement for RTL simulation or post-route timing analysis.

## System architecture

- **Game:** `chronomatron_top.v`, `game_fsm.v`, `sequence_rom.v`, `sequence_generator.v`, `answer_buffer.v`, `answer_checker.v`, `score_tracker.v`.
- **Inputs:** `input_debouncer.v`, `ps2_receiver.v`, `keyboard_controls.v`.
- **Display:** `vga_sync.v`, `game_renderer.v`, `font5x7.v`, `prism_ui.vh`, the three `.mem` assets and `sevenseg_driver.v`.
- **Logging:** `score_uart_logger.v`, `uart_tx.v`, `scripts/scoreboard_logger.py`.
- **Constraints and scripts:** `constraints/nexys_a7_100t.xdc`, `scripts/create_project.tcl`, `scripts/run_sim.tcl`, `scripts/build.tcl`.

Game logic uses the 100 MHz board clock and millisecond enables. VGA uses a related 25 MHz divide-by-four clock distributed through a BUFG. The XDC constrains both clocks. The renderer uses frame snapshots, registered graphics/text processing, tile and palette ROMs, and aligned output sync. The 640 × 480 visible raster uses 800 × 525 total pixel periods, approximately 59.52 frames per second. The power-on title screen uses the project logo stored in `prism_logo.mem`. The display includes stage names, seed information, input progress, lives, result recap and a session scoreboard. Low color LEDs remain off during memorization, then acknowledge the player's inputs.

The eight-digit seven-segment display shows four hexadecimal seed digits, Fixed Seed No. (1–8; 0 for Random), stage number, streak and lives, from left to right.

## Optional persistent scoreboard

The on-board scoreboard tracks current session statistics, including the last completed attempt time (retained when returning to the menu). The optional Python logger records completed attempts through the USB-UART bridge (115200 baud, 8N1). Run from the project root:

```sh
python -m pip install pyserial openpyxl
python scripts/scoreboard_logger.py --port COM5
```

Replace `COM5` with the actual serial port. The logger appends `scoreboard/attempts.csv` and creates `scoreboard/scoreboard.xlsx` with History and Best Times. The UART record uses the captured seed, mode, stage, result, five-digit hexadecimal elapsed milliseconds and error mask. Previously received results survive a board reset. The host logger must be running to record new attempts.

## Credits and references

- Chronomatron project team: game design, Verilog implementation, user interface, host tools and testing. The Prism Silver artwork is part of the project repository. Team members should credit any externally sourced or adapted art, fonts, or code not already identified here before submission.
- Digilent, [Nexys A7 Reference Manual](https://digilent.com/reference/programmable-logic/nexys-a7/reference-manual) and [Nexys-A7-100T Master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-A7-100T-Master.xdc): board specifications, pin assignments and I/O constraints.
- Digilent, [Nexys A7-100T Keyboard example](https://github.com/Digilent/Nexys-A7-100T-Keyboard): reference for the USB host/PS/2 interface.
- AMD, [Vivado Design Suite](https://www.amd.com/en/products/software/adaptive-socs-and-fpgas/vivado.html): FPGA synthesis, implementation and simulation tools; BUFG device primitive.
- [pySerial](https://pyserial.readthedocs.io/) and [openpyxl](https://openpyxl.readthedocs.io/): third-party Python libraries for UART reception and Excel workbook generation.
- Simon-style sequence memory games: conceptual gameplay inspiration.

The final Vivado timing reports, actual board demonstration and project report should be used together as submission evidence. Historical audit notes and old patch installers are not build instructions for this release.
