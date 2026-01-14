----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Adam
-- 
-- Create Date: 28/09/2022
-- Design Name: protocol_pkg
-- Module Name: protocol_pkg
-- Project Name: ip_axi_protocol
-- Target Devices: All
-- Tool Versions: All
-- Description: This package contains a definition of the Protocol used to communicate 
--          with an AXI bus from UART, SPI etc
-- 
-- Dependencies: None
-- Limitations: None
-- 
-- Revision: Revision 1.0 - File Created
--      
-- Additional Comments:
----------------------------------------------------------------------------------

library ieee;
use ieee.STD_LOGIC_1164.ALL;
use ieee.NUMERIC_STD.ALL;

library cl_axi_pkgs;
package axi_spi_controller_axis_pkg is new cl_axi_pkgs.axis_pkg
    generic map(
        G_AXI_DATA_WIDTH => 32,
        G_AXI_USER_WIDTH => 32
    );