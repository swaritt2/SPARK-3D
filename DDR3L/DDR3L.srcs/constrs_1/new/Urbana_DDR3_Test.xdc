set_property PACKAGE_PIN N15 [get_ports clk_100Mhz]
set_property IOSTANDARD LVCMOS33 [get_ports clk_100Mhz]
create_clock -period 10.000 [get_ports clk_100Mhz]
# DDR3 System Reset - BTN0
set_property PACKAGE_PIN J2 [get_ports sys_rst]
set_property IOSTANDARD LVCMOS25 [get_ports sys_rst]

# DDR3 Calibration Complete - LED0
set_property PACKAGE_PIN C13 [get_ports ddr_calib_done]
set_property IOSTANDARD LVCMOS33 [get_ports ddr_calib_done]