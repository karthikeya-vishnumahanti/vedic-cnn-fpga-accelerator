# Non-project Vivado Tcl build script for cnn_axi_wrapper (Zynq-7000 / Virtex-7)
# Usage: vivado -mode batch -source scripts/vivado_build_axi.tcl

set root_dir [file normalize [file join [file dirname [info script]] ..]]
set out_dir  [file join $root_dir "vivado_build"]
file mkdir $out_dir

create_project -force cnn_axi_proj $out_dir -part xc7z020clg400-1

add_files [list \
    [file join $root_dir "rtl/arithmetic/mac8/mult8x8_rca.v"] \
    [file join $root_dir "rtl/layers/rescale_relu.v"] \
    [file join $root_dir "rtl/layers/conv1_engine_parallel.v"] \
    [file join $root_dir "rtl/layers/conv1_pool_top.v"] \
    [file join $root_dir "rtl/pipelines/conv1_to_fc1_top.v"] \
    [file join $root_dir "rtl/pipelines/cnn_top.v"] \
    [file join $root_dir "rtl/axi/cnn_axi_wrapper.v"] \
]

# Add trained weights & biases for BRAM initialization
add_files -norecurse [glob -directory [file join $root_dir "weights/trained"] *.mem]
add_files -norecurse [file join $root_dir "weights/test_vectors/test_image.mem"]

# Add simulation testbench
add_files -fileset sim_1 [file join $root_dir "tb/integration/tb_cnn_axi.v"]

set_property top cnn_axi_wrapper [current_fileset]
set_property top tb_cnn_axi [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Project cnn_axi_proj created cleanly in $out_dir."
