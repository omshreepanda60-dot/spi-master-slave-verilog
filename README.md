# SPI Master/Slave Controller (Verilog)

Full-duplex SPI master and slave (Mode 0, 8-bit, MSB first) written in Verilog,
with a self-checking testbench.

## Features
- FSM-based master with parameterized clock divider (CLKS_PER_HALF)
- Slave with 2-flop input synchronizers and edge detection
- Self-checking testbench: 6 directed + 50 random transfers

## Files
- `spi_master.v` - SPI master
- `spi_slave.v` - SPI slave
- `tb_spi.v` - testbench

## How to run
iverilog -o sim spi_master.v spi_slave.v tb_spi.v
vvp sim
gtkwave spi.vcd

## Results
All tests pass. See `waveform.png` and `results.png`.

## Notes
Built as a learning project with AI assistance, then studied and tested by me.

## Future Scope
- SPI modes 1 to 3 (CPOL/CPHA)
- Configurable word width and multi-byte transfers
- Register-mapped slave
- FPGA implementation
