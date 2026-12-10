#!/usr/bin/env python3
"""Host-side regression tests that require Python and optionally Node, not Vivado.

These tests verify the *reference algorithm* and the shipped offline solver,
not the FPGA bitstream. Run HDL testbenches separately in Vivado.
"""
from __future__ import annotations
import csv
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from sequence_model import FIXED_SEEDS, COLOR_TIMES_MS, INPUT_LIMITS_MS, generate, lfsr_step
from scoreboard_logger import append_frame, parse_frame


class ChronomatronUpgradeTests(unittest.TestCase):
    def test_lfsr_period(self):
        x = 1
        for step in range(1, 65536):
            x = lfsr_step(x)
            if x == 1:
                break
        self.assertEqual(step, 65535)

    def test_fixed_sequences_unique_and_complete(self):
        all_sequences = [generate(seed, lvl) for seed in FIXED_SEEDS for lvl in range(8)]
        self.assertEqual(len(all_sequences), 64)
        self.assertEqual(len(set(all_sequences)), 64)
        self.assertTrue(all(sorted(seq) == list(range(8)) for seq in all_sequences))

    def test_random_seeds_repeatable(self):
        for seed in [0, 1, 0x9E37, 0xFFFF, 0xA42F, 0x1357, *range(0, 16384, 113)]:
            for level in range(8):
                seq = generate(seed, level)
                self.assertEqual(seq, generate(seed, level))
                self.assertEqual(sorted(seq), list(range(8)))

    def test_fixed_csv_vectors(self):
        with (ROOT / "data" / "fixed_sequences.csv").open(newline="", encoding="utf-8") as source:
            records = list(csv.DictReader(source))
        self.assertEqual(len(records), 64)
        for row in records:
            seed = FIXED_SEEDS[int(row["seed_index"])]
            self.assertEqual(row["seed_hex"], f"{seed:04X}")
            level = int(row["level"]) - 1
            self.assertEqual(tuple(int(row[f"color{i}"]) for i in range(1,9)), generate(seed,level))

    def test_rom_values_and_salts(self):
        source = (ROOT / "rtl" / "sequence_rom.v").read_text()
        fixed = [int(n, 16) for n in re.findall(r"3'd\d+:\s*seed_value\s*=\s*16'h([0-9a-fA-F]{4})", source)]
        self.assertEqual(tuple(fixed), FIXED_SEEDS)
        generator = (ROOT / "rtl" / "sequence_generator.v").read_text()
        salts = [int(n, 16) for n in re.findall(r"3'd\d+:\s*level_salt\s*=\s*16'h([0-9a-fA-F]{4})", generator)]
        self.assertEqual(len(salts), 7)
        self.assertEqual(salts, [(0x9E37*(i+1)) & 0xFFFF for i in range(7)])
        self.assertIn("16'hf1b8", generator)

    @unittest.skipUnless(shutil.which("node"), "Node.js unavailable")
    def test_offline_js_solver_matches_python(self):
        script = r'''
const fs=require('fs'),vm=require('vm');
const html=fs.readFileSync(process.argv[1],'utf8');
const begin=html.indexOf('function lfsrStep(x)');
const end=html.indexOf('const els=', begin);
if(begin<0||end<0)throw Error('Missing JS LFSR functions');
const code=html.slice(begin,end);
const out=vm.runInNewContext(code+'; ['+[0,1,0x9E37,0xA42F,0xFFFF,0x1357,0xBEEF,0x47AF].map(seed=>
  `...[0,1,2,3,4,5,6,7].map(level=>generateSequence(${seed},level))`).join(',')+']');
console.log(JSON.stringify(out));
'''
        result = subprocess.run(["node", "-e", script, str(ROOT / "solver" / "seed_solver.html")],
                                check=True, capture_output=True, text=True)
        js_seq = json.loads(result.stdout)
        py_seq = [list(generate(seed, lvl)) for seed in [0,1,0x9E37,0xA42F,0xFFFF,0x1357,0xBEEF,0x47AF] for lvl in range(8)]
        self.assertEqual(js_seq, py_seq)

    def test_logger_protocol_and_persistence(self):
        self.assertEqual(parse_frame("A42F,R,5,W,1234,0C").wrong_positions, "3, 4")
        self.assertEqual(parse_frame("1357,F,1,P,002F,00").answer_time_ms, 47)
        self.assertIsNone(parse_frame("1357,F,1,P,002F,01"))
        self.assertIsNone(parse_frame("invalid"))
        with tempfile.TemporaryDirectory() as tmp:
            csv_path = Path(tmp) / "history.csv"
            xlsx = Path(tmp) / "history.xlsx"
            for row in ("1357,F,1,P,002F,00", "A42F,R,5,W,1234,0C", "A42F,R,5,T,3A98,00"):
                self.assertTrue(append_frame(row, csv_path, xlsx))
            with csv_path.open(newline="",encoding="utf-8") as source:
                rows = list(csv.DictReader(source))
            self.assertEqual(len(rows), 3)
            self.assertEqual(rows[1]["wrong_positions"], "3, 4")
            from openpyxl import load_workbook
            wb = load_workbook(xlsx, read_only=True)
            self.assertEqual(wb.sheetnames, ["History","Best Times"])
            self.assertEqual(wb["History"].max_row, 4)
            self.assertEqual(wb["Best Times"].max_row, 2)

    def test_long_uart_record_and_legacy_compatibility(self):
        self.assertEqual(parse_frame("1357,F,1,T,1D4C0,00").answer_time_ms, 120000)
        self.assertEqual(parse_frame("1357,F,2,P,186A0,00").answer_time_ms, 100000)
        self.assertEqual(parse_frame("1357,F,1,P,FFFF,00").answer_time_ms, 65535)
        self.assertIsNone(parse_frame("1357,F,1,T,20000,00"))
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "history.csv"
            xlsx = Path(tmp) / "history.xlsx"
            self.assertTrue(append_frame("1357,F,1,T,1D4C0,00", path, xlsx))
            self.assertTrue(append_frame("1357,F,2,P,186A0,00", path, xlsx))
            with path.open(newline="", encoding="utf-8") as source:
                self.assertEqual([int(row["answer_time_ms"]) for row in csv.DictReader(source)], [120000,100000])
            from openpyxl import load_workbook
            book = load_workbook(xlsx, read_only=True)
            self.assertEqual(book["History"].cell(2,6).value, 120000)
            self.assertEqual(book["Best Times"].cell(2,4).value, 100000)
            book.close()

    def test_board_io_constraints(self):
        s = (ROOT / "constraints" / "nexys_a7_100t.xdc").read_text()
        for index in range(16):
            self.assertIn(f"SW[{index}]",s)
        self.assertIn("PACKAGE_PIN V10",s)  # SW15
        self.assertIn("PACKAGE_PIN D4",s)  # UART bridge FPGA TX
        self.assertIn("UART_RXD_OUT",s)

    def test_prism_silver_video_sources(self):
        video = (ROOT / "rtl" / "game_renderer.v").read_text()
        tb = (ROOT / "sim" / "tb_video.sv").read_text()
        include = (ROOT / "rtl" / "prism_ui.vh").read_text()
        for bits in ("0011001100", "0111111110", "1111111111", "0011111100", "0001111000"):
            self.assertIn("10'b" + bits, video)
        for asset in ("prism_map.mem", "prism_tiles.mem", "prism_logo.mem"):
            self.assertTrue((ROOT / "rtl" / asset).stat().st_size > 0)
            self.assertIn(asset, video + include)
        for connection in (".lives(lives)", ".failed_mask(failed_in)", ".timed_out(timeout_in)", ".input_left_ms(left_in)"):
            self.assertIn(connection, tb)
        self.assertIn("vga_output_regression", tb)
        self.assertIn("12'hf56", tb)
        self.assertIn("12'h435", tb)
        self.assertIn("level_name(frame_level)", include)

    def test_no_led_answer_leak_and_readable_seed_number(self):
        top = (ROOT / "rtl" / "chronomatron_top.v").read_text()
        renderer = (ROOT / "rtl" / "game_renderer.v").read_text()
        self.assertNotIn("displayed_color_led", top)
        self.assertIn("wire [7:0] led_colors", top)
        self.assertIn("state == `CM_INPUT", top)
        self.assertIn("display_seed_number", top)
        self.assertIn("{display_seed, display_seed_number, level_number, streak", top)
        self.assertIn("frame_seed_number", renderer)
        self.assertIn('"SEED MODE: FIXED ", digit(frame_seed_number)', renderer)

    def test_solver_deadline_and_seed_numbering(self):
        for page in (ROOT / "solver" / "seed_solver.html", ROOT / "Chronomatron_Seed_Solver.html"):
            source = page.read_text(encoding="utf-8")
            self.assertIn("const INPUT_LIMIT=[120,105,90,75,60,45,30,15];", source)
            self.assertIn("index+1", source)
            self.assertIn("Fixed seed number (1–8", source)

    def test_source_refresh_when_reopening_vivado(self):
        script = (ROOT / "scripts" / "create_project.tcl").read_text()
        self.assertIn("open_project $chron_xpr", script)
        self.assertIn("Missing Verilog source", script)
        self.assertIn("get_files -quiet", script)
        self.assertIn("sequence_generator.v", script)
        self.assertIn("score_uart_logger.v", script)

    def test_pipeline_decimal_conversion_reference(self):
        # Exhaustive reference check of the RTL's compare/subtract weights.
        # This tests the arithmetic model, not actual HDL simulation.
        weights = (100000,80000,40000,20000,10000,8000,4000,2000,1000)
        for ms in range(1 << 17):
            for rounding in (0,999):
                remain, bcd = ms+rounding, 0
                for i, weight in enumerate(weights):
                    if remain >= weight:
                        remain -= weight
                        bcd |= 1 << (8-i)
                result = ((bcd>>8)&1)*100 + ((bcd>>4)&15)*10 + (bcd&15)
                if result != (ms+rounding)//1000:
                    self.fail(f"bad conversion for {ms} rounding {rounding}")

    def test_pipeline_wrong_position_reference(self):
        for mask in range(256):
            text = " "*16
            for i in range(7,-1,-1):
                if mask & (1<<i):
                    text = str(i+1)+" "+text[:14]
            self.assertEqual(text.strip().split(),
                             [str(i+1) for i in range(8) if mask&(1<<i)])

    def test_warning_cleanup_static(self):
        top = (ROOT / "rtl" / "chronomatron_top.v").read_text()
        renderer = (ROOT / "rtl" / "game_renderer.v").read_text()
        self.assertLess(top.index("wire [3:0] state;"), top.index("if (fsm_start && (state"))
        for name in ("rtl/game_fsm.v", "rtl/answer_checker.v", "rtl/chronomatron_top.v", "rtl/game_renderer.v"):
            source = (ROOT / name).read_text()
            self.assertNotIn("failed_at", source)
            self.assertNotIn("wrong_position", source)
        self.assertNotIn("heart_dx /",renderer)
        self.assertNotIn("wrong_slot*8",renderer)
        self.assertIn("chronomatron_ms_text",renderer)
        self.assertIn("top_l_line <= top_l_next",renderer)
        self.assertNotIn("toast_line", renderer)
        self.assertNotIn('KEEP = "TRUE"', top)
        self.assertIn("BUFG pixel_clock_buffer", top)
        self.assertIn("pixel_clock_buffer/O", (ROOT / "constraints" / "nexys_a7_100t.xdc").read_text())

    def test_hidden_view_isolation_contract(self):
        top = (ROOT / "rtl" / "chronomatron_top.v").read_text()
        video = (ROOT / "rtl" / "game_renderer.v").read_text()
        tb = (ROOT / "sim" / "tb_chronomatron.sv").read_text()
        self.assertIn("SECRET_HOLD_MS = 2000", top)
        self.assertIn("secret_release_required", top)
        self.assertIn("secret_eligible = state == `CM_MENU", top)
        self.assertIn("&& !secret_enter) : start", top)
        self.assertIn("egg_frame ? s2_base", video)
        self.assertIn("!title_active", top)
        self.assertIn("Enter must dismiss the title", tb)
        self.assertIn("frame_anim[5:3]", video)
        self.assertIn("Hidden view leaked into gameplay", tb)
        self.assertIn("PACKAGE_PIN M18", (ROOT / "constraints" / "nexys_a7_100t.xdc").read_text())

    def test_game_timing_contract(self):
        self.assertEqual(COLOR_TIMES_MS, (1500, 1400, 1300, 1200, 1100, 1000, 800, 600))
        self.assertEqual(INPUT_LIMITS_MS, (120000,105000,90000,75000,60000,45000,30000,15000))
        for file in ("rtl/chronomatron_top.v", "rtl/game_fsm.v"):
            rtl = (ROOT / file).read_text()
            self.assertIn("INPUT_LIMIT_L1_MS = 17'd120000", rtl)
            self.assertIn("INPUT_LIMIT_STEP_MS = 17'd15000", rtl)

if __name__ == "__main__":
    unittest.main(verbosity=2)
