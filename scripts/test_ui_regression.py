#!/usr/bin/env python3
"""Host-side visual-data and frame-sampling checks, NOT an RTL simulator."""
from pathlib import Path
import re
import unittest
from sequence_model import FIXED_SEEDS, COLOR_TIMES_MS, INPUT_LIMITS_MS, generate
ROOT=Path(__file__).resolve().parents[1]
RTL=ROOT/'rtl'
UI=(RTL/'prism_ui.vh').read_text()
RENDERER=(RTL/'game_renderer.v').read_text()
FSM=(RTL/'game_fsm.v').read_text()
TOP=(RTL/'chronomatron_top.v').read_text()
MAP=[int(x,16) for x in (RTL/'prism_map.mem').read_text().split()]
TILES=[int(x,16) for x in (RTL/'prism_tiles.mem').read_text().split()]
RAMP={int(i):int(v,16) for i,v in re.findall(r"MIRROR_RAMP_(\d+)=108'h([0-9a-f]+)",UI)}
TONE={int(i):int(t) for i,t in re.findall(r"8'd(\d+): design_color = mirror_tone_(\d+);",UI)}
STATIC={int(i):int(v,16) for i,v in re.findall(r"8'd(\d+): design_color = 12'h([0-9a-f]+);",UI)}
COLORS=(0xf43,0x47f,0xfe3,0x3d5,0xa5e,0xf83,0x3dc,0xf8c)

def tile_index(scene,x,y):
    """Coordinates in physical VGA pixels. Same map and ROM addressing as RTL."""
    ux,uy=x//2,y//2
    tile=MAP[scene*2048+(uy//8)*40+ux//8]
    return TILES[tile*64+(uy%8)*8+ux%8]

def mirror_pixel(index,color):
    return (RAMP[TONE[index]]>>(color*12))&0xfff

def timer_width(level,left):
    k=(70,80,93,112,140,186,280,559)[level]
    return 256 if left>=INPUT_LIMITS_MS[level] else min(256,left*k>>15)

class UIRegression(unittest.TestCase):
    def test_tile_and_logo_bounds(self):
        self.assertEqual(len(MAP),12*2048)
        self.assertEqual(len(TILES)%64,0)
        self.assertLess(max(MAP),len(TILES)//64)
        self.assertLessEqual(max(TILES),252)
        logo=[int(x,16) for x in (RTL/'prism_logo.mem').read_text().split()]
        self.assertEqual(len(logo),144*20)
        self.assertTrue(all(0<=x<8192 for x in logo))
        defined={int(i) for i in re.findall(r"8'd(\d+): design_color",UI)}
        self.assertTrue(set(TILES)<=defined)

    def test_actual_rom_palette_and_input_tiles(self):
        ix=tile_index(6,270,230)
        self.assertEqual(TONE[ix],8)
        self.assertEqual(tuple(mirror_pixel(ix,i) for i in range(8)),COLORS)
        self.assertEqual(tuple((RAMP[8]>>(i*12))&0xfff for i in range(8)),COLORS)
        for i,(x,y) in enumerate([(288,220),(386,220),(484,220),(582,220),(288,328),(386,328),(484,328),(582,328)]):
            entry=tile_index(7,x,y)
            self.assertEqual(STATIC[entry],COLORS[i])
        self.assertEqual(len({(mirror_pixel(ix,a),mirror_pixel(ix,b)) for a in range(8) for b in range(8) if a!=b}),56)

    def test_contiguous_frames_for_all_fixed_patterns(self):
        # 800*525/25MHz = 16,800 us. Count sampled frames in each color
        # interval for EVERY possible integer-microsecond frame phase.
        # Compute once per duration; permutations contain no repeated colors.
        frame_us=16800
        for level,duration_ms in enumerate(COLOR_TIMES_MS):
            width=duration_ms*1000
            for phase in range(frame_us):
                for pos in range(8):
                    first=(pos*width-phase+frame_us-1)//frame_us
                    after=((pos+1)*width-phase+frame_us-1)//frame_us
                    self.assertGreater(after-first,0)
            for seed in FIXED_SEEDS:
                seq=generate(seed,level)
                self.assertEqual(len(set(seq)),8)
                self.assertEqual(tuple(mirror_pixel(tile_index(6,270,230),i) for i in seq),tuple(COLORS[i] for i in seq))
        self.assertNotIn('CM_GAP',FSM+UI+RENDERER)
        self.assertIn("show_index <= show_index + 1'b1;",FSM)
        self.assertIn("remaining_ms <= color_ms;",FSM)

    def test_timer_bar_all_ms(self):
        for lv,limit in enumerate(INPUT_LIMITS_MS):
            self.assertEqual(timer_width(lv,0),0)
            self.assertEqual(timer_width(lv,limit),256)
            previous=0
            for ms in range(limit+1):
                value=timer_width(lv,ms)
                self.assertGreaterEqual(value,previous)
                self.assertLessEqual(value,256)
                self.assertLessEqual(abs(value-ms*256/limit),2.1)
                previous=value
            self.assertEqual(18+(timer_width(lv,limit)*284>>8),302)
            self.assertTrue(158<=18+(timer_width(lv,limit//2)*284>>8)<=162)
        self.assertIn("wire [17:0] bar_pixels",UI)
        self.assertIn("frame_left_ms >= bar_limit_ms",RENDERER)

    def test_frame_and_scoreboard_contract(self):
        self.assertIn("wire video_capture = (x == 10'd0 && y == 10'd480);",TOP)
        self.assertIn('.frame_end(video_capture)',TOP)
        self.assertIn('video_color <= show_color;',TOP)
        self.assertIn('video_index <= show_index;',TOP)
        self.assertIn('if (attempt_done) last_time_ms <= input_elapsed_ms;',TOP)
        self.assertIn('frame_last_time_ms <= last_time_ms;',RENDERER)
        self.assertIn('last_text, "S"',RENDERER)
        self.assertIn('title_logo_en_q2 && title_logo_q2[12]',RENDERER)
        self.assertIn('continuous_color_pixels',(ROOT/'sim/tb_video.sv').read_text())
        self.assertIn('verify_continuous_colors',(ROOT/'sim/tb_chronomatron.sv').read_text())

if __name__=='__main__': unittest.main(verbosity=2)
