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

package protocol_pkg is
        
    -----------------------------------------------------------------------------------------------
    --Constants used to define the commands 
    constant C_SINGLE_READ         : std_logic_vector(7 downto 0) := x"05";
    constant C_SINGLE_WRITE        : std_logic_vector(7 downto 0) := x"09";
    constant C_BURST_READ          : std_logic_vector(7 downto 0) := x"0A";
    constant C_BURST_WRITE         : std_logic_vector(7 downto 0) := x"50";

    constant C_NUMB_ADDR_BYTES     : integer := 4;
    constant C_NUMB_LENGTH_BYTES   : integer := 1;
    constant C_NUMB_DATA_BYTES     : integer := 4;
    constant C_NUMB_CRC_BYTES      : integer := 4;   
    constant C_MAX_NUMB_BYTES      : integer := 4; -- max number of the above constant for number of bytes 
                               
end package protocol_pkg;

library ieee;
use ieee.STD_LOGIC_1164.ALL;
use ieee.NUMERIC_STD.ALL;

package axi_protocol_axil_pkg is
        
    -----------------------------------------------------------------------------------------------
    --AXIL constants - can be used to parameterise test benches
    constant C_AXI_DATA_WIDTH      : integer      := 32;
    constant C_AXI_ADDR_WIDTH      : integer      := 32;

    constant C_TOTAL_WIDTH_MOSI    : integer      := C_AXI_ADDR_WIDTH * 2 + C_AXI_DATA_WIDTH + C_AXI_DATA_WIDTH/8 +  11;
    constant C_TOTAL_WIDTH_MISO    : integer      := C_AXI_DATA_WIDTH +  9;

    -----------------------------------------------------------------------------------------------
    --AXIL master out signals
    type r_axil_mosi is record
        --Write address
        s_axi_awaddr    : std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);                  
        s_axi_awprot    : std_ulogic_vector(2 downto 0);                   
        s_axi_awvalid   : std_ulogic;
        --write data
        s_axi_wdata     : std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);  
        s_axi_wstrb     : std_ulogic_vector(C_AXI_DATA_WIDTH/8-1 downto 0);
        s_axi_wvalid    : std_ulogic; 
        --write response
        s_axi_bready    : std_ulogic;
        --read address
        s_axi_araddr    : std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);               
        s_axi_arprot    : std_ulogic_vector(2 downto 0);                   
        s_axi_arvalid   : std_ulogic; 
        --read data
        s_axi_rready    : std_ulogic;                                      
    end record r_axil_mosi;
    
    -----------------------------------------------------------------------------------------------
    --AXIL master in signals
    type r_axil_miso is record
        --write address
        s_axi_awready   : std_ulogic;
        --write data
        s_axi_wready    : std_ulogic;
        --write response
        s_axi_bresp     : std_ulogic_vector(1 downto 0);                   
        s_axi_bvalid    : std_ulogic;
        --read address
        s_axi_arready   : std_ulogic;
        --read data       
        s_axi_rdata     : std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);  
        s_axi_rresp     : std_ulogic_vector(1 downto 0);                   
        s_axi_rvalid    : std_ulogic;   
    end record r_axil_miso;

    -----------------------------------------------------------------------------------------------
    --Procedure FSM types.  A signal of this type needs to be created at the higher level
    --and passed to any procedure calls.  This signal will track the procedure state.
    type t_m_tx_data_state_axil is (START, CHECK_ADDR_RESP, WRITE_DATA, RESP_READY, CHECK_RESP, DONE);
    type t_m_rx_data_state_axil is (START, CHECK_ADDR_RESP, READ_DATA, DONE);
    type t_s_rx_data_state_axil is (WAIT_FOR_ADDR, END_OF_ADDR, RECEIVE_DATA, SEND_RESP, DONE);
    type t_s_tx_data_state_axil is (WAIT_FOR_ADDR, END_OF_ADDR, SEND_DATA, DONE);

    -----------------------------------------------------------------------------------------------
    --Master procedures
    --Procedure for writing to a slave
    procedure m_tx_data (               signal i_addr     : in    std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   --Write address
                                        signal i_data     : in    std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   --Signal to pass data to the WDATA output.  This should be connected to the data source.
                                        signal axi4_mosi  : out   r_axil_mosi;                                      --AXI4 MOSI record containing AXI4 output signals from the master
                                        signal axi4_miso  : in    r_axil_miso;                                      --AXI$ MISO record containing AXI4 input signals to the master. 
                                        signal io_state   : inout t_m_tx_data_state_axil);                               --Signal to track the procedure state.

    --Procedure for reading from a slave
    procedure m_rx_data (               signal i_addr     : in    std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   --Read address
                                        signal o_data     : out   std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   --Data read from the slave
                                        signal o_valid    : out   std_ulogic;                                       --Qualifier for the read data and user data
                                        signal axi4_mosi  : out   r_axil_mosi;                                      --AXI4 MOSI record containing AXI4 output signals from the master
                                        signal axi4_miso  : in    r_axil_miso;                                      --AXI$ MISO record containing AXI4 input signals to the master. 
                                        signal io_state   : inout t_m_rx_data_state_axil);                               --Signal to track the procedure state.

    -----------------------------------------------------------------------------------------------
    --Slave procedures
    --Procedure for receving write data from a master
    procedure s_rx_data (               signal o_addr     : out   std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   --Read address
                                        signal o_data     : out   std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   --Data that was written to the slave
                                        signal o_valid    : out   std_ulogic;                                       --Data qualifier
                                        signal axi4_mosi  : in    r_axil_mosi;                                      --AXI4 MOSI record containing AXI4 input signals to the slave
                                        signal axi4_miso  : out   r_axil_miso;                                      --AXI$ MISO record containing AXI4 output signals from the master. 
                                        signal io_state   : inout t_s_rx_data_state_axil);                               --Signal to track the procedure state.

    --Procedure for sending read data to a master
    procedure s_tx_data (               signal o_addr     : out   std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   --Read address
                                        signal i_data     : in    std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   --Signal to pass data to the RDATA output.  This should be connected to the data source.
                                        signal axi4_mosi  : in    r_axil_mosi;                                      --AXI4 MOSI record containing AXI4 inp  
                                        signal axi4_miso  : out   r_axil_miso;                                      --AXI$ MISO record containing AXI4 out 
                                        signal io_state   : inout t_s_tx_data_state_axil);                               --Signal to track the procedure state. 
    
    -----------------------------------------------------------------------------------------------
    --Type conversion functions                                  
    function f_from_axil_mosi (record_in : r_axil_mosi) return std_logic_vector;
    function f_from_axil_miso (record_in : r_axil_miso) return std_logic_vector;
    function f_to_axil_mosi (vector_in : std_logic_vector(C_TOTAL_WIDTH_MOSI - 1 downto 0)) return r_axil_mosi;
    function f_to_axil_miso (vector_in : std_logic_vector(C_TOTAL_WIDTH_MISO - 1 downto 0)) return r_axil_miso;

end package axi_protocol_axil_pkg;

package body axi_protocol_axil_pkg is 
    
    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------
    -- Type conversion functions
    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------

    -----------------------------------------------------------------------------------------------

    -- f_from_axil_mosi imlementation
    function f_from_axil_mosi (record_in : r_axil_mosi) return std_logic_vector is
        variable v_signal_temp : std_logic_vector(C_TOTAL_WIDTH_MOSI - 1 downto 0);
    begin
        v_signal_temp :=   record_in.s_axi_awaddr  
                            & record_in.s_axi_awprot  
                            & record_in.s_axi_awvalid 
                            & record_in.s_axi_wdata   
                            & record_in.s_axi_wstrb   
                            & record_in.s_axi_wvalid  
                            & record_in.s_axi_bready  
                            & record_in.s_axi_araddr  
                            & record_in.s_axi_arprot  
                            & record_in.s_axi_arvalid 
                            & record_in.s_axi_rready;  

        return v_signal_temp;
    end function;    

    -----------------------------------------------------------------------------------------------

    -- f_from_r_axil_miso imlementation
    function f_from_axil_miso (record_in : r_axil_miso) return std_logic_vector is
        variable v_signal_temp : std_logic_vector(C_TOTAL_WIDTH_MISO - 1 downto 0);
    begin
        v_signal_temp :=   record_in.s_axi_awready  
                            & record_in.s_axi_wready   
                            & record_in.s_axi_bresp    
                            & record_in.s_axi_bvalid   
                            & record_in.s_axi_arready  
                            & record_in.s_axi_rdata    
                            & record_in.s_axi_rresp    
                            & record_in.s_axi_rvalid;   

        return v_signal_temp;
    end function;

    -----------------------------------------------------------------------------------------------

    -- f_to_axil_mosi imlementation
    function f_to_axil_mosi (vector_in : std_logic_vector(C_TOTAL_WIDTH_MOSI - 1 downto 0)) return r_axil_mosi is
        variable v_record_temp : r_axil_mosi;
        variable v_start : integer;
    begin

        v_start := 0;

        v_record_temp.s_axi_awaddr  := vector_in(C_AXI_ADDR_WIDTH - 1 downto v_start);
        v_start := v_start + C_AXI_ADDR_WIDTH;

        v_record_temp.s_axi_awprot  := vector_in(2 + v_start downto v_start);
        v_start := v_start + 3; 

        v_record_temp.s_axi_awvalid := vector_in(v_start downto v_start)(v_start);  
        v_start := v_start + 1;

        v_record_temp.s_axi_wdata   := vector_in(C_AXI_DATA_WIDTH + v_start -1 downto v_start);  
        v_start := v_start + C_AXI_DATA_WIDTH;

        v_record_temp.s_axi_wstrb   := vector_in(C_AXI_DATA_WIDTH/8 + v_start -1 downto v_start);
        v_start := v_start + C_AXI_DATA_WIDTH/8;

        v_record_temp.s_axi_wvalid  := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_bready  := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_araddr  := vector_in(C_AXI_ADDR_WIDTH + v_start -1 downto v_start); 
        v_start := v_start + C_AXI_ADDR_WIDTH;

        v_record_temp.s_axi_arprot  := vector_in(2 + v_start downto v_start);       
        v_start := v_start + 3;

        v_record_temp.s_axi_arvalid := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_rready  := vector_in(v_start downto v_start)(v_start);                                 

        return v_record_temp;
    end function;

    -----------------------------------------------------------------------------------------------

    -- f_to_axil_miso imlementation
    function f_to_axil_miso (vector_in : std_logic_vector(C_TOTAL_WIDTH_MISO - 1 downto 0)) return r_axil_miso is
        variable v_record_temp : r_axil_miso;
        variable v_start : integer;
    begin

        v_start := 0;

        v_record_temp.s_axi_awready := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;
    
        v_record_temp.s_axi_wready  := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_bresp   := vector_in(1 + v_start downto v_start);                   
        v_start := v_start + 2;

        v_record_temp.s_axi_bvalid  := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_arready := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_rdata   := vector_in(C_AXI_DATA_WIDTH + v_start -1 downto v_start);  
        v_start := v_start + C_AXI_DATA_WIDTH;

        v_record_temp.s_axi_rresp   := vector_in(1 + v_start downto v_start);                   
        v_start := v_start + 2;

        v_record_temp.s_axi_rvalid  := vector_in(v_start downto v_start)(v_start); 
        
        return v_record_temp;
    end function;

    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------
    -- Master access procedures
    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------

    -----------------------------------------------------------------------------------------------
    --Procedure for writing to a slave
    procedure m_tx_data (               signal i_addr     : in    std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   
                                        signal i_data     : in    std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   
                                        signal axi4_mosi  : out   r_axil_mosi;                                      
                                        signal axi4_miso  : in    r_axil_miso;                                      
                                        signal io_state   : inout t_m_tx_data_state_axil) is
    
    begin
        
        case io_state is
            --Send write address
            when START =>

                axi4_mosi.s_axi_awaddr  <= i_addr;
                axi4_mosi.s_axi_awprot  <= (others => '0');
                axi4_mosi.s_axi_awvalid <= '1';
                axi4_mosi.s_axi_wstrb  <=(others=>'1');
                axi4_mosi.s_axi_wdata  <= i_data;
                axi4_mosi.s_axi_wvalid <= '1';

                io_state <= WRITE_DATA;-- CHECK_ADDR_RESP;

            --Wait for slave to acknowledge receipt
            when CHECK_ADDR_RESP =>

                if (axi4_miso.s_axi_awready = '1' ) then

                    axi4_mosi.s_axi_awaddr  <= (others => '0');
                    axi4_mosi.s_axi_awprot  <= (others => '0');
                    axi4_mosi.s_axi_awvalid <= '0';

                    io_state <= WRITE_DATA;
                else
                    io_state <= CHECK_ADDR_RESP;
                end if;

            --Send write data
            when WRITE_DATA => 
            
                if (axi4_miso.s_axi_awready = '1' ) then
                   axi4_mosi.s_axi_awaddr  <= (others => '0');
                   axi4_mosi.s_axi_awprot  <= (others => '0');
                   axi4_mosi.s_axi_awvalid <= '0';
                end if;
                
                axi4_mosi.s_axi_wdata  <= i_data;
                axi4_mosi.s_axi_wvalid <= '1';
                axi4_mosi.s_axi_wstrb  <=(others=>'1');
                if (axi4_miso.s_axi_wready = '1') then     
                    --axi4_mosi.s_axi_wvalid <= '1';           
                    io_state <= RESP_READY;
                else
                    --axi4_mosi.s_axi_wvalid <= '1';
                    io_state <= WRITE_DATA;
                end if;

            --Set response ready
            when RESP_READY =>  
                axi4_mosi.s_axi_wstrb  <=(others=>'0');
                axi4_mosi.s_axi_wvalid <= '0';
                axi4_mosi.s_axi_bready <= '1';

                io_state <= CHECK_RESP;

            --Check the response
            when CHECK_RESP =>

                if (axi4_miso.s_axi_bvalid = '1') then
                    axi4_mosi.s_axi_bready <= '0';
                    io_state <= DONE;
                end if; 

            --Indicate the transaction has completed
            when DONE =>
                io_state <= START;

            when others =>
                io_state <= START;

        end case;

    end procedure m_tx_data;

    -----------------------------------------------------------------------------------------------
    --Procedure for reading from a slave
    procedure m_rx_data (   signal i_addr     : in    std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0); 
                            signal o_data     : out   std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0); 
                            signal o_valid    : out   std_ulogic;                                     
                            signal axi4_mosi  : out   r_axil_mosi;                                    
                            signal axi4_miso  : in    r_axil_miso;                                    
                            signal io_state   : inout t_m_rx_data_state_axil) is    
    begin
                
        case io_state is
            --Send read address
            when START =>

                axi4_mosi.s_axi_araddr  <= i_addr;
                axi4_mosi.s_axi_arprot  <= (others => '0');
                axi4_mosi.s_axi_arvalid <= '1';

                o_valid <= '0';

                io_state <= CHECK_ADDR_RESP;

            --Wait for the slave to acknowledge receipt of the address
            when CHECK_ADDR_RESP =>

                if (axi4_miso.s_axi_arready = '1' ) then

                    axi4_mosi.s_axi_araddr  <= (others => '0');
                    axi4_mosi.s_axi_arprot  <= (others => '0');
                    axi4_mosi.s_axi_arvalid <= '0';

                    io_state <= READ_DATA;
                else
                    io_state <= CHECK_ADDR_RESP;
                end if;

                o_valid <= '0';

            --Read data from the slave
            when READ_DATA =>

                o_data  <= axi4_miso.s_axi_rdata; 

                if (axi4_miso.s_axi_rvalid = '1') then                   
                    o_valid <= '1';
                    io_state <= DONE;
                else
                    o_valid <= '0';
                    io_state <= READ_DATA;
                end if;

                axi4_mosi.s_axi_rready <= '1';
                            
            --Indicate the transaction has completed
            when DONE =>
        
                axi4_mosi.s_axi_rready <= '0';
                o_data  <= (others => '0');
                o_valid <= '0';
                io_state <= START;
            
            when others =>
                io_state <= START;

        end case;

    end procedure m_rx_data;

    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------
    -- Slave access procedures
    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------

    -----------------------------------------------------------------------------------------------
    --Procedure for receving write data from a master
    procedure s_rx_data (       signal o_addr     : out   std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   
                                signal o_data     : out   std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   
                                signal o_valid    : out   std_ulogic;                                       
                                signal axi4_mosi  : in    r_axil_mosi;                                      
                                signal axi4_miso  : out   r_axil_miso;                                      
                                signal io_state   : inout t_s_rx_data_state_axil) is                              
                                                            
    begin

        case io_state is
            --Wait for a write address to be sent by the master
            when WAIT_FOR_ADDR =>
                
                if (axi4_mosi.s_axi_awvalid = '1') then
                    o_addr <= axi4_mosi.s_axi_awaddr;
                    axi4_miso.s_axi_awready <= '1';
                    io_state <= END_OF_ADDR;

                else
                    io_state <= WAIT_FOR_ADDR;
                end if;

                o_data  <= (others => '0');
                o_valid <= '0';
            
            --Clear down acceptance of the address
            when END_OF_ADDR =>

                o_addr   <= (others => '0');                
                axi4_miso.s_axi_awready <= '0';
                o_data  <= (others => '0');
                o_valid <= '0';

                io_state <= RECEIVE_DATA;

            --Receive write data from the master
            when RECEIVE_DATA =>

                if (axi4_mosi.s_axi_wvalid = '1') then
                    io_state <= SEND_RESP;
                    o_data <= axi4_mosi.s_axi_wdata; 
                    o_valid <= '1';
                else
                    io_state <= RECEIVE_DATA;
                    o_valid <= '0';
                end if;

                axi4_miso.s_axi_wready <= '1';
        
                o_addr   <= (others => '0');

            --Send write response
            when SEND_RESP =>

                axi4_miso.s_axi_wready <= '0';
                o_valid <= '0';

                o_valid <= '0';
        
                if (axi4_mosi.s_axi_bready = '1') then

                    axi4_miso.s_axi_bresp  <= "00";
                    axi4_miso.s_axi_bvalid <= '1';

                    io_state <= DONE;

                end if;

            --Indicate transaction has completed
            when DONE =>

                axi4_miso.s_axi_bvalid <= '0';
                o_addr   <= (others => '0');
                o_data  <= (others => '0');
                o_valid <= '0';

                io_state <= WAIT_FOR_ADDR;

            when others =>
                io_state <= WAIT_FOR_ADDR;
        
        end case;


    end procedure s_rx_data;

    -----------------------------------------------------------------------------------------------
    --Procedure for sending read data to a master
    procedure s_tx_data (   signal o_addr     : out   std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);
                            signal i_data     : in    std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);
                            signal axi4_mosi  : in    r_axil_mosi;                                   
                            signal axi4_miso  : out   r_axil_miso;                                   
                            signal io_state   : inout t_s_tx_data_state_axil) is                           
                            
    begin

        case io_state is
            --Wait for the master to send the read address
            when WAIT_FOR_ADDR =>
                
                if (axi4_mosi.s_axi_arvalid = '1') then
                    o_addr   <= axi4_mosi.s_axi_araddr;
                    axi4_miso.s_axi_arready <= '1';
                    io_state <= END_OF_ADDR;
                else
                    io_state <= WAIT_FOR_ADDR;
                end if;
            
            --Clear down the ready signal
            when END_OF_ADDR =>

                o_addr   <= (others => '0');                
                axi4_miso.s_axi_arready <= '0';
                io_state <= SEND_DATA;

            --Send data to the master
            when SEND_DATA =>
                
                axi4_miso.s_axi_rdata  <= i_data;
                axi4_miso.s_axi_rresp  <= "00";

                if (axi4_mosi.s_axi_rready = '1') then           
                    io_state <= DONE;
                    axi4_miso.s_axi_rvalid <= '0';
                else
                    axi4_miso.s_axi_rvalid <= '1';
                    io_state <= SEND_DATA;
                end if;

                o_addr   <= (others => '0');

        --Indicate that the transaction has completed
        when DONE =>

                axi4_miso.s_axi_rvalid <= '0';
                o_addr   <= (others => '0');
                io_state <= WAIT_FOR_ADDR;

            when others =>
                io_state <= WAIT_FOR_ADDR;

        end case;

    end procedure s_tx_data;

end package body axi_protocol_axil_pkg;

            
    

-----------------------------------------------------------------------------------------------
-----------------------------------------------------------------------------------------------
--AXI4 package
library ieee;
use ieee.STD_LOGIC_1164.ALL;
use ieee.NUMERIC_STD.ALL;

package axi_protocol_axi4_pkg is
        
    -----------------------------------------------------------------------------------------------
    --AXI4 constants - can be used to parameterise test benches
    constant C_AXI_AWUSER_WIDTH    : integer      := 1;
    constant C_AXI_BUSER_WIDTH     : integer      := 1;
    constant C_AXI_ARUSER_WIDTH    : integer      := 1;
    constant C_AXI_RUSER_WIDTH     : integer      := 1;
    constant C_AXI_WUSER_WIDTH     : integer      := 1;
    constant C_AXI_DATA_WIDTH      : integer      := 32;
    constant C_AXI_ADDR_WIDTH      : integer      := 32;
    constant C_AXI_ID_WIDTH        : integer      := 8;

    constant C_BURST_TYPE          : std_ulogic_vector(1 downto 0) := "01";  
    constant C_BURST_SIZE          : std_ulogic_vector(2 downto 0) := "001"; 
    constant C_CACHE_TYPE          : std_ulogic_vector(3 downto 0) := "0010"; 

    constant C_TOTAL_WIDTH_MOSI    : integer      := C_AXI_ID_WIDTH * 2 + C_AXI_ADDR_WIDTH * 2+ C_AXI_AWUSER_WIDTH + C_AXI_DATA_WIDTH + C_AXI_DATA_WIDTH/8 + C_AXI_WUSER_WIDTH + C_AXI_ARUSER_WIDTH + 56;
    constant C_TOTAL_WIDTH_MISO    : integer      := C_AXI_ID_WIDTH + C_AXI_BUSER_WIDTH + C_AXI_ID_WIDTH + C_AXI_DATA_WIDTH + C_AXI_RUSER_WIDTH + 10;

    -----------------------------------------------------------------------------------------------
    --AXI4 master out signals
    type r_axi4_mosi is record
        --Write address
        s_axi_awid      : std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);    
        s_axi_awaddr    : std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);  
        s_axi_awlen     : std_ulogic_vector(7 downto 0);                   
        s_axi_awsize    : std_ulogic_vector(2 downto 0);                   
        s_axi_awburst   : std_ulogic_vector(1 downto 0);                   
        s_axi_awlock    : std_ulogic;                                      
        s_axi_awcache   : std_ulogic_vector(3 downto 0);                   
        s_axi_awprot    : std_ulogic_vector(2 downto 0);                   
        s_axi_awqos     : std_ulogic_vector(3 downto 0);                   
        s_axi_awuser    : std_ulogic_vector(C_AXI_AWUSER_WIDTH-1 downto 0);
        s_axi_awvalid   : std_ulogic;
        --write data
        s_axi_wdata     : std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);  
        s_axi_wstrb     : std_ulogic_vector(C_AXI_DATA_WIDTH/8-1 downto 0);
        s_axi_wlast     : std_ulogic;                                      
        s_axi_wuser     : std_ulogic_vector(C_AXI_WUSER_WIDTH-1 downto 0); 
        s_axi_wvalid    : std_ulogic; 
        --write response
        s_axi_bready    : std_ulogic;
        --read address
        s_axi_arid      : std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);    
        s_axi_araddr    : std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);  
        s_axi_arlen     : std_ulogic_vector(7 downto 0);                   
        s_axi_arsize    : std_ulogic_vector(2 downto 0);                   
        s_axi_arburst   : std_ulogic_vector(1 downto 0);                   
        s_axi_arlock    : std_ulogic;                                      
        s_axi_arcache   : std_ulogic_vector(3 downto 0);                   
        s_axi_arprot    : std_ulogic_vector(2 downto 0);                   
        s_axi_arqos     : std_ulogic_vector(3 downto 0);                   
        s_axi_aruser    : std_ulogic_vector(C_AXI_ARUSER_WIDTH-1 downto 0);
        s_axi_arvalid   : std_ulogic; 
        --read data
        s_axi_rready    : std_ulogic;                                      
    end record r_axi4_mosi;
    
    -----------------------------------------------------------------------------------------------
    --AXI4 master in signals
    type r_axi4_miso is record
        --write address
        s_axi_awready   : std_ulogic;
        --write data
        s_axi_wready    : std_ulogic;
        --write response
        s_axi_bid       : std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);    
        s_axi_bresp     : std_ulogic_vector(1 downto 0);                   
        s_axi_buser     : std_ulogic_vector(C_AXI_BUSER_WIDTH-1 downto 0); 
        s_axi_bvalid    : std_ulogic;
        --read address
        s_axi_arready   : std_ulogic;
        --read data       
        s_axi_rid       : std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);    
        s_axi_rdata     : std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);  
        s_axi_rresp     : std_ulogic_vector(1 downto 0);                   
        s_axi_rlast     : std_ulogic;                                      
        s_axi_ruser     : std_ulogic_vector(C_AXI_RUSER_WIDTH-1 downto 0); 
        s_axi_rvalid    : std_ulogic;   
    end record r_axi4_miso;

    -----------------------------------------------------------------------------------------------
    --Procedure FSM types.  A signal of this type needs to be created at the higher level
    --and passed to any procedure calls.  This signal will track the procedure state.
    type t_m_tx_data_state_axi is (START, CHECK_ADDR_RESP, WRITE_DATA, RESP_READY, CHECK_RESP, DONE);
    type t_m_rx_data_state_axi is (START, CHECK_ADDR_RESP, READ_DATA, DONE);
    type t_s_rx_data_state_axi is (WAIT_FOR_ADDR, END_OF_ADDR, RECEIVE_DATA, SEND_RESP, DONE);
    type t_s_tx_data_state_axi is (WAIT_FOR_ADDR, END_OF_ADDR, SEND_DATA, DONE);

    -----------------------------------------------------------------------------------------------
    --Master procedures
    --Procedure for writing to a slave
    procedure m_tx_data (               signal i_addr     : in    std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   --Write address
                                        signal i_len      : in    std_ulogic_vector(7 downto 0);                    --Length of the write data packet
                                        signal i_awuser   : in    std_ulogic_vector(C_AXI_AWUSER_WIDTH-1 downto 0); --AW user data
                                        signal i_id       : in    std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);     --Transaction ID
                                        signal i_data     : in    std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   --Signal to pass data to the WDATA output.  This should be connected to the data source.
                                        signal i_wuser    : in    std_ulogic_vector(C_AXI_WUSER_WIDTH-1 downto 0);  --Signal to pass data to the WUSER output.  This should be connected to the data source.
                                        signal io_ptr     : inout unsigned(7 downto 0);                             --Pointer to track how many data words have been sent.  Can be used to address the data source.
                                        signal axi4_mosi  : out   r_axi4_mosi;                                      --AXI4 MOSI record containing AXI4 output signals from the master
                                        signal axi4_miso  : in    r_axi4_miso;                                      --AXI$ MISO record containing AXI4 input signals to the master. 
                                        signal io_state   : inout t_m_tx_data_state_axi);                               --Signal to track the procedure state.

    --Procedure for reading from a slave
    procedure m_rx_data (               signal i_addr     : in    std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   --Read address
                                        signal i_len      : in    std_ulogic_vector(7 downto 0);                    --Length of data to read
                                        signal i_aruser   : in    std_ulogic_vector(C_AXI_ARUSER_WIDTH-1 downto 0); --Read address user data
                                        signal io_id      : inout std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);     --Transaction ID
                                        signal o_data     : out   std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   --Data read from the slave
                                        signal o_ruser    : out   std_ulogic_vector(C_AXI_RUSER_WIDTH-1 downto 0);  --User data received from the slave
                                        signal o_valid    : out   std_ulogic;                                       --Qualifier for the read data and user data
                                        signal io_ptr     : inout unsigned(7 downto 0);                             --Pointer to track how many data words have been sent.  Can be used to address the data source.
                                        signal axi4_mosi  : out   r_axi4_mosi;                                      --AXI4 MOSI record containing AXI4 output signals from the master
                                        signal axi4_miso  : in    r_axi4_miso;                                      --AXI$ MISO record containing AXI4 input signals to the master. 
                                        signal io_state   : inout t_m_rx_data_state_axi);                               --Signal to track the procedure state.

    -----------------------------------------------------------------------------------------------
    --Slave procedures
    --Procedure for receving write data from a master
    procedure s_rx_data (               signal o_addr     : out   std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   --Read address
                                        signal io_id      : inout std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);     --Transaction ID
                                        signal o_awuser   : out   std_ulogic_vector(C_AXI_AWUSER_WIDTH-1 downto 0); --Address user data that was received
                                        signal o_data     : out   std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   --Data that was written to the slave
                                        signal o_wuser    : out   std_ulogic_vector(C_AXI_WUSER_WIDTH-1 downto 0);  --User data that was written to the slave
                                        signal o_valid    : out   std_ulogic;                                       --Data qualifier
                                        signal i_buser    : in    std_ulogic_vector(C_AXI_BUSER_WIDTH-1 downto 0);  --Response user data
                                        signal io_ptr     : inout unsigned(7 downto 0);                             --Pointer to track how many data words have been received.  Can be used to address the data destination.
                                        signal axi4_mosi  : in    r_axi4_mosi;                                      --AXI4 MOSI record containing AXI4 input signals to the slave
                                        signal axi4_miso  : out   r_axi4_miso;                                      --AXI$ MISO record containing AXI4 output signals from the master. 
                                        signal io_state   : inout t_s_rx_data_state_axi);                               --Signal to track the procedure state.

    --Procedure for sending read data to a master
    procedure s_tx_data (               signal o_addr     : out   std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);   --Read address
                                        signal io_len     : inout std_ulogic_vector(7 downto 0);                    --Requested read length from the master
                                        signal io_id      : inout std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);     --Transaction ID from the master
                                        signal o_aruser   : out   std_ulogic_vector(C_AXI_ARUSER_WIDTH-1 downto 0); --Address user data that was received     
                                        signal i_data     : in    std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);   --Signal to pass data to the RDATA output.  This should be connected to the data source.
                                        signal i_ruser    : in    std_ulogic_vector(C_AXI_RUSER_WIDTH-1 downto 0);  --Signal to pass data to the RUSER output.  This should be connected to the data source.
                                        signal io_ptr     : inout unsigned(7 downto 0);                             --Pointer to track how many data words have been sent.  Can be used to address the data source.
                                        signal axi4_mosi  : in    r_axi4_mosi;                                      --AXI4 MOSI record containing AXI4 inp  
                                        signal axi4_miso  : out   r_axi4_miso;                                      --AXI$ MISO record containing AXI4 out 
                                        signal io_state   : inout t_s_tx_data_state_axi);                               --Signal to track the procedure state. 
            
    -----------------------------------------------------------------------------------------------
    --Type conversion functions                                  
    function f_from_axi4_mosi (record_in : r_axi4_mosi) return std_logic_vector;
    function f_from_axi4_miso (record_in : r_axi4_miso) return std_logic_vector;
    function f_to_axi4_mosi (vector_in : std_logic_vector(C_TOTAL_WIDTH_MOSI - 1 downto 0)) return r_axi4_mosi;
    function f_to_axi4_miso (vector_in : std_logic_vector(C_TOTAL_WIDTH_MISO - 1 downto 0)) return r_axi4_miso;

end package axi_protocol_axi4_pkg;

package body axi_protocol_axi4_pkg is 

    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------
    -- Type conversion functions
    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------

    -----------------------------------------------------------------------------------------------

    -- f_from_axi4_mosi imlementation
    function f_from_axi4_mosi (record_in : r_axi4_mosi) return std_logic_vector is
        variable v_signal_temp : std_logic_vector(C_TOTAL_WIDTH_MOSI - 1 downto 0);
    begin
        v_signal_temp :=  record_in.s_axi_awid    
                        & record_in.s_axi_awaddr  
                        & record_in.s_axi_awlen   
                        & record_in.s_axi_awsize  
                        & record_in.s_axi_awburst 
                        & record_in.s_axi_awlock  
                        & record_in.s_axi_awcache 
                        & record_in.s_axi_awprot  
                        & record_in.s_axi_awqos   
                        & record_in.s_axi_awuser  
                        & record_in.s_axi_awvalid 
                        & record_in.s_axi_wdata   
                        & record_in.s_axi_wstrb   
                        & record_in.s_axi_wlast   
                        & record_in.s_axi_wuser   
                        & record_in.s_axi_wvalid  
                        & record_in.s_axi_bready  
                        & record_in.s_axi_arid    
                        & record_in.s_axi_araddr  
                        & record_in.s_axi_arlen   
                        & record_in.s_axi_arsize  
                        & record_in.s_axi_arburst 
                        & record_in.s_axi_arlock  
                        & record_in.s_axi_arcache 
                        & record_in.s_axi_arprot  
                        & record_in.s_axi_arqos   
                        & record_in.s_axi_aruser  
                        & record_in.s_axi_arvalid 
                        & record_in.s_axi_rready;  

        return v_signal_temp;
    end function;    

    -----------------------------------------------------------------------------------------------

    -- f_from_r_axi4_miso imlementation
    function f_from_axi4_miso (record_in : r_axi4_miso) return std_logic_vector is
        variable v_signal_temp : std_logic_vector(C_TOTAL_WIDTH_MISO - 1 downto 0);
    begin
        v_signal_temp :=  record_in.s_axi_awready 
                        & record_in.s_axi_wready  
                        & record_in.s_axi_bid     
                        & record_in.s_axi_bresp   
                        & record_in.s_axi_buser   
                        & record_in.s_axi_bvalid  
                        & record_in.s_axi_arready 
                        & record_in.s_axi_rid     
                        & record_in.s_axi_rdata   
                        & record_in.s_axi_rresp   
                        & record_in.s_axi_rlast   
                        & record_in.s_axi_ruser   
                        & record_in.s_axi_rvalid;  

        return v_signal_temp;
    end function;

    -----------------------------------------------------------------------------------------------

    -- f_to_axi4_mosi imlementation
    function f_to_axi4_mosi (vector_in : std_logic_vector(C_TOTAL_WIDTH_MOSI - 1 downto 0)) return r_axi4_mosi is
        variable v_record_temp : r_axi4_mosi;
        variable v_start : integer;
    begin

        v_start := 0;

        v_record_temp.s_axi_awid      := vector_in(C_AXI_ID_WIDTH + v_start - 1 downto v_start); 
        v_start := v_start + C_AXI_ID_WIDTH;
    
        v_record_temp.s_axi_awaddr    := vector_in(C_AXI_ADDR_WIDTH + v_start - 1 downto v_start);  
        v_start := v_start + C_AXI_ADDR_WIDTH;

        v_record_temp.s_axi_awlen     := vector_in(7 + v_start downto  v_start);                   
        v_start := v_start + 8;

        v_record_temp.s_axi_awsize    := vector_in(2 + v_start downto  v_start);                   
        v_start := v_start + 3;

        v_record_temp.s_axi_awburst   := vector_in(1 + v_start downto  v_start);                   
        v_start := v_start + 2;

        v_record_temp.s_axi_awlock    := vector_in(v_start downto v_start)(v_start);                                 
        v_start := v_start + 1;

        v_record_temp.s_axi_awcache   := vector_in(3 + v_start downto  v_start);                   
        v_start := v_start + 4;

        v_record_temp.s_axi_awprot    := vector_in(2 + v_start downto  v_start);                   
        v_start := v_start + 3;

        v_record_temp.s_axi_awqos     := vector_in(3 + v_start downto  v_start);                   
        v_start := v_start + 4;

        v_record_temp.s_axi_awuser    := vector_in(C_AXI_AWUSER_WIDTH + v_start - 1 downto v_start);
        v_start := v_start + C_AXI_AWUSER_WIDTH;

        v_record_temp.s_axi_awvalid   := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_wdata     := vector_in(C_AXI_DATA_WIDTH + v_start - 1 downto v_start);  
        v_start := v_start + C_AXI_DATA_WIDTH;

        v_record_temp.s_axi_wstrb     := vector_in(C_AXI_DATA_WIDTH/8 + v_start - 1 downto v_start);
        v_start := v_start + C_AXI_DATA_WIDTH/8;

        v_record_temp.s_axi_wlast     := vector_in(v_start downto v_start)(v_start);                                 
        v_start := v_start + 1;

        v_record_temp.s_axi_wuser     := vector_in(C_AXI_WUSER_WIDTH + v_start - 1 downto v_start); 
        v_start := v_start + C_AXI_WUSER_WIDTH;

        v_record_temp.s_axi_wvalid    := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_bready    := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_arid      := vector_in(C_AXI_ID_WIDTH + v_start - 1 downto v_start);    
        v_start := v_start + C_AXI_ID_WIDTH;

        v_record_temp.s_axi_araddr    := vector_in(C_AXI_ADDR_WIDTH + v_start - 1 downto v_start);  
        v_start := v_start + C_AXI_ADDR_WIDTH;

        v_record_temp.s_axi_arlen     := vector_in(7 + v_start downto  v_start);                   
        v_start := v_start + 8;

        v_record_temp.s_axi_arsize    := vector_in(2 + v_start downto  v_start);                   
        v_start := v_start + 3;

        v_record_temp.s_axi_arburst   := vector_in(1 + v_start downto  v_start);                   
        v_start := v_start + 2;

        v_record_temp.s_axi_arlock    := vector_in(v_start downto v_start)(v_start);                                 
        v_start := v_start + 1;

        v_record_temp.s_axi_arcache   := vector_in(3 + v_start downto  v_start);                   
        v_start := v_start + 4;

        v_record_temp.s_axi_arprot    := vector_in(2 + v_start downto  v_start);                   
        v_start := v_start + 3;

        v_record_temp.s_axi_arqos     := vector_in(3 + v_start downto  v_start);                   
        v_start := v_start + 4;

        v_record_temp.s_axi_aruser    := vector_in(C_AXI_ARUSER_WIDTH + v_start - 1 downto v_start);
        v_start := v_start + C_AXI_ARUSER_WIDTH;

        v_record_temp.s_axi_arvalid   := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_rready    := vector_in(v_start downto v_start)(v_start);                            

        return v_record_temp;
    end function;

    -----------------------------------------------------------------------------------------------

    -- f_to_axi4_miso imlementation
    function f_to_axi4_miso (vector_in : std_logic_vector(C_TOTAL_WIDTH_MISO - 1 downto 0)) return r_axi4_miso is
        variable v_record_temp : r_axi4_miso;
        variable v_start : integer;
    begin

        v_start := 0;

        v_record_temp.s_axi_awready   := vector_in(v_start downto v_start)(v_start);
        v_start := v_start + 1;
    
        v_record_temp.s_axi_wready    := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_bid       := vector_in(C_AXI_ID_WIDTH + v_start - 1 downto v_start);    
        v_start := v_start + C_AXI_ID_WIDTH;

        v_record_temp.s_axi_bresp     := vector_in(1 + v_start downto v_start);                   
        v_start := v_start + 2;

        v_record_temp.s_axi_buser     := vector_in(C_AXI_BUSER_WIDTH + v_start - 1 downto v_start); 
        v_start := v_start + C_AXI_BUSER_WIDTH;

        v_record_temp.s_axi_bvalid    := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_arready   := vector_in(v_start downto v_start)(v_start); 
        v_start := v_start + 1;

        v_record_temp.s_axi_rid       := vector_in(C_AXI_ID_WIDTH + v_start - 1 downto v_start);    
        v_start := v_start + C_AXI_ID_WIDTH;

        v_record_temp.s_axi_rdata     := vector_in(C_AXI_DATA_WIDTH + v_start - 1 downto v_start);  
        v_start := v_start + C_AXI_DATA_WIDTH;

        v_record_temp.s_axi_rresp     := vector_in(1 + v_start downto v_start);                   
        v_start := v_start + 2;

        v_record_temp.s_axi_rlast     := vector_in(v_start downto v_start)(v_start);                                 
        v_start := v_start + 1;

        v_record_temp.s_axi_ruser     := vector_in(C_AXI_RUSER_WIDTH + v_start - 1 downto v_start); 
        v_start := v_start + C_AXI_RUSER_WIDTH;

        v_record_temp.s_axi_rvalid    := vector_in(v_start downto v_start)(v_start); 
        
        return v_record_temp;
    end function;


    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------
    -- Master access procedures
    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------

    -----------------------------------------------------------------------------------------------
    --Procedure for writing to a slave
    procedure m_tx_data (               signal i_addr     : in    std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);  
                                        signal i_len      : in    std_ulogic_vector(7 downto 0); 
                                        signal i_awuser   : in    std_ulogic_vector(C_AXI_AWUSER_WIDTH-1 downto 0);
                                        signal i_id       : in    std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);
                                        signal i_data     : in    std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);
                                        signal i_wuser    : in    std_ulogic_vector(C_AXI_WUSER_WIDTH-1 downto 0);
                                        signal io_ptr     : inout unsigned(7 downto 0);
                                        signal axi4_mosi  : out   r_axi4_mosi; 
                                        signal axi4_miso  : in    r_axi4_miso;
                                        signal io_state   : inout t_m_tx_data_state_axi) is
    
    begin
        
        case io_state is
            --Send write address
            when START =>

                axi4_mosi.s_axi_awid    <= i_id;
                axi4_mosi.s_axi_awaddr  <= i_addr;
                axi4_mosi.s_axi_awlen   <= i_len;
                axi4_mosi.s_axi_awsize  <= C_BURST_SIZE;
                axi4_mosi.s_axi_awburst <= C_BURST_TYPE;
                axi4_mosi.s_axi_awlock  <= '0';
                axi4_mosi.s_axi_awcache <= C_CACHE_TYPE;
                axi4_mosi.s_axi_awprot  <= (others => '0');
                axi4_mosi.s_axi_awqos   <= (others => '0'); 
                axi4_mosi.s_axi_awuser  <= i_awuser;
                axi4_mosi.s_axi_awvalid <= '1';

                io_ptr <= (others => '0');

                io_state <= CHECK_ADDR_RESP;

            --Wait for slave to acknowledge receipt
            when CHECK_ADDR_RESP =>

                if (axi4_miso.s_axi_awready = '1' ) then

                    axi4_mosi.s_axi_awid    <= (others => '0');
                    axi4_mosi.s_axi_awaddr  <= (others => '0');
                    axi4_mosi.s_axi_awlen   <= (others => '0');
                    axi4_mosi.s_axi_awsize  <= (others => '0');
                    axi4_mosi.s_axi_awburst <= (others => '0');
                    axi4_mosi.s_axi_awlock  <= '0';
                    axi4_mosi.s_axi_awcache <= (others => '0');
                    axi4_mosi.s_axi_awprot  <= (others => '0');
                    axi4_mosi.s_axi_awqos   <= (others => '0'); 
                    axi4_mosi.s_axi_awuser  <= (others => '0');
                    axi4_mosi.s_axi_awvalid <= '0';

                    io_state <= WRITE_DATA;
                else
                    io_state <= CHECK_ADDR_RESP;
                end if;

                --io_ptr <= io_ptr + 1;

            --Send write data
            when WRITE_DATA => 
                
                axi4_mosi.s_axi_wdata  <= i_data;
                axi4_mosi.s_axi_wstrb  <= (others => '1');
                axi4_mosi.s_axi_wuser  <= i_wuser;
                axi4_mosi.s_axi_wvalid <= '1';
                axi4_mosi.s_axi_wlast  <= '0';

                if (axi4_miso.s_axi_wready = '1') then                
                    io_ptr <= io_ptr + 1;
                else 
                    io_ptr <= io_ptr;
                end if;

                if(io_ptr = unsigned(i_len) + 1) then
                    axi4_mosi.s_axi_wlast  <= '1'; 
                    io_ptr <= io_ptr + 1;
                elsif (io_ptr = unsigned(i_len) + 2) then  
                    axi4_mosi.s_axi_wvalid <= '0';
                    axi4_mosi.s_axi_bready <= '1';

                    io_state <= DONE;
                end if;

            --Set response ready
            when RESP_READY =>  

                axi4_mosi.s_axi_wvalid <= '0';
                axi4_mosi.s_axi_bready <= '1';

                io_ptr <= io_ptr;
                
                if (axi4_miso.s_axi_bvalid = '1') then
                    axi4_mosi.s_axi_bready <= '0';
                    io_state <= DONE;
                end if; 

                --io_state <= CHECK_RESP;

            --Check the response
            when CHECK_RESP =>

                if (axi4_miso.s_axi_bvalid = '1') then
                    axi4_mosi.s_axi_bready <= '0';
                    io_state <= DONE;
                end if; 

                    io_ptr <= io_ptr;

            --Indicate the transaction has completed
            when DONE =>
                io_ptr <= (others => '0');
                io_state <= START;

            when others =>
                io_state <= START;

        end case;

    end procedure m_tx_data;

    -----------------------------------------------------------------------------------------------
    --Procedure for reading from a slave
    procedure m_rx_data (   signal i_addr     : in    std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);  
                            signal i_len      : in    std_ulogic_vector(7 downto 0); 
                            signal i_aruser   : in    std_ulogic_vector(C_AXI_ARUSER_WIDTH-1 downto 0);
                            signal io_id      : inout std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);  
                            signal o_data     : out   std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);  
                            signal o_ruser    : out   std_ulogic_vector(C_AXI_RUSER_WIDTH-1 downto 0);
                            signal o_valid    : out   std_ulogic;
                            signal io_ptr     : inout unsigned(7 downto 0);
                            signal axi4_mosi  : out   r_axi4_mosi; 
                            signal axi4_miso  : in    r_axi4_miso;
                            signal io_state   : inout t_m_rx_data_state_axi) is
    
    begin
                
        case io_state is
            --Send read address
            when START =>

                axi4_mosi.s_axi_arid    <= io_id;
                axi4_mosi.s_axi_araddr  <= i_addr;
                axi4_mosi.s_axi_arlen   <= i_len;
                axi4_mosi.s_axi_arsize  <= C_BURST_SIZE;
                axi4_mosi.s_axi_arburst <= C_BURST_TYPE;
                axi4_mosi.s_axi_arlock  <= '0';
                axi4_mosi.s_axi_arcache <= C_CACHE_TYPE;
                axi4_mosi.s_axi_arprot  <= (others => '0');
                axi4_mosi.s_axi_arqos   <= (others => '0'); 
                axi4_mosi.s_axi_aruser  <= i_aruser;
                axi4_mosi.s_axi_arvalid <= '1';

                o_valid <= '0';
                io_ptr <= (others => '1');

                io_state <= CHECK_ADDR_RESP;

            --Wait for the slave to acknowledge receipt of the address
            when CHECK_ADDR_RESP =>

                if (axi4_miso.s_axi_arready = '1' ) then

                    axi4_mosi.s_axi_arid    <= (others => '0');
                    axi4_mosi.s_axi_araddr  <= (others => '0');
                    axi4_mosi.s_axi_arlen   <= (others => '0');
                    axi4_mosi.s_axi_arsize  <= (others => '0');
                    axi4_mosi.s_axi_arburst <= (others => '0');
                    axi4_mosi.s_axi_arlock  <= '0';
                    axi4_mosi.s_axi_arcache <= (others => '0');
                    axi4_mosi.s_axi_arprot  <= (others => '0');
                    axi4_mosi.s_axi_arqos   <= (others => '0'); 
                    axi4_mosi.s_axi_aruser  <= (others => '0');
                    axi4_mosi.s_axi_arvalid <= '0';

                    io_state <= READ_DATA;
                else
                    io_state <= CHECK_ADDR_RESP;
                end if;

                o_valid <= '0';
                io_ptr <= (others => '1');

            --Read data from the slave
            when READ_DATA =>

                io_id   <= axi4_miso.s_axi_rid;   
                o_data  <= axi4_miso.s_axi_rdata; 
                o_ruser <= axi4_miso.s_axi_ruser; 

                if (axi4_miso.s_axi_rvalid = '1') then                   
                    io_ptr  <= io_ptr + 1;
                    o_valid <= '1';
                else
                    io_ptr  <= io_ptr;
                    o_valid <= '0';
                end if;
                    
                if (axi4_miso.s_axi_rlast = '1' and axi4_miso.s_axi_rvalid = '1') then
                    axi4_mosi.s_axi_rready <= '0';
                    io_state <= DONE;
                else
                    axi4_mosi.s_axi_rready <= '1';
                    io_state <= READ_DATA;
                end if;
                            
            --Indicate the transaction has completed
            when DONE =>
        
                io_id   <= (others => '0');
                o_data  <= (others => '0');
                o_ruser <= (others => '0');
    
                io_ptr  <= (others => '1');
                o_valid <= '0';

                io_state <= START;
            
            when others =>
                io_state <= START;

        end case;

    end procedure m_rx_data;

    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------
    -- Slave access procedures
    -----------------------------------------------------------------------------------------------
    -----------------------------------------------------------------------------------------------

    -----------------------------------------------------------------------------------------------
    --Procedure for receving write data from a master
    procedure s_rx_data (       signal o_addr     : out   std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);  
                                signal io_id      : inout std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);  
                                signal o_awuser   : out   std_ulogic_vector(C_AXI_AWUSER_WIDTH-1 downto 0);
                                signal o_data     : out   std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);  
                                signal o_wuser    : out   std_ulogic_vector(C_AXI_WUSER_WIDTH-1 downto 0);
                                signal o_valid    : out   std_ulogic;
                                signal i_buser    : in    std_ulogic_vector(C_AXI_BUSER_WIDTH-1 downto 0);
                                signal io_ptr     : inout unsigned(7 downto 0); 
                                signal axi4_mosi  : in    r_axi4_mosi; 
                                signal axi4_miso  : out   r_axi4_miso;
                                signal io_state   : inout t_s_rx_data_state_axi) is
                                
    begin

        case io_state is
            --Wait for a write address to be sent by the master
            when WAIT_FOR_ADDR =>
                
                if (axi4_mosi.s_axi_awvalid = '1') then

                    io_id  <= axi4_mosi.s_axi_awid;
                    o_addr <= axi4_mosi.s_axi_awaddr;
                    o_awuser <= axi4_mosi.s_axi_awuser;

                    axi4_miso.s_axi_awready <= '1';

                    io_state <= END_OF_ADDR;

                else
                    io_state <= WAIT_FOR_ADDR;
                end if;

                io_ptr  <= (others => '1');
                o_data  <= (others => '0');
                o_wuser <= (others => '0');
                o_valid <= '0';
            
            --Clear down acceptance of the address
            when END_OF_ADDR =>

                io_id    <= (others => '0');
                o_addr   <= (others => '0');
                o_awuser <= (others => '0');
                
                axi4_miso.s_axi_awready <= '0';

                io_ptr  <= (others => '1');
                o_data  <= (others => '0');
                o_wuser <= (others => '0');
                o_valid <= '0';

                io_state <= RECEIVE_DATA;

            --Receive write data from the master
            when RECEIVE_DATA =>

                if (axi4_mosi.s_axi_wvalid = '1') then
                    o_data <= axi4_mosi.s_axi_wdata; 
                    o_wuser <= axi4_mosi.s_axi_wuser; 
                    io_ptr  <= io_ptr + 1;
                    o_valid <= '1';
                else
                    io_ptr <= io_ptr;
                    o_valid <= '0';
                end if;

                if (axi4_mosi.s_axi_wlast = '1' and axi4_mosi.s_axi_wvalid = '1') then
                    io_state <= SEND_RESP;
                    axi4_miso.s_axi_wready <= '0';
                else
                    io_state <= RECEIVE_DATA;
                    axi4_miso.s_axi_wready <= '1';
                end if;
        
                io_id    <= (others => '0');
                o_addr   <= (others => '0');
                o_awuser <= (others => '0');

            --Send write response
            when SEND_RESP =>

                o_valid <= '0';
        
                if (axi4_mosi.s_axi_bready = '1') then

                    axi4_miso.s_axi_bid    <= io_id; 
                    axi4_miso.s_axi_bresp  <= "00";
                    axi4_miso.s_axi_buser  <= i_buser;
                    axi4_miso.s_axi_bvalid <= '1';

                    io_state <= DONE;

                end if;

            --Indicate transaction has completed
            when DONE =>

                axi4_miso.s_axi_bvalid <= '0';

                io_id    <= (others => '0');
                o_addr   <= (others => '0');
                o_awuser <= (others => '0');

                io_ptr  <= (others => '1');
                o_data  <= (others => '0');
                o_wuser <= (others => '0');
                o_valid <= '0';

                io_state <= WAIT_FOR_ADDR;

            when others =>
                io_state <= WAIT_FOR_ADDR;
        
        end case;


    end procedure s_rx_data;

    -----------------------------------------------------------------------------------------------
    --Procedure for sending read data to a master
    procedure s_tx_data (   signal o_addr     : out   std_ulogic_vector(C_AXI_ADDR_WIDTH-1 downto 0);  
                            signal io_len     : inout std_ulogic_vector(7 downto 0); 
                            signal io_id      : inout std_ulogic_vector(C_AXI_ID_WIDTH-1 downto 0);  
                            signal o_aruser   : out   std_ulogic_vector(C_AXI_ARUSER_WIDTH-1 downto 0);
                            signal i_data     : in    std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0); 
                            signal i_ruser    : in    std_ulogic_vector(C_AXI_RUSER_WIDTH-1 downto 0);
                            signal io_ptr     : inout unsigned(7 downto 0);
                            signal axi4_mosi  : in    r_axi4_mosi; 
                            signal axi4_miso  : out   r_axi4_miso;
                            signal io_state   : inout t_s_tx_data_state_axi) is
    
    begin

        case io_state is
            --Wait for the master to send the read address
            when WAIT_FOR_ADDR =>
                
                if (axi4_mosi.s_axi_arvalid = '1') then

                    io_id    <= axi4_mosi.s_axi_arid;
                    o_addr   <= axi4_mosi.s_axi_araddr;
                    io_len    <= axi4_mosi.s_axi_arlen;
                    o_aruser <= axi4_mosi.s_axi_aruser;

                    axi4_miso.s_axi_arready <= '1';

                    io_state <= END_OF_ADDR;

                else
                    io_state <= WAIT_FOR_ADDR;
                end if;

                io_ptr  <= (others => '0');
            
            --Clear down the ready signal
            when END_OF_ADDR =>

                io_id    <= (others => '0');
                o_addr   <= (others => '0');
                o_aruser <= (others => '0');
                
                axi4_miso.s_axi_arready <= '0';

                io_ptr  <= (others => '0');
                io_len    <= io_len;

                io_state <= SEND_DATA;

            --Send data to the master
            when SEND_DATA =>
                
                axi4_miso.s_axi_rid    <= io_id;
                axi4_miso.s_axi_rdata  <= i_data;
                axi4_miso.s_axi_rresp  <= "00";
                axi4_miso.s_axi_rlast  <= '0';
                axi4_miso.s_axi_ruser  <= i_ruser;
                axi4_miso.s_axi_rvalid <= '1';

                if (axi4_mosi.s_axi_rready = '1') then           
                    io_ptr <= io_ptr + 1;
                else
                    io_ptr <= io_ptr;
                end if;

                if (io_ptr < unsigned(io_len) - 2) then
                    io_state <= SEND_DATA;
                    axi4_miso.s_axi_rlast  <= '0';
                elsif (io_ptr = unsigned(io_len)  - 2) then
                    io_state <= DONE;
                    axi4_miso.s_axi_rlast  <= '0';
                end if;
                        
                io_len   <= io_len;
                o_addr   <= (others => '0');
                o_aruser <= (others => '0');

        --Indicate that the transaction has completed
        when DONE =>

                axi4_miso.s_axi_rvalid <= '0';

                io_ptr   <= (others => '0');
                o_addr   <= (others => '0');
                io_len   <= (others => '0');
                o_aruser <= (others => '0');

                io_state <= WAIT_FOR_ADDR;

            when others =>
                io_state <= WAIT_FOR_ADDR;

        end case;

    end procedure s_tx_data;

end package body axi_protocol_axi4_pkg;
    

-----------------------------------------------------------------------------------------------
-----------------------------------------------------------------------------------------------
--AXIS package
library ieee;
use ieee.STD_LOGIC_1164.ALL;
use ieee.NUMERIC_STD.ALL;

package axi_protocol_axis_pkg is
    
    -----------------------------------------------------------------------------------------------
    --AXIS constants - can be used to parameterise test benches
    constant C_AXI_DATA_WIDTH      : integer      := 8;
    constant C_AXI_USER_WIDTH      : integer      := 8;

    constant C_TOTAL_WIDTH         : integer      := C_AXI_USER_WIDTH + C_AXI_DATA_WIDTH + 2;

    -----------------------------------------------------------------------------------------------
    --AXIS master out signals
    type r_axis_mosi is record
        s_tdata  : std_ulogic_vector(C_AXI_DATA_WIDTH-1 downto 0);
        s_tuser  : std_ulogic_vector(C_AXI_USER_WIDTH-1 downto 0);
        s_tlast  : std_ulogic;
        s_tvalid : std_ulogic;                                                                       
    end record r_axis_mosi;
    
    -----------------------------------------------------------------------------------------------
    --AXI4 master in signals
    type r_axis_miso is record
        s_tready : std_ulogic;                                                                       
    end record r_axis_miso;

    -----------------------------------------------------------------------------------------------
    --Type conversion functions   
    function f_from_axis_mosi (record_in : r_axis_mosi) return std_logic_vector;
    function f_from_axis_miso (record_in : r_axis_miso) return std_logic_vector;
    function f_to_axis_mosi (vector_in : std_logic_vector(C_TOTAL_WIDTH - 1 downto 0)) return r_axis_mosi;
    function f_to_axis_miso (vector_in : std_logic_vector(0 downto 0)) return r_axis_miso;
                                
end package axi_protocol_axis_pkg;

package body axi_protocol_axis_pkg is

    -----------------------------------------------------------------------------------------------

    -- f_from_axis_mosi imlementation
    function f_from_axis_mosi (record_in : r_axis_mosi) return std_logic_vector is
        variable v_signal_temp : std_logic_vector(C_TOTAL_WIDTH - 1 downto 0);
    begin
        v_signal_temp :=  record_in.s_tvalid & record_in.s_tdata & record_in.s_tuser & record_in.s_tlast;
        return v_signal_temp;
    end function;    

    -----------------------------------------------------------------------------------------------

    -- f_from_r_axis_miso imlementation
    function f_from_axis_miso (record_in : r_axis_miso) return std_logic_vector is
        variable v_signal_temp : std_logic_vector(0 downto 0);
    begin
        v_signal_temp(0) := record_in.s_tready;
        return v_signal_temp;
    end function;

    -----------------------------------------------------------------------------------------------

    -- f_to_axis_mosi imlementation
    function f_to_axis_mosi (vector_in : std_logic_vector(C_TOTAL_WIDTH - 1 downto 0)) return r_axis_mosi is
        variable v_record_temp : r_axis_mosi;
        variable v_start : integer;
    begin
        v_start := 0;
        
        v_record_temp.s_tdata  := vector_in(C_AXI_DATA_WIDTH - 1 downto v_start);
        v_start := v_start + C_AXI_DATA_WIDTH;
        
        v_record_temp.s_tuser   := vector_in(C_AXI_USER_WIDTH + v_start - 1 downto v_start);
        v_start := v_start + C_AXI_USER_WIDTH;
        
        v_record_temp.s_tlast  := vector_in(v_start downto v_start)(v_start);
        v_start := v_start + 1;
        
        v_record_temp.s_tvalid := vector_in(v_start downto v_start)(v_start);

        return v_record_temp;
    end function;

    -----------------------------------------------------------------------------------------------

    -- f_to_axis_miso imlementation
    function f_to_axis_miso (vector_in : std_logic_vector(0 downto 0)) return r_axis_miso is
        variable v_record_temp : r_axis_miso;
        variable v_start : integer;
    begin
        v_record_temp.s_tready := vector_in(0 downto 0)(0);
        return v_record_temp;
    end function;

end package body axi_protocol_axis_pkg;