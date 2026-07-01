transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/core_unit.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/window_controller.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/tile_controller.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/main_controller.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/register_file.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/memory.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/gpmac.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/memory_controller.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/gpmac_uart_bridge.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/uart_transceiver.sv}
vlog -sv -work work +incdir+C:/Users/ahmet/AppData/Local/quartus/Term_Project {C:/Users/ahmet/AppData/Local/quartus/Term_Project/top.sv}

