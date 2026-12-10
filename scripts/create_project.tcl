# Chronomatron: can create a new Vivado project OR repair an existing one.
# Run from the repository root, e.g. source scripts/create_project.tcl.
# Reopening an .xpr alone does not automatically add new HDL modules.
set chron_root [file normalize [file join [file dirname [info script]] ..]]
set chron_rtl [file join $chron_root rtl]
set chron_build [file join $chron_root build]
set chron_xpr [file join $chron_build chronomatron.xpr]

if {[llength [get_projects -quiet]] == 0} {
    if {[file exists $chron_xpr]} {
        open_project $chron_xpr
        puts "Chronomatron: opened existing .xpr; checking for missing sources."
    } else {
        create_project chronomatron $chron_build -part xc7a100tcsg324-1
        puts "Chronomatron: created a new Vivado project."
    }
} else {
    if {[get_property NAME [current_project]] ne "chronomatron"} {
        error "Close the unrelated Vivado project before loading Chronomatron."
    }
    puts "Chronomatron: repairing sources in the already open project."
}
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]

# Explicit requirements make missing/generated files fail early and clearly.
set required_rtl {
    chronomatron_top.v game_fsm.v game_states.vh sequence_rom.v
    sequence_generator.v clock_timer.v input_debouncer.v answer_buffer.v
    answer_checker.v score_tracker.v vga_sync.v game_renderer.v font5x7.v
    sevenseg_driver.v keyboard_controls.v ps2_receiver.v uart_tx.v
    score_uart_logger.v prism_ui.vh prism_map.mem prism_tiles.mem prism_logo.mem
}
foreach file $required_rtl {
    if {![file isfile [file join $chron_rtl $file]]} {
        error "Missing Verilog source: rtl/$file. Extract the COMPLETE ZIP, not individual files."
    }
}
set added_rtl 0
foreach src [lsort [glob -nocomplain [file join $chron_rtl *.v]]] {
    if {[llength [get_files -quiet $src]] == 0} {
        add_files -fileset sources_1 -norecurse $src
        incr added_rtl
        puts "Chronomatron: added source [file tail $src]"
    }
}
foreach asset {prism_ui.vh prism_map.mem prism_tiles.mem prism_logo.mem} {
    set src [file join $chron_rtl $asset]
    if {![llength [get_files -quiet $src]]} { add_files -fileset sources_1 -norecurse $src }
}
set chron_header [file join $chron_rtl game_states.vh]
if {[llength [get_files -quiet $chron_header]] == 0} {
    add_files -fileset sources_1 -norecurse $chron_header
}
set_property file_type {Verilog Header} [get_files $chron_header]
set_property file_type {Verilog Header} [get_files [file join $chron_rtl prism_ui.vh]]
foreach asset {prism_map.mem prism_tiles.mem prism_logo.mem} {
    set_property file_type {Memory Initialization Files} [get_files [file join $chron_rtl $asset]]
}
set_property include_dirs [list $chron_rtl] [get_filesets sources_1]
set_property top chronomatron_top [get_filesets sources_1]

set xdc [file join $chron_root constraints nexys_a7_100t.xdc]
if {![file isfile $xdc]} {error "Missing Vivado constraints file: $xdc"}
if {[llength [get_files -quiet $xdc]] == 0} {
    add_files -fileset constrs_1 -norecurse $xdc
}
set added_tb 0
foreach tb [lsort [glob -nocomplain [file join $chron_root sim *.sv]]] {
    if {[llength [get_files -quiet $tb]] == 0} {
        add_files -fileset sim_1 -norecurse $tb
        incr added_tb
    }
}
set_property include_dirs [list $chron_rtl] [get_filesets sim_1]
set_property top tb_chronomatron [get_filesets sim_1]
set_property xsim.simulate.runtime 0ns [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Chronomatron: source refresh done; added $added_rtl RTL and $added_tb testbench files."
puts "Chronomatron: required source list is complete; build must still pass synthesis."
