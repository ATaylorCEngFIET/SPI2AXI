----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Richard
-- 
-- Create Date: 10/07/2022
-- Design Name: axi_protocol
-- Module Name: axi_protocol.vhd
-- Project Name: axi_protocol
-- Target Devices: All
-- Tool Versions: All
-- Description: FSM that procsses the Adiuvo intenral communications protocol commonly used
-- over SPI / UART into AXI4 and AXIL interfaces for read and writes. 
-- defined by ICD here https://adiuvo-engineering.atlassian.net/wiki/spaces/CIS120/pages/28311553/CIS120+FPGA+ICD
-- dummy bytes on read are ignored and read out when looking for new command in fifo
-- 
-- Dependencies:  cl_common, cl_axi_common
-- Limitations: None
-- 
-- Revision: 1.0 - File Created
-- Additional Comments:
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library ip_axi_protocol;
use ip_axi_protocol.axi_protocol_axi4_pkg.all;
use ip_axi_protocol.axi_protocol_axis_pkg.all;
use ip_axi_protocol.axi_protocol_axil_pkg.all;
use work.protocol_pkg.all;

library cl_axi_common;

--Declare entity
entity axi_protocol is
	generic(
            G_DATA_WIDTH_AXIS	 :integer 	:= 8;                                           --Width of the AXIS data bus
            G_USER_WIDTH_AXIS	 :integer 	:= 1;                                           --Width of the AXIS user bus
            G_AXI4_DATA_WIDTH    :integer   := 32;                                          --Width of AXI Full data bus - must be a 'power of 2' multiple of G_WORD_WIDTH (e.g. 1x, 2x, 4x)
            G_AXIL_DATA_WIDTH    :integer   := 32;                                          --Width of AXI Lite data bus - must be a 'power of 2' multiple of G_WORD_WIDTH (e.g. 1x, 2x, 4x)
            G_WORD_WIDTH         :integer   := 32;                                          --Width of the words being sent via the comms block
            G_AXI_ADDR_WIDTH     :integer   := 32;                                          --Width of AXI Address Bus
            G_AXI_ID_WIDTH       :integer   := 8;                                           --Width of AXI ID Bus
            G_AXI_AWUSER_WIDTH   :integer   := 1;                                           --Width of AXI AW User bus
            G_ADD_FIFOS          :string    := "YES";                                       --"YES" to add FIFOs, "NO" to not include
            G_FIFO_DEPTH         :integer   := 64;                                          --Depth of the FIFOs (if added)
            G_MODE               :string    := "SYNC"
	);
	port(	
			--Master clock & reset
			i_clk 			     :in std_ulogic;                                            --System clock
			i_aresetn			 :in std_ulogic;                                            --System reset, async active low

            --AXI4 Master IF 
            o_m_axi_mosi        : out ip_axi_protocol.axi_protocol_axi4_pkg.r_axi4_mosi;
            i_m_axi_miso        : in ip_axi_protocol.axi_protocol_axi4_pkg.r_axi4_miso;

            --AXIL Master IF
            o_m_axil_mosi       : out ip_axi_protocol.axi_protocol_axil_pkg.r_axil_mosi;
            i_m_axil_miso       : in  ip_axi_protocol.axi_protocol_axil_pkg.r_axil_miso;

            --AXIS input data recieved over module interface e.g. SPI / UART 
            i_s_axis 			: in ip_axi_protocol.axi_protocol_axis_pkg.r_axis_mosi;
            o_s_axis  			: out ip_axi_protocol.axi_protocol_axis_pkg.r_axis_miso;

            --AXIS output data to be transmitted over module interface e.g. SPI / UART
            o_m_axis			: out ip_axi_protocol.axi_protocol_axis_pkg.r_axis_mosi;
            i_m_axis			: in  ip_axi_protocol.axi_protocol_axis_pkg.r_axis_miso
		);
		
end entity axi_protocol;

architecture rtl of axi_protocol is 

    signal s_s_axis_i 		: ip_axi_protocol.axi_protocol_axis_pkg.r_axis_mosi;
    signal s_s_axis_o  		: ip_axi_protocol.axi_protocol_axis_pkg.r_axis_miso;
    signal s_m_axis_o		: ip_axi_protocol.axi_protocol_axis_pkg.r_axis_mosi;
    signal s_m_axis_i		: ip_axi_protocol.axi_protocol_axis_pkg.r_axis_miso;

begin

    --------------------------------------------------------------------------------------------------------------------
    --Generate FIFOs
    fifo_generate : if (G_ADD_FIFOS = "YES") generate
        --Input FIFO
        u_axis_input_fifo : entity cl_axi_common.axi_register_fifo
        generic map (
            G_SIG_A_WIDTH          => G_DATA_WIDTH_AXIS,
            G_SIG_B_WIDTH          => G_USER_WIDTH_AXIS,
            G_SIG_C_WIDTH          => 1,
            G_SIG_D_WIDTH          => G_DATA_WIDTH_AXIS/8,
            G_SIG_E_WIDTH          => 1,
            G_SIG_F_WIDTH          => 1,
            G_SIG_G_WIDTH          => 1,
            G_SIG_H_WIDTH          => 1,
            G_SIG_I_WIDTH          => 1,
            G_SIG_J_WIDTH          => 1,
            G_FIFO_DEPTH           => G_FIFO_DEPTH
        )
        port map(
                    
            --Slave side signals
            i_s_aclk		    => i_clk	           , 
            i_s_aresetn	        => i_aresetn           ,

            i_s_sig_a   		=> i_s_axis.s_tdata    ,
            i_s_sig_b   		=> i_s_axis.s_tuser    ,
            i_s_sig_c(0)   		=> i_s_axis.s_tlast    ,
            i_s_sig_d   		=> (others => '0')     ,
            i_s_sig_e   		=> (others => '0')     ,
            i_s_sig_f           => (others => '0')     ,
            i_s_sig_g           => (others => '0')     ,
            i_s_sig_h           => (others => '0')     ,
            i_s_sig_i           => (others => '0')     ,
            i_s_sig_j           => (others => '0')     ,
            
            i_s_valid   		=> i_s_axis.s_tvalid   ,
            o_s_ready		    => o_s_axis.s_tready   ,
            
            --Master side signals
            o_m_aclk    	    => open                , 
            o_m_aresetn	        => open                , 
            
            o_m_sig_a   		=> s_s_axis_i.s_tdata  ,
            o_m_sig_b   		=> s_s_axis_i.s_tuser  ,
            o_m_sig_c(0)   		=> s_s_axis_i.s_tlast  ,
            o_m_sig_d   		=> open ,
            o_m_sig_e   		=> open                ,
            o_m_sig_f           => open                ,
            o_m_sig_g           => open                ,
            o_m_sig_h           => open                ,
            o_m_sig_i           => open                ,
            o_m_sig_j           => open                ,

            o_m_valid   		=> s_s_axis_i.s_tvalid ,
            i_m_ready		    => s_s_axis_o.s_tready             
        );

        --Output FIFO
        u_axis_output_fifo : entity cl_axi_common.axi_register_fifo
        generic map (
            G_SIG_A_WIDTH          => G_DATA_WIDTH_AXIS,
            G_SIG_B_WIDTH          => G_USER_WIDTH_AXIS,
            G_SIG_C_WIDTH          => 1,
            G_SIG_D_WIDTH          => G_DATA_WIDTH_AXIS/8,
            G_SIG_E_WIDTH          => 1,
            G_SIG_F_WIDTH          => 1,
            G_SIG_G_WIDTH          => 1,
            G_SIG_H_WIDTH          => 1,
            G_SIG_I_WIDTH          => 1,
            G_SIG_J_WIDTH          => 1,
            G_FIFO_DEPTH           => G_FIFO_DEPTH
        )
        port map(
                    
            --Slave side signals
            i_s_aclk		    => i_clk	           , 
            i_s_aresetn	        => i_aresetn           ,

            i_s_sig_a   		=> s_m_axis_o.s_tdata  ,
            i_s_sig_b   		=> s_m_axis_o.s_tuser  ,
            i_s_sig_c(0)   		=> s_m_axis_o.s_tlast  ,
            i_s_sig_d   		=> (others => '0')  ,
            i_s_sig_e   		=> (others => '0')     ,
            i_s_sig_f           => (others => '0')     ,
            i_s_sig_g           => (others => '0')     ,
            i_s_sig_h           => (others => '0')     ,
            i_s_sig_i           => (others => '0')     ,
            i_s_sig_j           => (others => '0')     ,
            
            i_s_valid   		=> s_m_axis_o.s_tvalid ,
            o_s_ready		    => s_m_axis_i.s_tready ,
            
            --Master side signals
            o_m_aclk    	    => open                , 
            o_m_aresetn	        => open                , 
            
            o_m_sig_a   		=> o_m_axis.s_tdata    ,
            o_m_sig_b   		=> o_m_axis.s_tuser    ,
            o_m_sig_c(0)   		=> o_m_axis.s_tlast    ,
            o_m_sig_d   		=> open                ,
            o_m_sig_e   		=> open                ,
            o_m_sig_f           => open                ,
            o_m_sig_g           => open                ,
            o_m_sig_h           => open                ,
            o_m_sig_i           => open                ,
            o_m_sig_j           => open                ,

            o_m_valid   		=> o_m_axis.s_tvalid   ,
            i_m_ready		    => i_m_axis.s_tready          
        );
    end generate fifo_generate;

    --------------------------------------------------------------------------------------------------------------------
    --Connect records directly when there are no FIFOs
    no_fifo_generate : if (G_ADD_FIFOS = "NO") generate
        s_s_axis_i <= i_s_axis;
        o_s_axis   <= s_s_axis_o;
        o_m_axis   <= s_m_axis_o;
        s_m_axis_i <= i_m_axis;
    end generate no_fifo_generate;

    --------------------------------------------------------------------------------------------------------------------
    --FSM instance
    u_axi_protocol_fsm : entity ip_axi_protocol.axi_protocol_fsm
    generic map(
        G_DATA_WIDTH_AXIS	 => G_DATA_WIDTH_AXIS  ,                                         
        G_USER_WIDTH_AXIS	 => G_USER_WIDTH_AXIS  ,       
        G_AXI4_DATA_WIDTH    => G_AXI4_DATA_WIDTH  ,                                                                          
        G_AXIL_DATA_WIDTH    => G_AXIL_DATA_WIDTH  ,
        G_WORD_WIDTH         => G_WORD_WIDTH       ,                                     
        G_AXI_ADDR_WIDTH     => G_AXI_ADDR_WIDTH   ,                                        
        G_AXI_ID_WIDTH       => G_AXI_ID_WIDTH     ,                                       
        G_AXI_AWUSER_WIDTH   => G_AXI_AWUSER_WIDTH ,      
        G_MODE               => G_MODE                                    
    )
    port map(	
        i_clk 			     => i_clk           ,                                            
        i_aresetn			 => i_aresetn       ,                                            
        o_m_axi_mosi         => o_m_axi_mosi    ,
        i_m_axi_miso         => i_m_axi_miso    ,
        o_m_axil_mosi        => o_m_axil_mosi   ,
        i_m_axil_miso        => i_m_axil_miso   ,
        i_s_axis 			 => s_s_axis_i   	,
        o_s_axis  			 => s_s_axis_o      ,
        o_m_axis			 => s_m_axis_o      ,
        i_m_axis			 => s_m_axis_i  
    );

end rtl;