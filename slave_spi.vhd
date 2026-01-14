----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Richard
-- 
-- Create Date: 10/07/2022
-- Design Name: slave_spi
-- Module Name: slave_spi.vhd
-- Project Name: ip_axi_spi_controller
-- Target Devices: Xilinx, Zynq
-- Tool Versions: Vivado
-- Description: This file implements an SPI slave.  Its core is an FSM
--              that enacts the slave behaviour.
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
entity slave_spi is
	generic(
		--Mode settings
		G_CS_MODE			   :std_ulogic := '0';                                      --Chip select mode, sets the active level of CS 
		G_SCLK_MODE			   :std_ulogic := '0';                                      --SCLK mode, sets the idle level of SCLK 	
		G_DATA_WIDTH		   :integer    := 8;                                        --Width of the AXIS data bus 
		G_USER_WIDTH		   :integer    := 8;                                        --Width of the AXIS user bus 
		G_INPUT_SYNC_STAGES    :integer	   := 2;                                        --Number of sync stages to add to the input signals from the master
        G_BIT_ORDER            :string     := "LSB"		                                --Can be either MSB or LSB
	);                          
	port(	                            
		--Master clock & reset                          
		i_clk 			     :in std_ulogic;                                             --System clock
		i_aresetn			 :in std_ulogic;                                            --System reset, async active low

		--SPI signals                           
		o_sdo 			     :out std_ulogic;                                           --Serial data out
		i_sdi 			     :in  std_ulogic;                                           --Serial data in
		i_cs 			     :in  std_ulogic;                                           --Chip select
		i_sclk 			     :in  std_ulogic;                                           --SPI clock

		--AXIS input 
		i_s_axis_tdata		 : in  std_ulogic_vector (G_DATA_WIDTH-1 downto 0);         --Data input AXIS data
		i_s_axis_tuser		 : in  std_ulogic_vector (G_USER_WIDTH-1 downto 0);         --Data input AXIS user - used to select the slave
		i_s_axis_tvalid		 : in  std_ulogic;                                          --Data input AXIS valid
		i_s_axis_tlast 		 : in  std_ulogic;                                          --Data input AXIS last
		o_s_axis_tready		 : out std_ulogic;                                          --Data input AXIS read
		
		--AXIS output 
		o_m_axis_tdata		 : out std_ulogic_vector (G_DATA_WIDTH-1 downto 0);         --Data output AXIS data  
		o_m_axis_tuser		 : out std_ulogic_vector (G_USER_WIDTH-1 downto 0);         --Data output AXIS user
		o_m_axis_tvalid		 : out std_ulogic;                                          --Data output AXIS valid
		o_m_axis_tlast 		 : out std_ulogic;                                          --Data output AXIS last
		i_m_axis_tready		 : in  std_ulogic;                                          --Data output AXIS read

		--Interrupt output 
		o_irq				 : out std_ulogic;                                          --Interrupt request outputs
		i_irq_clear			 : in  std_ulogic                                           --Interrupt clear
	);
		
end entity slave_spi;

architecture behaviour of slave_spi is
 
	signal s_active_edge                  : std_ulogic;
	signal s_inactive_edge                : std_ulogic;

	signal s_sclk_sync					  : std_ulogic;
	signal s_cs_sync					  : std_ulogic;
	signal s_sdi_sync					  : std_ulogic;

begin

	--------------------------------------------------------------------------------------------------------------------
	--Controller infrastructure
	u_infra : entity work.counter_infra
	generic map(
		--Mode settings
		G_SCLK_MODE	  		=> G_SCLK_MODE
	)
	port map(	
		--Master clock & reset
		i_clk 			    => i_clk,

		i_spi_clk 			=> s_sclk_sync,
		o_inactive_edge		=> s_inactive_edge,
		o_active_edge 		=> s_active_edge
	);

	--------------------------------------------------------------------------------------------------------------------
	--Serial data in synchroniser
	u_sdi_sync: entity cl_common.register_synchroniser
	generic map(
		G_SYNCHRONISER_DEPTH => G_INPUT_SYNC_STAGES
	)
	port map(
		i_clock                 => i_clk,
		i_input                 => i_sdi,
		o_syncrhonised_output   => s_sdi_sync
	);

	--------------------------------------------------------------------------------------------------------------------
	--Serial clock synchroniser
	u_sclk_sync: entity cl_common.register_synchroniser
	generic map(
		G_SYNCHRONISER_DEPTH => G_INPUT_SYNC_STAGES
	)
	port map(
		i_clock                 => i_clk,
		i_input                 => i_sclk,
		o_syncrhonised_output   => s_sclk_sync
	);

	--------------------------------------------------------------------------------------------------------------------
	--Chip select synchroniser
	u_cs_sync: entity cl_common.register_synchroniser
	generic map(
		G_SYNCHRONISER_DEPTH => G_INPUT_SYNC_STAGES
	)
	port map(
		i_clock                 => i_clk,
		i_input                 => i_cs,
		o_syncrhonised_output   => s_cs_sync 
	);

	--------------------------------------------------------------------------------------------------------------------
	--Slave controller FSM
	u_slave_fsm : entity work.slave_spi_fsm
	generic map(
		--Mode settings
		G_CS_MODE			=> G_CS_MODE,
		G_SCLK_MODE			=> G_SCLK_MODE,
		G_DATA_WIDTH		=> G_DATA_WIDTH,
		G_USER_WIDTH		=> G_USER_WIDTH,
        G_BIT_ORDER         => G_BIT_ORDER
	)
	port map(	
		--Master clock & reset
		i_clk 			     => i_clk,
		i_aresetn			 => i_aresetn,
				
		--SPI signals     
		i_sdi 			     => s_sdi_sync,
		o_sdo                => o_sdo,
        i_sclk               => i_sclk,
        i_sclk_active_edge	 => s_active_edge,
		i_sclk_inactive_edge => s_inactive_edge,
		i_cs 			     => s_cs_sync,

		--AXIS input 
		i_s_axis_tdata		 => i_s_axis_tdata,
		i_s_axis_tuser		 => i_s_axis_tuser,
		i_s_axis_tvalid		 => i_s_axis_tvalid,
		i_s_axis_tlast 		 => i_s_axis_tlast,
		o_s_axis_tready		 => o_s_axis_tready,
		
		--AXIS output 
		o_m_axis_tdata		 => o_m_axis_tdata,
		o_m_axis_tuser		 => o_m_axis_tuser,
		o_m_axis_tvalid		 => o_m_axis_tvalid,
		o_m_axis_tlast 		 => o_m_axis_tlast,
		i_m_axis_tready		 => i_m_axis_tready,

        --Interrupt output 
		o_irq				 => o_irq,
		i_irq_clear			 => i_irq_clear
	);

end architecture behaviour;