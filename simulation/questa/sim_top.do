quit -sim

vlib work

vlog -sv ../../top.sv
vlog -sv ../../tb_top.sv

vsim -L altera_mf_ver -L lpm_ver -voptargs="+acc" work.tb_top

run -all