quit -sim

vlib work

vlog -sv ../../core_unit.sv
vlog -sv ../../tb_core_unit.sv

vsim -voptargs="+acc" work.tb_core_unit

add wave -position insertpoint sim:/tb_core_unit/*
add wave -position insertpoint sim:/tb_core_unit/dut/*

run -all

wave zoom full