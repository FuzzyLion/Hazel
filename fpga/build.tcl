set target "fpga"
set_msg_config -id {Synth 8-7129} -limit 1000

set script_dir [file dirname [file normalize [info script]]]
set project_root [file dirname $script_dir]
set hex_file [file join $project_root programs hex smoke_led.hex]
set rtl_filelist [file join $project_root rtl filelist.f]
set xdc_file [file join $project_root fpga nexys_a7.xdc]
set board_top [file join $script_dir nexys_a7.sv]

set fp [open $rtl_filelist r]

try {
    while {[gets $fp line] >= 0} {
        set rtl_file [file join $project_root $line]
        puts $rtl_file
        read_verilog -sv $rtl_file
    }
} finally {
    close $fp
}

if {$target eq "core"} {
    synth_design -top core \
             -part xc7a100tcsg324-1 \
             -mode out_of_context
    
    write_checkpoint -force core_synth.dcp
} else {
    read_verilog -sv $board_top
    read_xdc $xdc_file

    synth_design -top nexys_a7 \
             -part xc7a100tcsg324-1 \
             -generic IMEM_INIT_FILE=$hex_file

    write_checkpoint -force nexys_a7_synth.dcp
}
