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

    def test_board_io_constraints(self):
        s = (ROOT / "constraints" / "nexys_a7_100t.xdc").read_text()
        for index in range(16):
            self.assertIn(f"SW[{index}]",s)
        self.assertIn("PACKAGE_PIN V10",s)  # SW15
        self.assertIn("PACKAGE_PIN D4",s)  # UART bridge FPGA TX
        self.assertIn("UART_RXD_OUT",s)

    def test_pr2_heart_shape_and_video_ports(self):
        """Guard the teammate's merged heart revision against stale ZIP overwrite.

        Static regression: this does not replace the RTL video simulation.
        """
        video = (ROOT / "rtl" / "game_renderer.v").read_text()
        tb = (ROOT / "sim" / "tb_video.sv").read_text()
        expected_rows = (
            "0011001100", "0111111110", "1111111111",
            "0011111100", "0001111000", "0001111000",
        )
        for bits in set(expected_rows):
            self.assertIn("10'b" + bits, video)
        self.assertIn("wire [9:0] heart_dx = x - 10'd520", video)
        self.assertIn("wire [9:0] heart_dy = y - 10'd14", video)
        self.assertIn("heart_local_x < 20", video)
        self.assertIn("heart_slot < 3", video)
        for connection in (".lives(lives)", ".failed_mask(8'h0c)",
                           ".timed_out(1'b0)", ".input_left_ms(16'd15000)"):
            self.assertIn(connection, tb)
        for pixel in ("expect_pixel(524, 14, 12'hf45)",
                      "expect_pixel(542, 18, 12'h112)",
                      "expect_pixel(578, 18, 12'h556)",
                      "expect_pixel(530, 18, 12'h556)"):
            self.assertIn(pixel, tb)

    def test_no_led_answer_leak_and_readable_seed_number(self):
        top = (ROOT / "rtl" / "chronomatron_top.v").read_text()
        renderer = (ROOT / "rtl" / "game_renderer.v").read_text()
        self.assertNotIn("displayed_color_led", top)
        self.assertIn("wire [7:0] led_colors", top)
        self.assertIn("state == `CM_INPUT", top)
        self.assertIn("display_seed_number", top)
        self.assertIn("{display_seed, display_seed_number, level_number, streak", top)
        self.assertIn("frame_seed_number", renderer)
        self.assertIn("FIXED 0  SEED 0000", renderer)

    def test_solver_deadline_and_seed_numbering(self):
        for page in (ROOT / "solver" / "seed_solver.html", ROOT / "Chronomatron_Seed_Solver.html"):
            source = page.read_text(encoding="utf-8")
            self.assertIn("const INPUT_LIMIT=[15,15,15,15,15,15,15,15];", source)
            self.assertIn("index+1", source)
            self.assertIn("Fixed seed number (1–8", source)

    def test_source_refresh_when_reopening_vivado(self):
        script = (ROOT / "scripts" / "create_project.tcl").read_text()
        self.assertIn("open_project $chron_xpr", script)
        self.assertIn("Missing Verilog source", script)
        self.assertIn("get_files -quiet", script)
        self.assertIn("sequence_generator.v", script)
        self.assertIn("score_uart_logger.v", script)

    def test_game_timing_contract(self):
        self.assertEqual(COLOR_TIMES_MS, (1500, 1400, 1300, 1200, 1100, 1000, 800, 600))
        self.assertEqual(INPUT_LIMITS_MS, (15000,) * 8)
        for file in ("rtl/chronomatron_top.v", "rtl/game_fsm.v"):
            rtl = (ROOT / file).read_text()
            self.assertIn("INPUT_LIMIT_L1_MS = 15000", rtl)
            self.assertIn("INPUT_LIMIT_STEP_MS = 0", rtl)

if __name__ == "__main__":
    unittest.main(verbosity=2)
