onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate /tb_gpmac/clk
add wave -noupdate /tb_gpmac/rst
add wave -noupdate /tb_gpmac/dut/ctrl4/state_reg
add wave -noupdate /tb_gpmac/dut/ctrl3/state_reg
add wave -noupdate /tb_gpmac/dut/ctrl2/state_reg
add wave -noupdate /tb_gpmac/dut/ctrl4/valid_window
add wave -noupdate /tb_gpmac/dut/ctrl4/global_x
add wave -noupdate /tb_gpmac/dut/ctrl3/local_x
add wave -noupdate /tb_gpmac/dut/ctrl3/valid_px
add wave -noupdate /tb_gpmac/dut/ctrl3/mem_ren
add wave -noupdate /tb_gpmac/dut/ctrl3/mem_rdata
add wave -noupdate /tb_gpmac/dut/ctrl3/bram_wr_en
add wave -noupdate /tb_gpmac/dut/ctrl3/bram_wr_addr
add wave -noupdate /tb_gpmac/dut/ctrl3/bram_wr_data
add wave -noupdate /tb_gpmac/dut/c1/data_in
add wave -noupdate /tb_gpmac/dut/c1/weight_in
add wave -noupdate /tb_gpmac/dut/c1/stg1_reg
add wave -noupdate /tb_gpmac/dut/c1/acc_reg
add wave -noupdate /tb_gpmac/dut/c1/result_out
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {54496914155 ps} 0}
quietly wave cursor active 1
configure wave -namecolwidth 150
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 0
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ns
update
WaveRestoreZoom {54496914050 ps} {54496914226 ps}
