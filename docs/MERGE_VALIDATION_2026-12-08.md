# Chronomatron — Heart UI merge and source review (2026-12-08)

## Baseline

GitHub repository: https://github.com/FaxGrim/Chronomatron

Reviewed `main` commit: `30df1d9e8c263e9b6fea6409ee1c9b5457eda3e4`
(merged PR #2, Refine heart icons in VGA UI).

Change compared with the previous `main` commit affected only:
- `rtl/game_renderer.v` — larger and repositioned heart sprites
- `sim/tb_video.sv` — updated heart-specific pixel expectations

## Integration

The latest teammate's heart renderer geometry was transferred to the LFSR/ROM
upgrade without reverting any new random-seed/timeout/UI work:
- 10-bit heart rows, 8 rows
- origin x=520 y=14, 24-pixel slots, 20-pixel sprite width
- three live/depleted hearts, synchronized with the renderer's frame snapshot
- dedicated `tb_video` pixel checks for full, two-heart and zero-heart states
- `tb_video` now explicitly connects the newer renderer's live-input ports

## Audit status

Run host regression: `python scripts/test_upgrade.py`.
Run generated vectors: `python scripts/generate_patterns.py --check`.
Run RTL simulation **with Vivado installed**: `vivado -mode batch -source scripts/run_sim.tcl`.
Run implementation on the target Vivado installation and examine timing report.

Host-side tests do NOT prove synthesis, physical VGA fidelity, keyboard compatibility,
or UART hardware performance. Vivado and Nexys A7 hardware were unavailable to the
packaging environment. Before merging, also inspect diff and have teammates test the
visual heart position, input edge cases, timeout, random seeds and Excel logger.

The package was built from a previous full upgrade archive and integrated with the
verified latest GitHub heart commit. It does not contain any unpushed local edits.
