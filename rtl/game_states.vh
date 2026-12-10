`ifndef CHRONOMATRON_GAME_STATES
`define CHRONOMATRON_GAME_STATES
`define CM_MENU        4'd0
`define CM_PREPARE     4'd1
`define CM_COUNTDOWN   4'd2
`define CM_SHOW        4'd3
// Encoding 4 is retired (continuous color presentation).
`define CM_ARM_INPUT   4'd5
`define CM_INPUT       4'd6
`define CM_CHECK       4'd7
`define CM_LEVEL_CLEAR 4'd8
`define CM_WRONG       4'd9
`define CM_COMPLETE    4'd10
`define CM_RETRY_INPUT 4'd11
`define CM_GAME_OVER   4'd12
`define CM_GENERATE    4'd13
`define CM_WAIT_CLEAR  4'd14
`endif
