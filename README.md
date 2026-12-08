# Chronomatron — FPGA Color Sequence Memory Game

**Target:** Digilent Nexys A7-100T, Verilog RTL, VGA 640×480, 100 MHz clock.

Chronomatron is a color-order memory game. The monitor shows each of eight unique colors once. Memorize their order and flip the corresponding onboard switches **OFF → ON** once each, or press the corresponding keys on a compatible USB Boot HID keyboard. Each seed provides eight levels from **Beginner** through **Ultrasequencer**.

## Modes and seeds

| Board input | Mode | Seed generation |
| --- | --- | --- |
| **SW15 OFF** | Random Seed | Latch the free-running 16-bit counter **when Start is pressed** |
| **SW15 ON** | Fixed Seed | Read one of eight predefined **16-bit seeds** from a small ROM, selected by SW10–SW8 |

Both modes use **the exact same 16-bit LFSR and Fisher–Yates shuffle** to generate a new permutation for each level. Changing a seed changes the eight level patterns, but a saved seed always reproduces the same eight patterns. In Random mode the source is pseudo-random (counter timing), not a cryptographic or true random source. The **active 4-digit hexadecimal seed is displayed on VGA** during gameplay; copy this hex value into the offline solver to reveal all eight patterns, including those from Random mode.

Fixed seeds (SW10–SW8 is a three-bit number, SW8 is the LSB):

| Index | Binary | 16-bit seed |
|---:|:---:|:---:|
| 0 | 000 | `0x1357` |
| 1 | 001 | `0xBEEF` |
| 2 | 010 | `0x369D` |
| 3 | 011 | `0x47AF` |
| 4 | 100 | `0x59C3` |
| 5 | 101 | `0x6E21` |
| 6 | 110 | `0x8B4D` |
| 7 | 111 | `0xA7F1` |

The **ROM stores only eight 16-bit seeds (128 logical bits)**. `sequence_generator.v` dynamically builds the 24-bit color pattern for each level. It starts from a level-mixed state (`seed XOR ((0x9E37 × (level + 1)) & 0xFFFF)`, mapping zero to one), uses the maximal-length LFSR with polynomial **x^16+x^14+x^13+x^11+1**, and performs Fisher–Yates swaps. Invalid 3-bit swap positions are rejected. Each output contains colors 0 through 7 exactly once. The 64 fixed-mode combinations are distinct; Random mode has 65,536 input seed values (different input seeds are not guaranteed to produce distinct permutations).

## Level difficulty and input deadlines

| Level | Name | Display time / color | Answer time limit |
| ---: | --- | ---: | ---: |
| 1 | Beginner | 1.5 s | 30 s |
| 2 | Intermediate | 1.4 s | 27 s |
| 3 | High | 1.3 s | 24 s |
| 4 | Grand | 1.2 s | 21 s |
| 5 | Supreme | 1.1 s | 18 s |
| 6 | Transcendent | 1.0 s | 15 s |
| 7 | Metaphysic | **0.8 s** | 12 s |
| 8 | Ultrasequencer | **0.6 s** | 9 s |

There is a **180 ms dark gap** between displayed colors. A 3–2–1 countdown precedes each sequence. The answer timer begins **only when Player Input is armed**. If the time expires before eight valid colors are entered, the attempt is **TIMEOUT** and costs one heart. Input elapsed time (in ms) is transmitted through UART for permanent logging. All timeout defaults are parameterized in `game_fsm`/`chronomatron_top`.

## Controls

| Action | Onboard | USB keyboard (optional) |
| --- | --- | --- |
| Select Fixed Seed 0–7 | SW8–SW10 | F1–F8 (only for Fixed Mode) |
| Fixed/Random Mode | SW15 ON = Fixed, OFF = Random | Always SW15 |
| Start / Next level / Retry | **BTND** | Enter |
| Return to Seed menu | **BTNC** | Esc |
| Color 0–7 | Flip **SW0–SW7** OFF → ON | **Q W E R A S D F** respectively |
| Hardware Reset | CPU RESETN | — |

| Color ID | Color | SW | Keyboard |
| ---: | --- | --- | --- |
| 0 | Red | SW0 | Q |
| 1 | Blue | SW1 | W |
| 2 | Yellow | SW2 | E |
| 3 | Green | SW3 | R |
| 4 | Purple | SW4 | A |
| 5 | Orange | SW5 | S |
| 6 | Cyan | SW6 | D |
| 7 | Pink | SW7 | F |

Board switches work without a keyboard. Keyboard and switches can be mixed within a single answer. Onboard switch transitions are synchronized, debounced, and edge detected. Pressing the same color again is ignored. Two newly asserted colors in the **same FPGA clock cycle** are considered ambiguous and trigger a replay prompt instead of guessing the order. A keyboard is indicated as `KB USED`/LD15 only **after a recognized key event**, not immediately upon physical insertion. Compatible keyboards connect to USB HOST (J5), where the onboard USB host exposes PS/2 signals.

### Game flow

1. Set the seed mode using SW15. Fixed mode: choose seed index 0–7 on SW8–SW10. Random mode: the active seed is latched from a counter only when Start is pressed.
2. Press **BTND** or Enter. The seed remains locked for the run, including wrong-answer retries. A **new run** after Game Over or Game Completed captures the selected/Random seed again.
3. The FSM generates the current level's 8-color sequence using LFSR + shuffle. Lower all SW0–SW7 to OFF as prompted.
4. Watch the countdown and the sequence on VGA. LD0–LD7 indicate the color currently displayed.
5. During `YOUR TURN`, flip all eight switches in the memorized order (or type the equivalent keys). Each used color has a distinct border and the progress indicator shows **n/8** with **time left**.
6. With all eight colors entered, the FSM compares against the generated sequence. **Every wrong position** appears on VGA (`WRONG AT 3 4`); the seven-segment display retains a first-error shorthand. A timeout displays `TIME LIMIT REACHED`.
7. A success advances to the next level after pressing Start; a failure costs a heart and retries from level 1 with the **same captured seed**. Three failures/timeouts end the run. A successful level increases Streak and Total Wins. Completing level 8 displays `GAME COMPLETED`.
8. Lower all color switches before the next attempt. CPU RESET clears FPGA counters; **CSV and Excel score history on the computer never resets automatically**.

LED outputs: LD0–LD7 reflect the current color during sequence display; otherwise they track selected/used colors. LD8–LD11 show accepted-input count (0–8), LD12 Input Phase, LD13 Error/Retry/Game Over, LD14 Level Clear/Completed, LD15 Keyboard Activity.

VGA: top bar shows current seed in four hexadecimal digits; fixed/random mode is visible on the menu; selected colors are color-coded and numbered for accessibility. The current-answer count and remaining seconds appear in the status row. Successful/failed attempts flash a colored frame. Three hearts show remaining lives. The lower row displays streak, total wins, and elapsed seconds. The 7-segment multiplexes the seed hex and basic game status (the exact layout is not the same as VGA).

## Offline solver — works for Random Mode

Open [`solver/seed_solver.html`](solver/seed_solver.html) in a browser (offline). Select Fixed Seed and its index, **or** switch to Captured/Random Mode and type the **four-digit hexadecimal seed displayed by the VGA**. Select any level 1–8; the solver runs the same LFSR+Fisher–Yates algorithm and displays the exact color/switch/key order.

CLI alternative (Python 3.10+):

```sh
python scripts/sequence_model.py 0xA42F --level 3
python scripts/generate_patterns.py --check
```

`data/fixed_sequences.csv` is a generated **test vector file**, not a ROM. The previous static ROM dataset has been kept only as `docs/legacy_64_rom_patterns.csv` for historical comparison. Do not use it to predict sequences generated by this version.

## Persistent scoreboard — UART to CSV + Excel

Nexys A7-100T uses the onboard FT2232 USB-UART bridge and the board's **USB-JTAG/UART cable (J6)**. The FPGA drives `UART_RXD_OUT` (pin D4) at **115200 baud, 8N1**. Your PC should expose an additional serial COM port. `UART_TXD_IN` (C4) is not required because this is a one-way result logger.

1. On the PC install dependencies with `python -m pip install pyserial openpyxl`.
2. Open Windows **Device Manager → Ports (COM & LPT)** and identify the FTDI USB Serial Port (e.g. COM5). Leave Vivado connected through the other FTDI interface.
3. Launch the logger before playing:

   ```powershell
   python scripts/scoreboard_logger.py --port COM5 --csv scoreboard/attempts.csv --xlsx scoreboard/scoreboard.xlsx
   ```

4. Each PASS / WRONG / TIMEOUT attempt appends one entry to **History** and updates the **Best Times** worksheet for successful levels. Existing entries survive resets and game sessions. The Excel workbook is rebuilt from persistent CSV after each result to avoid diverging histories. Keep the CSV as the primary source of record.
5. Offline protocol test without hardware:

   ```sh
   'A42F,R,5,W,1234,0C' | python scripts/scoreboard_logger.py --stdin
   ```

UART CSV wire frame (ASCII, 19 bytes including newline): `SSSS,M,L,R,TTTT,EE\n`. Fields: `SSSS` seed in 4 hex digits; `M` Fixed or Random; `L` 1–8; `R` PASS/WRONG/TIMEOUT coded P/W/T; `TTTT` **hex milliseconds**; `EE` 8-bit wrong-position mask (bit0 = position1, bit7 = position8). For timeout `EE=00` because no full eight-color answer exists. Example: `A42F,R,5,W,1234,0C` represents a wrong answer at positions 3 and 4 after 4660 milliseconds. If the logger is not running, the FPGA still plays normally but the attempt history is **not** saved anywhere permanent.

## Latest teammate heart revision incorporated (8 December 2026)

This complete archive is based on the GitHub `main` merge commit
[`30df1d9e8c263e9b6fea6409ee1c9b5457eda3e4`](https://github.com/FaxGrim/Chronomatron/commit/30df1d9e8c263e9b6fea6409ee1c9b5457eda3e4)
("Refine heart icons in VGA UI"). We retained the teammate's **10-column × 8-row**
heart bitmap, 24-pixel spacing, drawing origin `(520,14)`, and corresponding
video regression points. Those exact changes are applied to the newer LFSR
renderer rather than replacing it with the old static-ROM renderer. The video
testbench now connects `lives`, `failed_mask`, and timing ports and tests a full,
partially depleted, and empty heart display.

**Source of truth:** the GitHub merge was inspected; a `git pull` in your local
Windows folder does not expose unpushed local edits to this archive. If your
local `HEAD` is newer than the commit above, inspect the differences before
applying this package. Do not delete a teammate's local working changes.

## Applying this package to the GitHub clone

**The GitHub repository is not edited automatically by downloading this ZIP.** Extract this package separately, and only copy it into a **clean** Git clone on a separate feature branch. On Windows you can use:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\apply_to_repo.ps1 -RepoPath D:\GitHub\Chronomatron
```

The script checks for uncommitted changes and, by default, requires the exact reviewed GitHub merge commit. It creates `feature/lfsr-random-heart-merge`, copies the full new source tree, and removes the two obsolete static-ROM sources. If your clone contains newer commits, the script stops instead of overwriting them; review the newer changes first. It does **not** commit or push. Review and run Vivado before merging into `main`. The original uploaded archive predates some changes in the online repository, so review the diff with your teammates to avoid overwriting work they may have done in the meantime.

## Build with Vivado

1. Install Vivado including Artix-7 device support. Open Tcl Console with no existing Vivado project open.
2. Change to this folder and import the included Verilog, XDC and SystemVerilog tests:

   ```tcl
   cd {C:/path/to/Chronomatron}
   source scripts/create_project.tcl
   ```

3. Run **Generate Bitstream**. Device: `xc7a100tcsg324-1`; synthesis top: `chronomatron_top`; board input clock: 100 MHz; VGA raster 800×525 with 25 MHz-equivalent pixel enable.
4. Use **Hardware Manager → Open Target → Auto Connect → Program Device** and select `build/chronomatron.runs/impl_1/chronomatron_top.bit`.
5. Wire VGA to a VGA monitor. The same USB programming cable handles JTAG and scoreboard UART. Optionally connect a compatible Boot HID keyboard to USB HOST (J5).

Alternative batch commands (Vivado in PATH):

```sh
vivado -mode batch -source scripts/build.tcl
vivado -mode batch -source scripts/run_sim.tcl
```

`build.tcl` reports timing and utilization and checks for negative slack. Both bitstream generation and hardware verification **must be performed on the target machine**. Run testbenches first, especially after changing any timing parameter.

## Testbenches and module structure

- `rtl/chronomatron_top.v`: board wiring, SW15 mode, captured seed, keyboard+switch merge, LEDs, display outputs and UART.
- `rtl/sequence_rom.v`: ROM containing 8 × 16-bit fixed seeds.
- `rtl/sequence_generator.v`: 16-bit LFSR, level mixing and deterministic Fisher–Yates swaps.
- `rtl/game_fsm.v`, `rtl/game_states.vh`: menu, generation, waiting for clear switches, countdown, color playback, input, check, timeout outcomes and three lives.
- `rtl/input_debouncer.v`, `rtl/answer_buffer.v`, `rtl/answer_checker.v`: stable input events, 24-bit answer and 8-bit wrong-position mask.
- `rtl/clock_timer.v`, `rtl/vga_sync.v`, `rtl/game_renderer.v`, `rtl/font5x7.v`: timing, VGA and readable game display.
- `rtl/keyboard_controls.v`, `rtl/ps2_receiver.v`: optional USB Boot HID keyboard via board PS/2 bridge.
- `rtl/score_tracker.v`, `rtl/sevenseg_driver.v`: on-board streak/wins and 7-segment status.
- `rtl/uart_tx.v`, `rtl/score_uart_logger.v`: serial result protocol.
- `sim/tb_chronomatron.sv`: 64 fixed-mode levels, random seed reproducibility, wrong mask, timeout/3-lives, keyboard and LEDs.
- `sim/tb_video.sv`: VGA raster and rendering checks; `sim/tb_uart.sv`: 19-byte UART frame.
- `scripts/sequence_model.py`: independent reference algorithm for Python tools; `scripts/test_upgrade.py`: regression tests for solver/CSV and protocol.
- `docs/Chronomatron_FSM_State_Diagram.png` / `.svg`: FSM state machine diagram.
- `docs/Chronomatron_HDL_Module_Diagram.png` / `.svg`: HDL Module connectivity diagram.

## References and limitations

- [Digilent Nexys A7 Reference Manual](https://digilent.com/reference/_media/reference/programmable-logic/nexys-a7/nexys-a7_rm.pdf)
- [Digilent Nexys A7-100T Master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-A7-100T-Master.xdc)
- [Digilent Nexys A7 USB Keyboard reference](https://github.com/Digilent/Nexys-A7-100T-Keyboard)

FPGA game logic and LFSR sequence generator here are project-specific. Third-party references are documentation and pin/USB behavioral references. VGA and keyboard interoperability depends on the actual hardware. **No Vivado synthesis, timing closure, or real-board demo is claimed unless you have run them**; verify clock constraints, UART COM port, keyboard model, flash visibility, and all-state simulation before submitting. Use the instructions and code comments to explain each module during Q&A.
