# =====================================================================
# Lab 8 - batch build: lint, synthesis, implementation, bitstream
# Put this file in the repo root (next to lab_8.srcs) and run it from
# the Vivado Tcl Console:   source build.tcl
# All reports go to <repo>/reports, the bitstream too.
# =====================================================================

set ROOT    [file normalize [file dirname [info script]]]
set SRC     $ROOT/lab_8.srcs/sources_1/new
set XDC     $ROOT/lab_8.srcs/constrs_1/new
set OUT     $ROOT/reports
set PART    xc7a100tcsg324-1
set TOP     chip_top

file mkdir $OUT
close_project -quiet

# ---------------------------------------------------------------------
# Sources. Packages and interfaces first, everything else after.
# ---------------------------------------------------------------------
set first_files {
    lab8_pkg.sv
    img_rgf_pkg.sv
    fifo_rgf_pkg.sv
    uart_if.sv
    rgf_bus_if.sv
}

create_project -in_memory -part $PART

foreach f $first_files {
    read_verilog -sv $SRC/$f
}
foreach f [lsort [glob -directory $SRC *.sv]] {
    if {[lsearch -exact $first_files [file tail $f]] < 0} {
        read_verilog -sv $f
    }
}
foreach f [glob -directory $SRC *.mem] {
    read_mem $f
}
foreach f [glob -directory $XDC *.xdc] {
    read_xdc $f
}

set_property include_dirs $SRC [current_fileset]

# ---------------------------------------------------------------------
# 1. Lint (Vivado 2023.1 and newer)
# ---------------------------------------------------------------------
puts "\n===== LINT ====="
if {[catch {synth_design -top $TOP -part $PART -include_dirs $SRC -lint} err]} {
    puts "Lint step skipped or failed: $err"
}

# ---------------------------------------------------------------------
# 2. Synthesis
# ---------------------------------------------------------------------
puts "\n===== SYNTHESIS ====="
synth_design -top $TOP -part $PART -include_dirs $SRC
write_checkpoint -force $OUT/post_synth.dcp
report_utilization    -file $OUT/synth_utilization.rpt
report_timing_summary -file $OUT/synth_timing.rpt

# ---------------------------------------------------------------------
# 3. Implementation
# ---------------------------------------------------------------------
puts "\n===== IMPLEMENTATION ====="
opt_design
place_design
route_design
write_checkpoint -force $OUT/post_route.dcp
report_utilization    -file $OUT/impl_utilization.rpt
report_utilization    -hierarchical -file $OUT/impl_utilization_hier.rpt
report_timing_summary -file $OUT/impl_timing.rpt
report_drc            -file $OUT/impl_drc.rpt
report_methodology    -file $OUT/impl_methodology.rpt

# ---------------------------------------------------------------------
# 4. Bitstream
# ---------------------------------------------------------------------
puts "\n===== BITSTREAM ====="
write_bitstream -force $OUT/chip_top.bit

puts "\n===== DONE. Reports in: $OUT ====="
