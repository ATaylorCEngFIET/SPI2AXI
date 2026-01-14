----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Adam
-- 
-- Create Date: 10/07/2022
-- Design Name: axi_protocol_wrapper 
-- Module Name: axi_protocol_wrapper.vhd
-- Project Name: axi_protocol
-- Target Devices: ALL
-- Tool Versions: ALL
-- Description: Wrapper for the AXI Module under test so we can connect to cocotb 
-- AXI Stream 
-- 
-- Dependencies: ip_axi_spi_controller, cl_common, cl_axi_common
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
use ip_axi_protocol.protocol_pkg.all;

--Declare entity
entity axi_protocol_wrapper is
  generic (
    G_DATA_WIDTH      : integer := 8; --Width of the AXIS data bus
    G_USER_WIDTH      : integer := 8; --Width of the AXIS user bus
    G_AXI_DATA_WIDTH  : integer := 32; 
    G_AXI_ADDR_WIDTH  : integer := 32 
  );
  port (
    --Master clock & reset
    i_clk           : in std_ulogic; --System clock
    i_aresetn       : in std_ulogic; --System reset, async active low

    --AXI4 Master IF 

    --Write address
    m_axi_awid      : out std_ulogic_vector(7 downto 0);    
    m_axi_awaddr    : out std_ulogic_vector(G_AXI_ADDR_WIDTH-1 downto 0);  
    m_axi_awlen     : out std_ulogic_vector(7 downto 0);                   
    m_axi_awsize    : out std_ulogic_vector(2 downto 0);                   
    m_axi_awburst   : out std_ulogic_vector(1 downto 0);                   
    m_axi_awlock    : out std_ulogic;                                      
    m_axi_awcache   : out std_ulogic_vector(3 downto 0);                   
    --m_axi_awprot    : out std_ulogic_vector(2 downto 0);                   
    m_axi_awqos     : out std_ulogic_vector(3 downto 0);                   
    m_axi_awuser    : out std_ulogic_vector(0 downto 0);
    m_axi_awvalid   : out std_ulogic;
    --write data
    m_axi_wdata     : out std_ulogic_vector(G_AXI_DATA_WIDTH-1 downto 0);  
    m_axi_wstrb     : out std_ulogic_vector(G_AXI_DATA_WIDTH/8-1 downto 0);
    m_axi_wlast     : out std_ulogic;                                      
    m_axi_wuser     : out std_ulogic_vector(0 downto 0); 
    m_axi_wvalid    : out std_ulogic; 
    --write response
    m_axi_bready    : out std_ulogic;
    --read address
    m_axi_arid      : out std_ulogic_vector(7 downto 0);    
    m_axi_araddr    : out std_ulogic_vector(G_AXI_ADDR_WIDTH-1 downto 0);  
    m_axi_arlen     : out std_ulogic_vector(7 downto 0);                   
    m_axi_arsize    : out std_ulogic_vector(2 downto 0);                   
    m_axi_arburst   : out std_ulogic_vector(1 downto 0);                   
    m_axi_arlock    : out std_ulogic;                                      
    m_axi_arcache   : out std_ulogic_vector(3 downto 0);                   
    --m_axi_arprot    : out std_ulogic_vector(2 downto 0);                   
    m_axi_arqos     : out std_ulogic_vector(3 downto 0);                   
    m_axi_aruser    : out std_ulogic_vector(0 downto 0);
    m_axi_arvalid   : out std_ulogic; 
    --read data
    m_axi_rready    : out std_ulogic;
    
    --write address
    m_axi_awready   : in std_ulogic;
    --write data
    m_axi_wready    : in std_ulogic;
    --write response
    m_axi_bid       : in std_ulogic_vector(7 downto 0);    
    m_axi_bresp     : in std_ulogic_vector(1 downto 0);                   
    m_axi_buser     : in std_ulogic_vector(0 downto 0); 
    m_axi_bvalid    : in std_ulogic;
    --read address
    m_axi_arready   : in std_ulogic;
    --read data       
    m_axi_rid       : in std_ulogic_vector(7 downto 0);    
    m_axi_rdata     : in std_ulogic_vector(31 downto 0);  
    m_axi_rresp     : in std_ulogic_vector(1 downto 0);                   
    m_axi_rlast     : in std_ulogic;                                      
    m_axi_ruser     : in std_ulogic_vector(0 downto 0); 
    m_axi_rvalid    : in std_ulogic; 

    --AXIL Master IF
    --Write address
    m_axil_awaddr    : out std_ulogic_vector(G_AXI_ADDR_WIDTH-1 downto 0);                  
    --m_axil_awprot    : out std_ulogic_vector(2 downto 0);                   
    m_axil_awvalid   : out std_ulogic;
    m_axil_awready   : in std_ulogic;
    --write data
    m_axil_wdata     : out std_ulogic_vector(G_AXI_DATA_WIDTH-1 downto 0);  
   -- m_axil_wstrb     : out std_ulogic_vector(G_AXI_DATA_WIDTH/8-1 downto 0);
    m_axil_wvalid    : out std_ulogic; 
    --write response 
    m_axil_bready    : out std_ulogic;
    --read address 
    m_axil_araddr    : out std_ulogic_vector(G_AXI_ADDR_WIDTH-1 downto 0);               
    --m_axil_arprot    : out std_ulogic_vector(2 downto 0);                   
    m_axil_arvalid   : out std_ulogic; 
    --read data
    m_axil_rready    : out std_ulogic;   
 
    --write data 
    m_axil_wready    : in std_ulogic;
    --write response 
    m_axil_bresp     : in std_ulogic_vector(1 downto 0);                   
    m_axil_bvalid    : in std_ulogic;
    --read address 
    m_axil_arready   : in std_ulogic;
    --read data        
    m_axil_rdata     : in std_ulogic_vector(G_AXI_DATA_WIDTH-1 downto 0);  
    m_axil_rresp     : in std_ulogic_vector(1 downto 0);                   
    m_axil_rvalid    : in std_ulogic;  

    --AXIS input data recieved over module interface e.g. SPI / UART 
    s_axi_s_tdata : in std_ulogic_vector(G_DATA_WIDTH - 1 downto 0);
    s_axi_s_tuser : in std_ulogic_vector(G_USER_WIDTH - 1 downto 0);
    s_axi_s_tlast : in std_ulogic;
    s_axi_s_tvalid : in std_ulogic;
    s_axi_s_tready : out std_ulogic;

    --AXIS output data to be transmitted over module interface e.g. SPI / UART
    m_axi_s_tdata : out std_ulogic_vector(G_DATA_WIDTH - 1 downto 0);
    m_axi_s_tuser : out std_ulogic_vector(G_USER_WIDTH - 1 downto 0);
    m_axi_s_tlast : out std_ulogic;
    m_axi_s_tvalid : out std_ulogic;
    m_axi_s_tready : in std_ulogic
);

end entity axi_protocol_wrapper;

architecture rtl of axi_protocol_wrapper is

signal open_axi_wstrb        : std_ulogic_vector(G_AXI_DATA_WIDTH/8-1 downto 0);
signal open_m_axil_awprot    : std_ulogic_vector(2 downto 0);
signal open_m_axil_arprot    : std_ulogic_vector(2 downto 0);   
signal open_m_axi_awprot     : std_ulogic_vector(2 downto 0);
signal open_m_axi_arprot     : std_ulogic_vector(2 downto 0);

  component axi_protocol is
    generic (
      G_DATA_WIDTH_AXIS: integer := 8; --Width of the AXIS data bus
      G_USER_WIDTH_AXIS: integer := 8  --Width of the AXIS user bus   
    );
    port (
      --Master clock & reset 
      i_clk                   : in std_ulogic; --System clock
      i_aresetn               : in std_ulogic; --System reset, async active low

      --AXI4 Master IF 
      o_m_axi_mosi            : out ip_axi_protocol.axi_protocol_axi4_pkg.r_axi4_mosi;
      i_m_axi_miso            : in  ip_axi_protocol.axi_protocol_axi4_pkg.r_axi4_miso;

      --AXIL Master IF
      o_m_axil_mosi           : out ip_axi_protocol.axi_protocol_axil_pkg.r_axil_mosi;
      i_m_axil_miso           : in  ip_axi_protocol.axi_protocol_axil_pkg.r_axil_miso;

      --AXIS input data recieved over module interface e.g. SPI / UART 
      i_s_axis                : in ip_axi_protocol.axi_protocol_axis_pkg.r_axis_mosi; --Slave AXIS Input ports
      o_s_axis                : out ip_axi_protocol.axi_protocol_axis_pkg.r_axis_miso; --Slave AXIS Output ports

      --AXIS output data to be transmitted over module interface e.g. SPI / UART
      o_m_axis                : out ip_axi_protocol.axi_protocol_axis_pkg.r_axis_mosi; --Master AXIS Output Ports
      i_m_axis                : in ip_axi_protocol.axi_protocol_axis_pkg.r_axis_miso   --Master AXIS Input Ports
    );

  end component axi_protocol;

begin

  axi_wrapper : axi_protocol 
  port map(
    i_clk                         => i_clk,
    i_aresetn                     => i_aresetn,

    --AXI4 Master IF 
    o_m_axi_mosi.s_axi_awid       => m_axi_awid,
    o_m_axi_mosi.s_axi_awaddr     => m_axi_awaddr,
    o_m_axi_mosi.s_axi_awlen      => m_axi_awlen,
    o_m_axi_mosi.s_axi_awsize     => m_axi_awsize,
    o_m_axi_mosi.s_axi_awburst    => m_axi_awburst,
    o_m_axi_mosi.s_axi_awlock     => m_axi_awlock,
    o_m_axi_mosi.s_axi_awcache    => m_axi_awcache,
    o_m_axi_mosi.s_axi_awprot     => open_m_axi_awprot,
    o_m_axi_mosi.s_axi_awqos      => m_axi_awqos,
    o_m_axi_mosi.s_axi_awuser     => m_axi_awuser,
    o_m_axi_mosi.s_axi_awvalid    => m_axi_awvalid,
    o_m_axi_mosi.s_axi_wdata      => m_axi_wdata,
    o_m_axi_mosi.s_axi_wstrb      => m_axi_wstrb,
    o_m_axi_mosi.s_axi_wlast      => m_axi_wlast,
    o_m_axi_mosi.s_axi_wuser      => m_axi_wuser,
    o_m_axi_mosi.s_axi_wvalid     => m_axi_wvalid,
    o_m_axi_mosi.s_axi_bready     => m_axi_bready,
    o_m_axi_mosi.s_axi_arid       => m_axi_arid,
    o_m_axi_mosi.s_axi_araddr     => m_axi_araddr,
    o_m_axi_mosi.s_axi_arlen      => m_axi_arlen,
    o_m_axi_mosi.s_axi_arsize     => m_axi_arsize,
    o_m_axi_mosi.s_axi_arburst    => m_axi_arburst,
    o_m_axi_mosi.s_axi_arlock     => m_axi_arlock,
    o_m_axi_mosi.s_axi_arcache    => m_axi_arcache,
    o_m_axi_mosi.s_axi_arprot     => open_m_axi_arprot,
    o_m_axi_mosi.s_axi_arqos      => m_axi_arqos,
    o_m_axi_mosi.s_axi_aruser     => m_axi_aruser,
    o_m_axi_mosi.s_axi_arvalid    => m_axi_arvalid,
    o_m_axi_mosi.s_axi_rready     => m_axi_rready,
    i_m_axi_miso.s_axi_awready    => m_axi_awready,   
    i_m_axi_miso.s_axi_wready     => m_axi_wready,   
    i_m_axi_miso.s_axi_bid        => m_axi_bid,   
    i_m_axi_miso.s_axi_bresp      => m_axi_bresp,   
    i_m_axi_miso.s_axi_buser      => m_axi_buser,   
    i_m_axi_miso.s_axi_bvalid     => m_axi_bvalid ,   
    i_m_axi_miso.s_axi_arready    => m_axi_arready,   
    i_m_axi_miso.s_axi_rid        => m_axi_rid,   
    i_m_axi_miso.s_axi_rdata      => m_axi_rdata,   
    i_m_axi_miso.s_axi_rresp      => m_axi_rresp,   
    i_m_axi_miso.s_axi_rlast      => m_axi_rlast,   
    i_m_axi_miso.s_axi_ruser      => m_axi_ruser,   
    i_m_axi_miso.s_axi_rvalid     => m_axi_rvalid,   

    --AXIL Master I,
    o_m_axil_mosi.s_axi_awaddr    => m_axil_awaddr,  
    o_m_axil_mosi.s_axi_awprot    => open_m_axil_awprot,  
    o_m_axil_mosi.s_axi_awvalid   => m_axil_awvalid, 
    --write data  
    o_m_axil_mosi.s_axi_wdata     => m_axil_wdata,   
    o_m_axil_mosi.s_axi_wstrb     => open_axi_wstrb,   
    o_m_axil_mosi.s_axi_wvalid    => m_axil_wvalid,  
    --write respon  
    o_m_axil_mosi.s_axi_bready    => m_axil_bready,  
    --read address  
    o_m_axil_mosi.s_axi_araddr    => m_axil_araddr,  
    o_m_axil_mosi.s_axi_arprot    => open_m_axil_arprot,  
    o_m_axil_mosi.s_axi_arvalid   => m_axil_arvalid, 
    --read data
    o_m_axil_mosi.s_axi_rready    => m_axil_rready,
     --write address
     i_m_axil_miso.s_axi_awready  => m_axil_awready,  
    --write data
    i_m_axil_miso.s_axi_wready    => m_axil_wready,   
    --write response
    i_m_axil_miso.s_axi_bresp     => m_axil_bresp,    
    i_m_axil_miso.s_axi_bvalid    => m_axil_bvalid,   
    --read address
    i_m_axil_miso.s_axi_arready   => m_axil_arready,  
    --read data         
    i_m_axil_miso.s_axi_rdata     => m_axil_rdata,    
    i_m_axil_miso.s_axi_rresp     => m_axil_rresp,    
    i_m_axil_miso.s_axi_rvalid    => m_axil_rvalid,   

    --AXIS input data recieved over module interface e.g. SPI / UART 
    i_s_axis.s_tdata              => s_axi_s_tdata,
    i_s_axis.s_tuser               => s_axi_s_tuser,
    i_s_axis.s_tlast              => s_axi_s_tlast,
    i_s_axis.s_tvalid             => s_axi_s_tvalid,
    o_s_axis.s_tready             => s_axi_s_tready,

    --AXIS output data to be transmitted over module interface e.g. SPI / UART
    o_m_axis.s_tdata              => m_axi_s_tdata,
    o_m_axis.s_tuser               => m_axi_s_tuser,
    o_m_axis.s_tlast              => m_axi_s_tlast,
    o_m_axis.s_tvalid             => m_axi_s_tvalid,
    i_m_axis.s_tready             => m_axi_s_tready
  );

end architecture;