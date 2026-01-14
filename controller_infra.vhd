----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Richard
-- 
-- Create Date: 10/07/2022
-- Design Name: controller_infra
-- Module Name: controller_infra.vhd
-- Project Name: ip_axi_spi_controller
-- Target Devices: Xilinx, Zynq
-- Tool Versions: Vivado
-- Description: This file provides infrastructure for the SPI controller including 
--              generating the SPI clock, providing edge detectors, and providing
--              a bit counter for the SPI FSMs.
-- 
-- Dependencies: ip_axi_spi_controller, cl_common
-- Limitations: None
-- 
-- Revision: 1.0 - File Created
-- Additional Comments:
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library cl_common;

--Declare entity
entity counter_infra is
	generic(
        --Mode settings
        G_SCLK_MODE			 :std_ulogic := '0'	                            --SCLK mode, sets the idle level of SCLK
	);
	port(	
        --Master clock & reset
        i_clk 			     :in std_ulogic;                                    --System clock

        i_spi_clk 			 :in  std_ulogic;                                   --SPI clock output
        o_inactive_edge		 :out std_ulogic;                                   --SPI clock inactive edge
        o_active_edge 		 :out std_ulogic                                    --SPI clock active edge
	);

end entity counter_infra;

architecture behaviour of counter_infra is
begin

	--------------------------------------------------------------------------------------------------------------------
	--Edge detector for mode 1
	edge_detector_mode_1_generate : if (G_SCLK_MODE = '0') generate

		u_edge_detector : entity cl_common.edge_detector
		port map(
			i_clock         => i_clk,
			i_input         => i_spi_clk,
			o_rising_edge   => o_active_edge,
			o_falling_edge  => o_inactive_edge
		);

	end generate edge_detector_mode_1_generate;

	--------------------------------------------------------------------------------------------------------------------
	--Edge detector for mode 2
	edge_detector_mode_2_generate : if (G_SCLK_MODE = '1') generate

		u_edge_detector : entity cl_common.edge_detector
		port map(
			i_clock         => i_clk,
			i_input         => i_spi_clk,
			o_rising_edge   => o_inactive_edge,
			o_falling_edge  => o_active_edge
		);

	end generate edge_detector_mode_2_generate;

end architecture;