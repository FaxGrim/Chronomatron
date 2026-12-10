// The design uses 320x240 logical pixels with 8x8 shared tiles.
// Tile address and pixel index occupy the first two VGA pipeline stages.
wire [8:0] ux=x[9:1], uy=y[9:1];
localparam [3:0] MEMORY=6, INPUT_SCREEN=7, RECAP=8, TIMEOUT_SCREEN=9, COUNT_IN=10, SECONDARY=11;
reg [3:0] scene;
always @* begin
    case (frame_state)
        `CM_MENU: scene = frame_menu_view==0 ? {1'b0,frame_menu_cursor,beat} : SECONDARY;
        `CM_SHOW: scene=MEMORY;
        `CM_INPUT, `CM_CHECK: scene=INPUT_SCREEN;
        `CM_WRONG: scene=frame_timeout ? TIMEOUT_SCREEN : RECAP;
        `CM_COUNTDOWN: scene=COUNT_IN;
        default: scene=SECONDARY;
    endcase
end
wire toast_area = toast_visible && x>=248 && x<392 && y>=46 && y<68;
wire retry_screen = frame_state==`CM_RETRY_INPUT;
wire keep_mirror = retry_screen && x>=288 && x<352 && y>=34;
wire use_design = !frame_title_active && !toast_area &&
    (scene!=SECONDARY || (y<64 && !keep_mirror) || (y>=460 && !retry_screen));
reg design1, design2;
reg [5:0] offset1;
reg [8:0] pixel_x1, pixel_x2;
reg board_area1,board_area2;
reg board_bit1,board_bit2;
wire [11:0] board_bits=board_icon_row(y[2:0]);
always @(posedge clk) begin
    board_area1<=!frame_keyboard && ux>=200 && ux<210 && uy>=5 && uy<12;
    board_area2<=board_area1;
    board_bit1<=x>=400 && x<412 && y>=8 && y<16 && board_bits[11-(x-400)];
    board_bit2<=board_bit1;
end
// Explicit product width: 256 * 284 = 72704, which needs 17 bits.
wire [17:0] bar_pixels = timer_bar_w * 18'd284;
wire [8:0] bar_end = 9'd18 + bar_pixels[16:8];
(* rom_style="block" *) reg [11:0] tile_map [0:24575];
(* rom_style="block" *) reg [7:0] tile_pixels [0:229567];
initial begin
    $readmemh("prism_map.mem",tile_map);
    $readmemh("prism_tiles.mem",tile_pixels);
end
reg [11:0] tile1;
reg [7:0] color2;
wire [10:0] map_offset = uy[8:3]*11'd40 + ux[8:3];
always @(posedge clk) begin
    tile1 <= tile_map[{scene,map_offset}];
    offset1 <= {uy[2:0],ux[2:0]};
    color2 <= tile_pixels[{tile1,offset1}];
    pixel_x1 <= ux;
    pixel_x2 <= pixel_x1;
    design1 <= use_design;
    design2 <= design1;
end
// The gameplay ball always uses the captured color ID, with no neutral gap.
wire [3:0] mirror_id = {1'b0,frame_color};
localparam [107:0] MIRROR_RAMP_0=108'h112112112112112112112112112;
wire [11:0] mirror_tone_0=MIRROR_RAMP_0[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_1=108'h234424134422324133432224422;
wire [11:0] mirror_tone_1=MIRROR_RAMP_1[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_2=108'h345535245532425243552236522;
wire [11:0] mirror_tone_2=MIRROR_RAMP_2[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_3=108'h456646256642426253662237622;
wire [11:0] mirror_tone_3=MIRROR_RAMP_3[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_4=108'h568847277842538273872248822;
wire [11:0] mirror_tone_4=MIRROR_RAMP_4[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_5=108'h67995828895363928499334a933;
wire [11:0] mirror_tone_5=MIRROR_RAMP_5[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_6=108'h78ab692a9b6374b2a4ba335bb33;
wire [11:0] mirror_tone_6=MIRROR_RAMP_6[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_7=108'h89bd7a3bad7394c3b5dc346dd43;
wire [11:0] mirror_tone_7=MIRROR_RAMP_7[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_8=108'h9acf8c3dcf83a5e3d5fe347ff43;
wire [11:0] mirror_tone_8=MIRROR_RAMP_8[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_9=108'habdf9c4dcf94b6e4d6fe458ff54;
wire [11:0] mirror_tone_9=MIRROR_RAMP_9[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_10=108'hbcefad6ddfa6b7e6d7fe669ff66;
wire [11:0] mirror_tone_10=MIRROR_RAMP_10[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_11=108'hcdefad7edfa7c8e7e8fe78aff87;
wire [11:0] mirror_tone_11=MIRROR_RAMP_11[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_12=108'hdeffbd9edfb9cae9eafe99bff99;
wire [11:0] mirror_tone_12=MIRROR_RAMP_12[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_13=108'heeffdebeefdbdcfbecffbbcffbb;
wire [11:0] mirror_tone_13=MIRROR_RAMP_13[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_14=108'hffffeedfefededfdfdffdddffdd;
wire [11:0] mirror_tone_14=MIRROR_RAMP_14[mirror_id*12 +: 12];
localparam [107:0] MIRROR_RAMP_15=108'hfffffffffffffffffffffffffff;
wire [11:0] mirror_tone_15=MIRROR_RAMP_15[mirror_id*12 +: 12];
reg [11:0] design_color;
always @* begin
    case (color2)
        8'd0: design_color = 12'h112;
        8'd1: design_color = 12'h9ba;
        8'd2: design_color = 12'h223;
        8'd3: design_color = 12'h99a;
        8'd4: design_color = 12'h334;
        8'd5: design_color = frame_lives > 0 ? 12'hf56 : 12'h435;
        8'd6: design_color = frame_lives > 0 ? 12'hfad : 12'h657;
        8'd7: design_color = frame_lives > 1 ? 12'hf56 : 12'h435;
        8'd8: design_color = frame_lives > 1 ? 12'hfad : 12'h657;
        8'd9: design_color = frame_lives > 2 ? 12'hf56 : 12'h435;
        8'd10: design_color = frame_lives > 2 ? 12'hfad : 12'h657;
        8'd11: design_color = frame_lives > 0 ? 12'hc34 : 12'h435;
        8'd12: design_color = frame_lives > 1 ? 12'hc34 : 12'h435;
        8'd13: design_color = frame_lives > 2 ? 12'hc34 : 12'h435;
        8'd14: design_color = 12'h445;
        8'd15: design_color = 12'h123;
        8'd16: design_color = 12'h789;
        8'd17: design_color = 12'h668;
        8'd18: design_color = 12'hfdf;
        8'd19: design_color = 12'h97c;
        8'd20: design_color = 12'h447;
        8'd21: design_color = 12'h234;
        8'd22: design_color = 12'h667;
        8'd23: design_color = 12'hfff;
        8'd24: design_color = 12'hbce;
        8'd25: design_color = 12'h438;
        8'd26: design_color = 12'hc9d;
        8'd27: design_color = 12'h557;
        8'd28: design_color = 12'h95a;
        8'd29: design_color = 12'h346;
        8'd30: design_color = 12'heef;
        8'd31: design_color = 12'h679;
        8'd32: design_color = 12'h9ac;
        8'd33: design_color = 12'habd;
        8'd34: design_color = 12'hdef;
        8'd35: design_color = 12'hcde;
        8'd36: design_color = 12'hacd;
        8'd37: design_color = 12'h89b;
        8'd38: design_color = 12'h456;
        8'd39: design_color = 12'h78a;
        8'd40: design_color = 12'h568;
        8'd41: design_color = 12'h65a;
        8'd42: design_color = 12'h235;
        8'd43: design_color = 12'hefe;
        8'd44: design_color = 12'h436;
        8'd45: design_color = 12'he58;
        8'd46: design_color = 12'h325;
        8'd47: design_color = 12'h147;
        8'd48: design_color = 12'hdde;
        8'd49: design_color = 12'h779;
        8'd50: design_color = 12'h39b;
        8'd51: design_color = 12'h547;
        8'd52: design_color = 12'h9ab;
        8'd53: design_color = 12'heff;
        8'd54: design_color = 12'habc;
        8'd55: design_color = 12'hbcd;
        8'd56: design_color = 12'h89a;
        8'd57: design_color = 12'h778;
        8'd58: design_color = 12'h6cd;
        8'd59: design_color = 12'h758;
        8'd60: design_color = 12'ha9a;
        8'd61: design_color = 12'hb98;
        8'd62: design_color = 12'hdcb;
        8'd63: design_color = 12'hfed;
        8'd64: design_color = 12'h99b;
        8'd65: design_color = 12'h543;
        8'd66: design_color = 12'h979;
        8'd67: design_color = 12'ha98;
        8'd68: design_color = 12'h556;
        8'd69: design_color = 12'hfb7;
        8'd70: design_color = 12'h965;
        8'd71: design_color = 12'hf9a;
        8'd72: design_color = 12'h169;
        8'd73: design_color = 12'hca9;
        8'd74: design_color = 12'hedc;
        8'd75: design_color = 12'hbbc;
        8'd76: design_color = 12'h102;
        8'd77: design_color = 12'h335;
        8'd78: design_color = 12'h768;
        8'd79: design_color = 12'h537;
        8'd80: design_color = 12'hedf;
        8'd81: design_color = 12'h224;
        8'd82: design_color = 12'h113;
        8'd83: design_color = 12'h324;
        8'd84: design_color = 12'h526;
        8'd85: design_color = 12'h889;
        8'd86: design_color = 12'h124;
        8'd87: design_color = 12'h214;
        8'd88: design_color = 12'h725;
        8'd89: design_color = 12'h213;
        8'd90: design_color = mirror_tone_14;
        8'd91: design_color = mirror_tone_5;
        8'd92: design_color = mirror_tone_9;
        8'd93: design_color = mirror_tone_12;
        8'd94: design_color = mirror_tone_11;
        8'd95: design_color = mirror_tone_13;
        8'd96: design_color = mirror_tone_8;
        8'd97: design_color = mirror_tone_10;
        8'd98: design_color = mirror_tone_3;
        8'd99: design_color = mirror_tone_7;
        8'd100: design_color = mirror_tone_6;
        8'd101: design_color = 12'h246;
        8'd102: design_color = 12'h135;
        8'd103: design_color = 12'h367;
        8'd104: design_color = 12'h425;
        8'd105: design_color = mirror_tone_15;
        8'd106: design_color = mirror_tone_4;
        8'd107: design_color = 12'h535;
        8'd108: design_color = 12'hbbd;
        8'd109: design_color = 12'h326;
        8'd110: design_color = 12'h754;
        8'd111: design_color = 12'h647;
        8'd112: design_color = 12'h746;
        8'd113: design_color = 12'h533;
        8'd114: design_color = 12'h59a;
        8'd115: design_color = 12'hc58;
        8'd116: design_color = 12'h847;
        8'd117: design_color = 12'h001;
        8'd118: design_color = frame_show_index > 0 ? 12'h556 : (frame_show_index == 0 && frame_state == `CM_SHOW) ? 12'hedf : 12'h223;
        8'd119: design_color = frame_show_index > 1 ? 12'h556 : (frame_show_index == 1 && frame_state == `CM_SHOW) ? 12'hedf : 12'h223;
        8'd120: design_color = frame_show_index > 2 ? 12'h556 : (frame_show_index == 2 && frame_state == `CM_SHOW) ? 12'hedf : 12'h223;
        8'd121: design_color = frame_show_index > 3 ? 12'h556 : (frame_show_index == 3 && frame_state == `CM_SHOW) ? 12'hedf : 12'h223;
        8'd122: design_color = frame_show_index > 4 ? 12'h556 : (frame_show_index == 4 && frame_state == `CM_SHOW) ? 12'hedf : 12'h223;
        8'd123: design_color = frame_show_index > 5 ? 12'h556 : (frame_show_index == 5 && frame_state == `CM_SHOW) ? 12'hedf : 12'h223;
        8'd124: design_color = frame_show_index > 6 ? 12'h556 : (frame_show_index == 6 && frame_state == `CM_SHOW) ? 12'hedf : 12'h223;
        8'd125: design_color = frame_show_index > 7 ? 12'h556 : (frame_show_index == 7 && frame_state == `CM_SHOW) ? 12'hedf : 12'h223;
        8'd126: design_color = 12'hccd;
        8'd127: design_color = 12'hffe;
        8'd128: design_color = pixel_x2 < bar_end ? 12'hbec : 12'h445;
        8'd129: design_color = pixel_x2 < bar_end ? 12'h7ba : 12'h445;
        8'd130: design_color = 12'hf43;
        8'd131: design_color = 12'hfba;
        8'd132: design_color = frame_used[0] ? 12'h112 : 12'hf43;
        8'd133: design_color = 12'h47f;
        8'd134: design_color = 12'hbcf;
        8'd135: design_color = frame_used[1] ? 12'h112 : 12'h47f;
        8'd136: design_color = 12'hfe3;
        8'd137: design_color = 12'hffa;
        8'd138: design_color = frame_used[2] ? 12'h112 : 12'hfe3;
        8'd139: design_color = 12'h3d5;
        8'd140: design_color = 12'haeb;
        8'd141: design_color = frame_used[3] ? 12'h112 : 12'h3d5;
        8'd142: design_color = 12'ha33;
        8'd143: design_color = 12'h35a;
        8'd144: design_color = 12'ha93;
        8'd145: design_color = 12'h394;
        8'd146: design_color = 12'ha5e;
        8'd147: design_color = 12'hdbf;
        8'd148: design_color = frame_used[4] ? 12'h112 : 12'ha5e;
        8'd149: design_color = 12'hf83;
        8'd150: design_color = 12'hfca;
        8'd151: design_color = frame_used[5] ? 12'h112 : 12'hf83;
        8'd152: design_color = 12'h3dc;
        8'd153: design_color = 12'haee;
        8'd154: design_color = frame_used[6] ? 12'h112 : 12'h3dc;
        8'd155: design_color = 12'hf8c;
        8'd156: design_color = 12'hfce;
        8'd157: design_color = frame_used[7] ? 12'h112 : 12'hf8c;
        8'd158: design_color = 12'h749;
        8'd159: design_color = 12'ha63;
        8'd160: design_color = 12'h398;
        8'd161: design_color = 12'ha68;
        8'd162: design_color = frame_answer_count > 0 ? 12'h9ca : 12'h556;
        8'd163: design_color = frame_answer_count > 1 ? 12'h9ca : 12'h556;
        8'd164: design_color = frame_answer_count > 2 ? 12'h9ca : 12'h556;
        8'd165: design_color = frame_answer_count > 3 ? 12'h9ca : 12'h556;
        8'd166: design_color = frame_answer_count > 4 ? 12'h9ca : 12'h556;
        8'd167: design_color = frame_answer_count > 5 ? 12'h9ca : 12'h556;
        8'd168: design_color = frame_answer_count > 6 ? 12'h9ca : 12'h556;
        8'd169: design_color = frame_answer_count > 7 ? 12'h9ca : 12'h556;
        8'd170: design_color = 12'hd89;
        8'd171: design_color = 12'hfef;
        8'd172: design_color = (!frame_timeout && frame_failed_mask[0]) ? 12'he78 : 12'h667;
        8'd173: design_color = (!frame_timeout && frame_failed_mask[1]) ? 12'he78 : 12'h667;
        8'd174: design_color = (!frame_timeout && frame_failed_mask[2]) ? 12'he78 : 12'h667;
        8'd175: design_color = (!frame_timeout && frame_failed_mask[3]) ? 12'he78 : 12'h667;
        8'd176: design_color = (!frame_timeout && frame_failed_mask[4]) ? 12'he78 : 12'h667;
        8'd177: design_color = (!frame_timeout && frame_failed_mask[5]) ? 12'he78 : 12'h667;
        8'd178: design_color = (!frame_timeout && frame_failed_mask[6]) ? 12'he78 : 12'h667;
        8'd179: design_color = (!frame_timeout && frame_failed_mask[7]) ? 12'he78 : 12'h667;
        8'd180: design_color = (!frame_timeout && frame_failed_mask[0]) ? 12'h423 : 12'h334;
        8'd181: design_color = (!frame_timeout && frame_failed_mask[1]) ? 12'h423 : 12'h334;
        8'd182: design_color = (!frame_timeout && frame_failed_mask[2]) ? 12'h423 : 12'h334;
        8'd183: design_color = (!frame_timeout && frame_failed_mask[3]) ? 12'h423 : 12'h334;
        8'd184: design_color = (!frame_timeout && frame_failed_mask[4]) ? 12'h423 : 12'h334;
        8'd185: design_color = (!frame_timeout && frame_failed_mask[5]) ? 12'h423 : 12'h334;
        8'd186: design_color = (!frame_timeout && frame_failed_mask[6]) ? 12'h423 : 12'h334;
        8'd187: design_color = (!frame_timeout && frame_failed_mask[7]) ? 12'h423 : 12'h334;
        8'd188: design_color = frame_submitted_count > 0 ? palette(frame_submitted_answer[0 +: 3]) : 12'h223;
        8'd189: design_color = frame_submitted_count > 1 ? palette(frame_submitted_answer[3 +: 3]) : 12'h223;
        8'd190: design_color = frame_submitted_count > 2 ? palette(frame_submitted_answer[6 +: 3]) : 12'h223;
        8'd191: design_color = frame_submitted_count > 3 ? palette(frame_submitted_answer[9 +: 3]) : 12'h223;
        8'd192: design_color = frame_submitted_count > 4 ? palette(frame_submitted_answer[12 +: 3]) : 12'h223;
        8'd193: design_color = frame_submitted_count > 5 ? palette(frame_submitted_answer[15 +: 3]) : 12'h223;
        8'd194: design_color = frame_submitted_count > 6 ? palette(frame_submitted_answer[18 +: 3]) : 12'h223;
        8'd195: design_color = frame_submitted_count > 7 ? palette(frame_submitted_answer[21 +: 3]) : 12'h223;
        8'd196: design_color = frame_timeout ? 12'h334 : frame_failed_mask[0] ? 12'h423 : 12'h334;
        8'd197: design_color = frame_timeout ? 12'h334 : frame_failed_mask[0] ? 12'hf89 : 12'h334;
        8'd198: design_color = frame_timeout ? 12'h334 : frame_failed_mask[0] ? 12'h423 : 12'h9ca;
        8'd199: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[0] ? 12'h423 : 12'h9ca;
        8'd200: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[0] ? 12'hf89 : 12'h9ca;
        8'd201: design_color = frame_timeout ? 12'h334 : frame_failed_mask[0] ? 12'hf89 : 12'h9ca;
        8'd202: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[0] ? 12'h423 : 12'h334;
        8'd203: design_color = frame_timeout ? 12'h334 : frame_failed_mask[1] ? 12'h423 : 12'h334;
        8'd204: design_color = frame_timeout ? 12'h334 : frame_failed_mask[1] ? 12'hf89 : 12'h334;
        8'd205: design_color = frame_timeout ? 12'h334 : frame_failed_mask[1] ? 12'h423 : 12'h9ca;
        8'd206: design_color = frame_timeout ? 12'h334 : frame_failed_mask[1] ? 12'hf89 : 12'h9ca;
        8'd207: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[1] ? 12'h423 : 12'h9ca;
        8'd208: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[1] ? 12'hf89 : 12'h9ca;
        8'd209: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[1] ? 12'h423 : 12'h334;
        8'd210: design_color = frame_timeout ? 12'h334 : frame_failed_mask[2] ? 12'h423 : 12'h334;
        8'd211: design_color = frame_timeout ? 12'h334 : frame_failed_mask[2] ? 12'hf89 : 12'h334;
        8'd212: design_color = frame_timeout ? 12'h334 : frame_failed_mask[2] ? 12'h423 : 12'h9ca;
        8'd213: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[2] ? 12'h423 : 12'h9ca;
        8'd214: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[2] ? 12'hf89 : 12'h9ca;
        8'd215: design_color = frame_timeout ? 12'h334 : frame_failed_mask[2] ? 12'hf89 : 12'h9ca;
        8'd216: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[2] ? 12'h423 : 12'h334;
        8'd217: design_color = frame_timeout ? 12'h334 : frame_failed_mask[3] ? 12'h423 : 12'h334;
        8'd218: design_color = frame_timeout ? 12'h334 : frame_failed_mask[3] ? 12'hf89 : 12'h334;
        8'd219: design_color = frame_timeout ? 12'h334 : frame_failed_mask[3] ? 12'h423 : 12'h9ca;
        8'd220: design_color = frame_timeout ? 12'h334 : frame_failed_mask[3] ? 12'hf89 : 12'h9ca;
        8'd221: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[3] ? 12'h423 : 12'h9ca;
        8'd222: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[3] ? 12'hf89 : 12'h9ca;
        8'd223: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[3] ? 12'h423 : 12'h334;
        8'd224: design_color = frame_timeout ? 12'h334 : frame_failed_mask[4] ? 12'h423 : 12'h334;
        8'd225: design_color = frame_timeout ? 12'h334 : frame_failed_mask[4] ? 12'hf89 : 12'h334;
        8'd226: design_color = frame_timeout ? 12'h334 : frame_failed_mask[4] ? 12'h423 : 12'h9ca;
        8'd227: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[4] ? 12'h423 : 12'h9ca;
        8'd228: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[4] ? 12'hf89 : 12'h9ca;
        8'd229: design_color = frame_timeout ? 12'h334 : frame_failed_mask[4] ? 12'hf89 : 12'h9ca;
        8'd230: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[4] ? 12'h423 : 12'h334;
        8'd231: design_color = frame_timeout ? 12'h334 : frame_failed_mask[5] ? 12'h423 : 12'h334;
        8'd232: design_color = frame_timeout ? 12'h334 : frame_failed_mask[5] ? 12'hf89 : 12'h334;
        8'd233: design_color = frame_timeout ? 12'h334 : frame_failed_mask[5] ? 12'h423 : 12'h9ca;
        8'd234: design_color = frame_timeout ? 12'h334 : frame_failed_mask[5] ? 12'hf89 : 12'h9ca;
        8'd235: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[5] ? 12'h423 : 12'h9ca;
        8'd236: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[5] ? 12'hf89 : 12'h9ca;
        8'd237: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[5] ? 12'h423 : 12'h334;
        8'd238: design_color = frame_timeout ? 12'h334 : frame_failed_mask[6] ? 12'h423 : 12'h334;
        8'd239: design_color = frame_timeout ? 12'h334 : frame_failed_mask[6] ? 12'hf89 : 12'h334;
        8'd240: design_color = frame_timeout ? 12'h334 : frame_failed_mask[6] ? 12'h423 : 12'h9ca;
        8'd241: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[6] ? 12'h423 : 12'h9ca;
        8'd242: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[6] ? 12'hf89 : 12'h9ca;
        8'd243: design_color = frame_timeout ? 12'h334 : frame_failed_mask[6] ? 12'hf89 : 12'h9ca;
        8'd244: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[6] ? 12'h423 : 12'h334;
        8'd245: design_color = frame_timeout ? 12'h334 : frame_failed_mask[7] ? 12'h423 : 12'h334;
        8'd246: design_color = frame_timeout ? 12'h334 : frame_failed_mask[7] ? 12'hf89 : 12'h334;
        8'd247: design_color = frame_timeout ? 12'h334 : frame_failed_mask[7] ? 12'h423 : 12'h9ca;
        8'd248: design_color = frame_timeout ? 12'h334 : frame_failed_mask[7] ? 12'hf89 : 12'h9ca;
        8'd249: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[7] ? 12'h423 : 12'h9ca;
        8'd250: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[7] ? 12'hf89 : 12'h9ca;
        8'd251: design_color = frame_timeout ? 12'hbbc : frame_failed_mask[7] ? 12'h423 : 12'h334;
        8'd252: design_color = 12'hdb9;
        default: design_color=12'h112;
    endcase
end
wire [31:0] seed_letters={hex_digit(frame_seed[15:12]),hex_digit(frame_seed[11:8]),hex_digit(frame_seed[7:4]),hex_digit(frame_seed[3:0])};
wire [23:0] win_letters={digit(frame_wins[11:8]),digit(frame_wins[7:4]),digit(frame_wins[3:0])};
// Live fields share the game's glyph ROM. Fixed artwork contains no example scores or inputs.
reg [7:0] live_char;
reg [2:0] live_x,live_y;
reg [11:0] live_ink;
wire [159:0] label_menu_seed={frame_fixed ? "SEED FIXED  " : "SEED RANDOM ", frame_fixed ? digit(frame_seed_number) : 8'h20, " / ", seed_letters};
wire [63:0] label_device=frame_keyboard ? "KEYBOARD" : "BOARD   ";
// 30 characters, ending before the board icon at ux=200.
wire [239:0] label_level_seed={"LV", digit(level_digit), " ", level_name(frame_level), " SEED ", seed_letters};
wire [31:0] label_time_left={left_text,"S"};
wire [23:0] label_used={digit(frame_answer_count),"/8"};
wire [63:0] label_streak={"STREAK ",digit(frame_streak)};
wire [63:0] label_wins={"WINS ",win_letters};
wire [175:0] label_missed_slots={"WRONG ",wrong_text};
wire [63:0] label_lives={"LIVES  ",digit({2'b0,frame_lives})};
wire [87:0] label_submitted={"ENTERED ",digit(frame_submitted_count),"/8"};
wire [7:0] label_count=digit({2'b0,frame_countdown});
wire [239:0] label_secondary_header=frame_state==`CM_MENU ? {frame_fixed ? "SEED FIXED  " : "SEED RANDOM ", frame_fixed ? digit(frame_seed_number) : 8'h20, " / ", seed_letters, {10{8'h20}}} : label_level_seed;
wire [87:0] label_seed_mode=frame_fixed ? "MODE FIXED " : "MODE RANDOM";
wire [63:0] label_footer_wins={"WINS ",win_letters};
always @* begin
    live_char=0; live_x=0; live_y=0; live_ink=0;
    if ((scene<MEMORY) && uy>=5 && uy<12 && ux>=16 && ux<136) begin
        live_y = uy[2:0] - 3'd5; live_ink=12'hccd;
        if (ux<22) begin live_char=label_menu_seed[159 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<28) begin live_char=label_menu_seed[151 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<34) begin live_char=label_menu_seed[143 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<40) begin live_char=label_menu_seed[135 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<46) begin live_char=label_menu_seed[127 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<52) begin live_char=label_menu_seed[119 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<58) begin live_char=label_menu_seed[111 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<64) begin live_char=label_menu_seed[103 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<70) begin live_char=label_menu_seed[95 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<76) begin live_char=label_menu_seed[87 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<82) begin live_char=label_menu_seed[79 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<88) begin live_char=label_menu_seed[71 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<94) begin live_char=label_menu_seed[63 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<100) begin live_char=label_menu_seed[55 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<106) begin live_char=label_menu_seed[47 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<112) begin live_char=label_menu_seed[39 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<118) begin live_char=label_menu_seed[31 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<124) begin live_char=label_menu_seed[23 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<130) begin live_char=label_menu_seed[15 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<136) begin live_char=label_menu_seed[7 -: 8]; live_x = ux[2:0] - 3'd2; end
    end
    if ((1'b1) && uy>=5 && uy<12 && ux>=214 && ux<262) begin
        live_y = uy[2:0] - 3'd5; live_ink=12'hcce;
        if (ux<220) begin live_char=label_device[63 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<226) begin live_char=label_device[55 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<232) begin live_char=label_device[47 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<238) begin live_char=label_device[39 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<244) begin live_char=label_device[31 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<250) begin live_char=label_device[23 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<256) begin live_char=label_device[15 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<262) begin live_char=label_device[7 -: 8]; live_x = ux[2:0] - 3'd0; end
    end
    if ((scene==MEMORY || scene==INPUT_SCREEN || scene==RECAP || scene==TIMEOUT_SCREEN || scene==COUNT_IN) && uy>=5 && uy<12 && ux>=16 && ux<196) begin
        live_y = uy[2:0] - 3'd5; live_ink=12'hccd;
        if (ux<22) begin live_char=label_level_seed[239 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<28) begin live_char=label_level_seed[231 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<34) begin live_char=label_level_seed[223 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<40) begin live_char=label_level_seed[215 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<46) begin live_char=label_level_seed[207 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<52) begin live_char=label_level_seed[199 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<58) begin live_char=label_level_seed[191 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<64) begin live_char=label_level_seed[183 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<70) begin live_char=label_level_seed[175 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<76) begin live_char=label_level_seed[167 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<82) begin live_char=label_level_seed[159 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<88) begin live_char=label_level_seed[151 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<94) begin live_char=label_level_seed[143 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<100) begin live_char=label_level_seed[135 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<106) begin live_char=label_level_seed[127 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<112) begin live_char=label_level_seed[119 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<118) begin live_char=label_level_seed[111 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<124) begin live_char=label_level_seed[103 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<130) begin live_char=label_level_seed[95 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<136) begin live_char=label_level_seed[87 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<142) begin live_char=label_level_seed[79 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<148) begin live_char=label_level_seed[71 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<154) begin live_char=label_level_seed[63 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<160) begin live_char=label_level_seed[55 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<166) begin live_char=label_level_seed[47 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<172) begin live_char=label_level_seed[39 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<178) begin live_char=label_level_seed[31 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<184) begin live_char=label_level_seed[23 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<190) begin live_char=label_level_seed[15 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<196) begin live_char=label_level_seed[7 -: 8]; live_x = ux[2:0] - 3'd6; end
    end
    if ((scene==INPUT_SCREEN) && uy>=32 && uy<46 && ux>=255 && ux<303) begin
        live_y = uy[3:1] - 3'd0; live_ink=12'hded;
        if (ux<267) begin live_char=label_time_left[31 -: 8]; live_x = (ux[3:0] - 4'd15) >> 1; end
        else if (ux<279) begin live_char=label_time_left[23 -: 8]; live_x = (ux[3:0] - 4'd11) >> 1; end
        else if (ux<291) begin live_char=label_time_left[15 -: 8]; live_x = (ux[3:0] - 4'd7) >> 1; end
        else if (ux<303) begin live_char=label_time_left[7 -: 8]; live_x = (ux[3:0] - 4'd3) >> 1; end
    end
    if ((scene==INPUT_SCREEN) && uy>=178 && uy<192 && ux>=46 && ux<82) begin
        live_y = uy[3:1] - 3'd1; live_ink=12'hfed;
        if (ux<58) begin live_char=label_used[23 -: 8]; live_x = ux[3:1] - 3'd7; end
        else if (ux<70) begin live_char=label_used[15 -: 8]; live_x = ux[3:1] - 3'd5; end
        else if (ux<82) begin live_char=label_used[7 -: 8]; live_x = ux[3:1] - 3'd3; end
    end
    if ((scene==INPUT_SCREEN) && uy>=225 && uy<232 && ux>=15 && ux<63) begin
        live_y = uy[2:0] - 3'd1; live_ink=12'hbbc;
        if (ux<21) begin live_char=label_streak[63 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<27) begin live_char=label_streak[55 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<33) begin live_char=label_streak[47 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<39) begin live_char=label_streak[39 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<45) begin live_char=label_streak[31 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<51) begin live_char=label_streak[23 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<57) begin live_char=label_streak[15 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<63) begin live_char=label_streak[7 -: 8]; live_x = ux[2:0] - 3'd1; end
    end
    if ((scene==INPUT_SCREEN) && uy>=225 && uy<232 && ux>=255 && ux<303) begin
        live_y = uy[2:0] - 3'd1; live_ink=12'hbbc;
        if (ux<261) begin live_char=label_wins[63 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<267) begin live_char=label_wins[55 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<273) begin live_char=label_wins[47 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<279) begin live_char=label_wins[39 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<285) begin live_char=label_wins[31 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<291) begin live_char=label_wins[23 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<297) begin live_char=label_wins[15 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<303) begin live_char=label_wins[7 -: 8]; live_x = ux[2:0] - 3'd1; end
    end
    if ((scene==RECAP) && uy>=165 && uy<172 && ux>=19 && ux<151) begin
        live_y = uy[2:0] - 3'd5; live_ink=12'hedc;
        if (ux<25) begin live_char=label_missed_slots[175 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<31) begin live_char=label_missed_slots[167 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<37) begin live_char=label_missed_slots[159 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<43) begin live_char=label_missed_slots[151 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<49) begin live_char=label_missed_slots[143 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<55) begin live_char=label_missed_slots[135 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<61) begin live_char=label_missed_slots[127 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<67) begin live_char=label_missed_slots[119 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<73) begin live_char=label_missed_slots[111 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<79) begin live_char=label_missed_slots[103 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<85) begin live_char=label_missed_slots[95 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<91) begin live_char=label_missed_slots[87 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<97) begin live_char=label_missed_slots[79 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<103) begin live_char=label_missed_slots[71 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<109) begin live_char=label_missed_slots[63 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<115) begin live_char=label_missed_slots[55 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<121) begin live_char=label_missed_slots[47 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<127) begin live_char=label_missed_slots[39 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<133) begin live_char=label_missed_slots[31 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<139) begin live_char=label_missed_slots[23 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<145) begin live_char=label_missed_slots[15 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<151) begin live_char=label_missed_slots[7 -: 8]; live_x = ux[2:0] - 3'd1; end
    end
    if ((scene==RECAP || scene==TIMEOUT_SCREEN) && uy>=165 && uy<172 && ux>=253 && ux<301) begin
        live_y = uy[2:0] - 3'd5; live_ink=12'hdde;
        if (ux<259) begin live_char=label_lives[63 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<265) begin live_char=label_lives[55 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<271) begin live_char=label_lives[47 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<277) begin live_char=label_lives[39 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<283) begin live_char=label_lives[31 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<289) begin live_char=label_lives[23 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<295) begin live_char=label_lives[15 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<301) begin live_char=label_lives[7 -: 8]; live_x = ux[2:0] - 3'd7; end
    end
    if ((scene==TIMEOUT_SCREEN) && uy>=165 && uy<172 && ux>=19 && ux<85) begin
        live_y = uy[2:0] - 3'd5; live_ink=12'hedc;
        if (ux<25) begin live_char=label_submitted[87 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<31) begin live_char=label_submitted[79 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<37) begin live_char=label_submitted[71 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<43) begin live_char=label_submitted[63 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<49) begin live_char=label_submitted[55 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<55) begin live_char=label_submitted[47 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<61) begin live_char=label_submitted[39 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<67) begin live_char=label_submitted[31 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<73) begin live_char=label_submitted[23 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<79) begin live_char=label_submitted[15 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<85) begin live_char=label_submitted[7 -: 8]; live_x = ux[2:0] - 3'd7; end
    end
    if ((scene==COUNT_IN) && uy>=98 && uy<168 && ux>=135 && ux<195) begin
        live_y=(uy < 9'd108) ? 3'd0 : (uy < 9'd118) ? 3'd1 : (uy < 9'd128) ? 3'd2 : (uy < 9'd138) ? 3'd3 : (uy < 9'd148) ? 3'd4 : (uy < 9'd158) ? 3'd5 : 3'd6; live_ink=12'hedf;
        if (ux<195) begin live_char=label_count[7 -: 8]; live_x=(ux < 9'd145) ? 3'd0 : (ux < 9'd155) ? 3'd1 : (ux < 9'd165) ? 3'd2 : (ux < 9'd175) ? 3'd3 : (ux < 9'd185) ? 3'd4 : 3'd5; end
    end
    if ((scene==SECONDARY) && uy>=5 && uy<12 && ux>=16 && ux<196) begin
        live_y = uy[2:0] - 3'd5; live_ink=12'hccd;
        if (ux<22) begin live_char=label_secondary_header[239 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<28) begin live_char=label_secondary_header[231 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<34) begin live_char=label_secondary_header[223 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<40) begin live_char=label_secondary_header[215 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<46) begin live_char=label_secondary_header[207 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<52) begin live_char=label_secondary_header[199 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<58) begin live_char=label_secondary_header[191 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<64) begin live_char=label_secondary_header[183 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<70) begin live_char=label_secondary_header[175 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<76) begin live_char=label_secondary_header[167 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<82) begin live_char=label_secondary_header[159 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<88) begin live_char=label_secondary_header[151 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<94) begin live_char=label_secondary_header[143 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<100) begin live_char=label_secondary_header[135 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<106) begin live_char=label_secondary_header[127 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<112) begin live_char=label_secondary_header[119 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<118) begin live_char=label_secondary_header[111 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<124) begin live_char=label_secondary_header[103 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<130) begin live_char=label_secondary_header[95 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<136) begin live_char=label_secondary_header[87 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<142) begin live_char=label_secondary_header[79 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<148) begin live_char=label_secondary_header[71 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<154) begin live_char=label_secondary_header[63 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<160) begin live_char=label_secondary_header[55 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<166) begin live_char=label_secondary_header[47 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<172) begin live_char=label_secondary_header[39 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<178) begin live_char=label_secondary_header[31 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<184) begin live_char=label_secondary_header[23 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<190) begin live_char=label_secondary_header[15 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<196) begin live_char=label_secondary_header[7 -: 8]; live_x = ux[2:0] - 3'd6; end
    end
    if ((scene==SECONDARY) && uy>=232 && uy<239 && ux>=8 && ux<74) begin
        live_y = uy[2:0] - 3'd0; live_ink=12'hbbc;
        if (ux<14) begin live_char=label_seed_mode[87 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<20) begin live_char=label_seed_mode[79 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<26) begin live_char=label_seed_mode[71 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<32) begin live_char=label_seed_mode[63 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<38) begin live_char=label_seed_mode[55 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<44) begin live_char=label_seed_mode[47 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<50) begin live_char=label_seed_mode[39 -: 8]; live_x = ux[2:0] - 3'd4; end
        else if (ux<56) begin live_char=label_seed_mode[31 -: 8]; live_x = ux[2:0] - 3'd2; end
        else if (ux<62) begin live_char=label_seed_mode[23 -: 8]; live_x = ux[2:0] - 3'd0; end
        else if (ux<68) begin live_char=label_seed_mode[15 -: 8]; live_x = ux[2:0] - 3'd6; end
        else if (ux<74) begin live_char=label_seed_mode[7 -: 8]; live_x = ux[2:0] - 3'd4; end
    end
    if ((scene==SECONDARY) && uy>=232 && uy<239 && ux>=265 && ux<313) begin
        live_y = uy[2:0] - 3'd0; live_ink=12'hbbc;
        if (ux<271) begin live_char=label_footer_wins[63 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<277) begin live_char=label_footer_wins[55 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<283) begin live_char=label_footer_wins[47 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<289) begin live_char=label_footer_wins[39 -: 8]; live_x = ux[2:0] - 3'd3; end
        else if (ux<295) begin live_char=label_footer_wins[31 -: 8]; live_x = ux[2:0] - 3'd1; end
        else if (ux<301) begin live_char=label_footer_wins[23 -: 8]; live_x = ux[2:0] - 3'd7; end
        else if (ux<307) begin live_char=label_footer_wins[15 -: 8]; live_x = ux[2:0] - 3'd5; end
        else if (ux<313) begin live_char=label_footer_wins[7 -: 8]; live_x = ux[2:0] - 3'd3; end
    end
end
reg [7:0] char1,char2;
reg [2:0] gx1,gx2,gy1,gy2;
reg [11:0] ink1,ink2;
always @(posedge clk) begin
    char1<=live_char; char2<=char1;
    gx1<=live_x; gx2<=gx1;
    gy1<=live_y; gy2<=gy1;
    ink1<=live_ink; ink2<=ink1;
end
wire design_glyph;
font5x7 design_font(.character(char2),.column(gx2),.row(gy2),.pixel(design_glyph));
