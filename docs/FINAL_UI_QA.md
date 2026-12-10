# Final UI regression — 10 December 2026

Base: Final Ready To Extract package, including merged title screen at upstream commit `83f982f`. This is a local release artifact, not a new GitHub commit.

## Changes
- Removed the inter-color state and 180 ms interval entirely. `CM_SHOW` increments the position and reloads its color timer without leaving the state. Each stage still displays eight different colors, with the original per-color durations (1500, 1400, 1300, 1200, 1100, 1000, 800, 600 ms).
- Registered all VGA view inputs together in the 100 MHz domain, then latch the renderer view at x=0, y=480 (start of vertical blanking); the 25 MHz pixel-clock timing constraint is unchanged. This lets the character and color pipelines settle before the next visible frame. Actual setup/hold timing still requires implementation verification.
- Suppressed input-device notifications during countdown and memorization, while retaining them in the main menu and input phase.
- Explicitly widened timer-bar scaling arithmetic and clamped full-scale to the stage's deadline. The scoreboard's Last Time now uses a separate register for the most recent completed attempt, preserved when returning to the menu. Before any completed attempt it shows `---`.
- Gated the title logo output with its pipelined valid region. Preserved the title screen, Prism Silver artwork, hidden feature, input deadlines, existing seed generator, lives, error recap, keyboard, UART and other rules.
- Updated README, FSM diagram and HDL tests. The old GAP encoding is retired; other FSM encodings remain unchanged.

## Executed checks
- `python scripts/test_upgrade.py`: 18/18 PASS.
- `python scripts/test_ui_regression.py`: 5/5 PASS. Includes real memory asset bounds, 8 matching palette/input swatches, all 56 distinct directed color pairs, 64 fixed permutations, all 16,800 integer-microsecond VGA phase offsets for each stage, and timer-bar model checks for each millisecond of every deadline. Checks use Python models and static RTL contracts, not a compiled RTL simulation.
- The ROM preview is a reconstruction of the actual tile map and palette; it is not a photograph of a board or a simulated complete VGA waveform.

## Required before submitting
Run `vivado -mode batch -source scripts/run_sim.tcl` and `vivado -mode batch -source scripts/build.tcl`. The updated HDL testbenches check exact durations and continuous states, all 56 sampled color transitions, mid-frame stability, timer bar endpoints and persistent last time. Neither Vivado nor a compatible HDL simulator was available here; installation attempts failed. The new HDL tests were prepared but not executed. No claim is made that all bugs have been removed or timing closure has passed. Verify title/menu, all eight colors, input, recap/timeout, scoreboard and the hidden feature on the physical board. Check WNS/WHS >= 0, TNS/THS = 0, and no failing endpoints.
