# Chronomatron — LFSR + ROM upgrade review

This is a **candidate implementation** prepared from the previously delivered source package, compared against the `FaxGrim/Chronomatron` repo and the latest 7-page CPE222 Proposal. It does not assert that hardware behavior or Vivado timing have passed.

## Contract

- **SW15 = 0 Random**, **SW15 = 1 Fixed**. Random 16-bit value is sampled from a free-running counter when the Start event is accepted in the Seed Menu. A fixed value is selected via SW10–SW8 from an 8-row 16-bit ROM.
- Seed stays unchanged for the run and for same-seed retries. Each level has a separately derived deterministic 8-color permutation with no duplicates; Fixed Mode's 64 patterns are distinct.
- LFSR period 65535, nonzero level-mixed state, Fisher–Yates shuffle with rejection of out-of-range swap candidates.
- 3 hearts; a wrong or timed-out attempt loses one. A wrong result shows **all** differing positions, not only the first.
- Input countdown 15 seconds for every level (tunable). Display-color times remain 1500/1400/1300/1200/1100/1000/800/600 ms.
- A board-side UART writer emits one 19-byte CSV frame for each completed attempt, with result/time/mask/seed. PC-side logger persistently appends CSV and generates Excel History / Best Times sheets.
- LD0–LD7 stay OFF during color presentation (no answer leakage); they show the player's selected/used colors only while answering and on result screens. UI adds palette borders, labeled colors, n/8 progress and time remaining, switch-off prompt and success/fail flash.

## Verify before demo

1. Install/select Vivado. Run `source scripts/create_project.tcl`, `vivado -mode batch -source scripts/run_sim.tcl`, and `vivado -mode batch -source scripts/build.tcl`.
2. Resolve any HDL compile/synthesis issues, then check timing slack and actual board output. Hardware is the final source of truth.
3. Connect the programming/USB-UART cable, find its COM port, launch `scripts/scoreboard_logger.py`, and try a PASS and a TIMEOUT.
4. Copy the *captured* four-digit random Seed from the VGA to `solver/seed_solver.html` and confirm all 8 levels give the expected colors.
5. Verify the keyboard on the actual USB HOST port if using that feature. It is not necessary for switch-only gameplay.

## Notes on sources

The former static `data/patterns.csv` is archived in `docs/legacy_64_rom_patterns.csv`. It is **not valid** for the LFSR-based game and must not be used to grade it. `data/fixed_sequences.csv` and `scripts/sequence_model.py` represent the new contract.

User-facing feature status should be described as **implemented in source**, not as **confirmed functional on hardware**, until Vivado simulation, synthesis, and real-board testing are complete.
