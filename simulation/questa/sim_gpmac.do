quit -sim

vlib work

vlog -sv ../../gpmac.sv
vlog -sv ../../tb_gpmac.sv

vsim -voptargs="+acc" work.tb_gpmac

run -all