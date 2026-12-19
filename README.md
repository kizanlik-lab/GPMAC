<p align="center">
  <img src="./State%20Diagrams/gpmac.png" alt="GPMAC Block Diagram" width="520" />
</p>

# GPMAC: General Purpose Matrix Multiplier Coprocessor
**Hacettepe University - ELE432 Advanced Digital Design Term Project**

This repository contains the SystemVerilog implementation of a GPMAC. All of the RTL design and FPGA implementation done by owner of the repository.

## Project Overview
- A 3x3 4 stage pipelined MAC array Core Unit.
- A Tile controller that supplies all of the weight and pixels to parallel to core unit
- A Window controller that arranges tiles in the filter mask (window).
- A Memory controller that reads image/channel datas and take 32x32 2D array to coprocessor.
- A Main controller that ensure robust handshake mechanism for each individual controllers.
- A Register file that need for configuration of coprocesser which have to know filter size, image size, read/write addresses, etc.
- Uart transceiver and GPMAC Uart Bridge Controller Module for configuring coprocessor and loading image/channel datas to ram.
- Testbenches for core unit, GPMAC and Top Module.
- Testvector python scripts.
- A demo python script for verification of FPGA implementation

## Files
- `core_unit.sv`: Core Unit design file.
- `tile_controller.sv`: Tile Controller design file.
- `window_controller.sv`: Window Controller design file.
- `memory_controller.sv`: Memory Controller design file.
- `main_controller.sv`: Main Controller design file.
- `gpmac.sv`: Coprocessor itself design file.
- `gpmac_uart_bridge.sv`: Uart communication bridge controller.
- `uart_transceiver.sv`: Uart Transceiver design file.
- `top.sv`: FPGA implemented top module design file.
- `tb_core_unit.sv`: Core Unit testbench file.
- `tb_gpmac.sv`: GPMAC testbench file.
- `tb_top.sv`: Top Module testbench file.
- `testvectors`: File that includes all of the testvectors used testbenches.
- `Testbench_Py`: File that includes python script creates testvectors for GPMAC and TOP testbenches.
- `Demo`: File that includes python script for FPGA implementation. Basicaly primitive application for hardware usage.
- `Poster`: Project Poster's location.
- `Report`: Project Report's location.
- `State Diagrams`: Modules' visualized state diagrams' location.
