----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Adam
-- 
-- Create Date: 10/07/2022
-- Design Name: axi_protocol_fsm
-- Module Name: axi_protocol_fsm.vhd
-- Project Name: axi_protocol_fsm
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

--Declare entity
entity axi_protocol_fsm is
	generic(
            G_DATA_WIDTH_AXIS	 :integer 	:= 8;                                           --Width of the AXIS data bus
            G_USER_WIDTH_AXIS	 :integer 	:= 1;                                           --Width of the AXIS user bus
            G_AXI4_DATA_WIDTH    :integer   := 32;                                          --Width of AXI Full data bus - must be a 'power of 2' multiple of G_WORD_WIDTH (e.g. 1x, 2x, 4x)
            G_AXIL_DATA_WIDTH    :integer   := 32;                                          --Width of AXI Lite data bus - must be a 'power of 2' multiple of G_WORD_WIDTH (e.g. 1x, 2x, 4x)
            G_WORD_WIDTH         :integer   := 32;                                          --Width of the words being sent via the comms block
            G_AXI_ADDR_WIDTH     :integer   := 32;                                          --Width of AXI Address Bus
            G_AXI_ID_WIDTH       :integer   := 8;                                           --Width of AXI ID Bus
            G_AXI_AWUSER_WIDTH   :integer   := 1;                                           --Width of AXI AW User bus
            G_MODE               :string    := "SYNC"                                       --Can be either "SYNC" (eg for SPI/I2C) or "ASYNC" (eg for UART)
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
		
end entity axi_protocol_fsm;

architecture rtl of axi_protocol_fsm is 

    -----------------------------------------------------------------------------------------------
	--function to return maximum of two integers
    function f_max(a : integer; b : integer) return integer is
    begin
        if (a >= b) then
            return a;
        else
            return b;
        end if;
    end function f_max;

    -----------------------------------------------------------------------------------------------
    --Constants
    constant C_SINGLE_READ            : std_logic_vector(7 downto 0) := x"05";
    constant C_SINGLE_WRITE           : std_logic_vector(7 downto 0) := x"09";
    constant C_BURST_READ             : std_logic_vector(7 downto 0) := x"0A";
    constant C_BURST_WRITE            : std_logic_vector(7 downto 0) := x"50";
   
    constant C_NUMB_ADDR_BYTES        : integer := G_AXI_ADDR_WIDTH/G_DATA_WIDTH_AXIS;
    constant C_NUMB_LENGTH_BYTES      : integer := 1;
    constant C_NUMB_AXIL_DATA_BYTES   : integer := G_AXIL_DATA_WIDTH/G_DATA_WIDTH_AXIS;
    constant C_NUMB_AXI4_DATA_BYTES   : integer := G_AXI4_DATA_WIDTH/G_DATA_WIDTH_AXIS;
    constant C_BYTES_PER_WORD         : integer := G_WORD_WIDTH/G_DATA_WIDTH_AXIS;
    constant C_MAX_NUMB_BYTES         : integer := f_max(f_max(C_NUMB_AXIL_DATA_BYTES, C_NUMB_AXI4_DATA_BYTES), C_NUMB_ADDR_BYTES);
    constant C_MAX_DATA_WIDTH         : integer := f_max(G_AXIL_DATA_WIDTH, G_AXI4_DATA_WIDTH);
    constant C_ZERO_PAD               : std_ulogic_vector(G_DATA_WIDTH_AXIS-1 downto 0) := (others => '0');
    constant C_DUMMY_WORDS            : integer := 3;
    constant C_DUMMY_BYTES            : integer := C_DUMMY_WORDS * G_WORD_WIDTH/G_DATA_WIDTH_AXIS;
    constant C_BUFFER_SIZE            : integer := 32;

    constant C_AXIL_SHIFT             : integer := G_AXIL_DATA_WIDTH/G_WORD_WIDTH - 1;  --Used to scale the message length to the correct value
    constant C_AXI4_SHIFT             : integer := G_AXI4_DATA_WIDTH/G_WORD_WIDTH - 1;  --Used to scale the message length to the correct value

    -----------------------------------------------------------------------------------------------
    --Types
    type t_fsm is (idle, address, length, dummy, write_payload, read_payload, crc, write_axil, write_axi, read_axi, read_axil);
    type t_op_fsm is (idle, output);
    type t_array is array (0 to C_BUFFER_SIZE-1) of std_logic_vector(C_MAX_DATA_WIDTH-1 downto 0);

    -----------------------------------------------------------------------------------------------
    --FSM states
    signal s_current_state : t_fsm;
    signal s_op_state      : t_op_fsm;

    --master read / write AXI4
    signal s_axi4_wdata_state   : ip_axi_protocol.axi_protocol_axi4_pkg.t_m_tx_data_state_axi;
    signal s_axi4_rdata_state   : ip_axi_protocol.axi_protocol_axi4_pkg.t_m_rx_data_state_axi;

    --master read / write AXIL
    signal s_axil_wdata_state   : ip_axi_protocol.axi_protocol_axil_pkg.t_m_tx_data_state_axil;
    signal s_axil_rdata_state   : ip_axi_protocol.axi_protocol_axil_pkg.t_m_rx_data_state_axil;

    -----------------------------------------------------------------------------------------------
    --Signals
    signal s_command            : std_logic_vector(G_DATA_WIDTH_AXIS-1 downto 0);
    signal s_address            : std_logic_vector((C_NUMB_ADDR_BYTES * 8)-1 downto 0);
    signal s_length             : unsigned(G_DATA_WIDTH_AXIS*2-1 downto 0);
    signal s_length_axi         : std_logic_vector(G_DATA_WIDTH_AXIS-1 downto 0);
    signal s_buf_cnt            : unsigned(G_DATA_WIDTH_AXIS*2-1 downto 0);
    signal s_byte_pos           : integer range 0 to C_MAX_NUMB_BYTES; 
    signal s_num_bytes          : integer range 0 to C_MAX_NUMB_BYTES; 
    signal s_axi_type           : integer range 0 to 2; 
    signal s_s_tready           : std_logic;
    signal s_write_buffer       : t_array := (others=>(others=>'0'));
    signal s_read_buffer        : t_array := (others=>(others=>'0'));
    signal s_write_buffer_temp  : std_logic_vector(C_MAX_DATA_WIDTH-1 downto 0);
    signal s_read_buffer_temp   : std_logic_vector(C_MAX_DATA_WIDTH-1 downto 0);

    --axil lite data interface 
    signal s_axil_data          : std_ulogic_vector(G_AXIL_DATA_WIDTH-1 downto 0);
    signal s_axil_valid         : std_ulogic;
    signal s_axi_valid          : std_ulogic;
    signal s_axil_idata         : std_ulogic_vector(G_AXIL_DATA_WIDTH-1 downto 0);

    --axi data interface
    signal s_axi4_odata         : std_ulogic_vector(G_AXI4_DATA_WIDTH-1 downto 0);
    signal s_axi4_id            : std_ulogic_vector(G_AXI_ID_WIDTH-1 downto 0);
    signal s_axi4_user          : std_ulogic_vector(G_AXI_AWUSER_WIDTH-1 downto 0);
    signal s_axi4_idata         : std_ulogic_vector(G_AXI4_DATA_WIDTH-1 downto 0);
    signal s_wptr               : unsigned(7 downto 0);
    signal s_rptr               : unsigned(7 downto 0);

    --axi mstream 
    signal s_opptr              : unsigned(8 downto 0);
    signal s_byte_end           : unsigned(G_DATA_WIDTH_AXIS*2-1 downto 0);
    signal s_start              : std_logic;
    signal s_dummy              : std_logic;
    signal s_dummy_flag         : std_logic;
    signal s_op_byte            : integer range 0 to C_MAX_NUMB_BYTES; 
    signal s_byte_count         : unsigned(G_DATA_WIDTH_AXIS*2-1 downto 0);
    signal s_write_byte_count   : unsigned(G_DATA_WIDTH_AXIS*2-1 downto 0); 

begin
    
    o_s_axis.s_tready <= s_s_tready;

    -----------------------------------------------------------------------------------------------
    --Main FSM
    FSM : process(i_clk, i_aresetn )
    begin 

        -----------------------------------------------------------------------------------------------
        --Reset
        if (i_aresetn = '0') then 
            s_axi_type          <= 0;
            s_num_bytes         <= 0;
            s_s_tready          <= '0';
            s_axil_valid        <= '0';
            s_axi_valid         <= '0';
            s_start             <= '0';
            s_dummy             <= '0';
            s_axil_data         <= (others =>'0');
            s_command           <= (others =>'0');
            s_address           <= (others =>'0');
            s_byte_pos          <= C_NUMB_ADDR_BYTES;
            s_buf_cnt           <= (others =>'0');
            s_axi4_id           <= (others =>'0');
            s_axi4_user         <= (others =>'0');
            s_wptr              <= (others =>'0');
            s_rptr              <= (others =>'0');
            s_axi4_idata        <= (others =>'0');
            s_length            <= (others =>'0');
            s_length_axi        <= (others =>'0');
            s_write_buffer      <= (others => (others =>'0'));
            s_read_buffer       <= (others => (others =>'0'));
            s_write_buffer_temp <= (others =>'0');
            s_axil_idata        <= (others =>'0');
            s_axi4_odata        <= (others =>'0');
            s_write_byte_count  <= (others => '0');
            s_current_state     <= idle;
            s_axi4_wdata_state  <= START;
            s_axi4_rdata_state  <= START;
            s_axil_wdata_state  <= START; 
            s_axil_rdata_state  <= START;
            o_m_axi_mosi <= (
                s_axi_awid      =>(others=>'0'),  
                s_axi_awaddr    =>(others=>'0'),  
                s_axi_awlen     =>(others=>'0'),  
                s_axi_awsize    =>(others=>'0'),  
                s_axi_awburst   =>(others=>'0'),  
                s_axi_awlock    => '0',                                      
                s_axi_awcache   =>(others=>'0'),
                s_axi_awprot    =>(others=>'0'),
                s_axi_awqos     =>(others=>'0'),
                s_axi_awuser    =>(others=>'0'),
                s_axi_awvalid   => '0', 
                --write data
                s_axi_wdata     =>(others=>'0'),
                s_axi_wstrb     =>(others=>'0'),
                s_axi_wlast     => '0',                                     
                s_axi_wuser     =>(others=>'0'), 
                s_axi_wvalid    => '0',  
                --write response
                s_axi_bready    => '0', 
                --read address
                s_axi_arid      =>(others=>'0'), 
                s_axi_araddr    =>(others=>'0'), 
                s_axi_arlen     =>(others=>'0'), 
                s_axi_arsize    =>(others=>'0'), 
                s_axi_arburst   =>(others=>'0'), 
                s_axi_arlock    => '0',                                      
                s_axi_arcache   =>(others=>'0'),
                s_axi_arprot    =>(others=>'0'),
                s_axi_arqos     =>(others=>'0'),
                s_axi_aruser    =>(others=>'0'),
                s_axi_arvalid   => '0', 
                --read data
                s_axi_rready    => '0'                                      
            );
            o_m_axil_mosi <= (
                --Write address
                s_axi_awaddr    =>(others=>'0'),                 
                s_axi_awprot    =>(others=>'0'), 
                s_axi_awvalid   =>'0',
                --write dat
                s_axi_wdata     =>(others=>'0'),
                s_axi_wstrb     =>(others=>'0'),
                s_axi_wvalid    =>'0',
                s_axi_bready    =>'0',
                --read addres
                s_axi_araddr    =>(others=>'0'),              
                s_axi_arprot    =>(others=>'0'), 
                s_axi_arvalid   =>'0',
                --read dat
                s_axi_rready    =>'0'
            );
        elsif rising_edge(i_clk) then
            s_s_tready  <= '1';
            s_start     <= '0';
            s_dummy     <= '0';
            case s_current_state is
                
                -----------------------------------------------------------------------------------------------
                --Idle state
                when idle => -- to do needs to check the command is valid
                    s_buf_cnt <= (others =>'0');
                    if (i_s_axis.s_tvalid = '1' and s_s_tready = '1') and 
                        (i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0) = C_SINGLE_READ  or
                        i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0) = C_SINGLE_WRITE or
                        i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0) = C_BURST_WRITE  or 
                        i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0) = C_BURST_READ)  then
                            s_s_tready <= '0';
                            s_command <= i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0);
                            s_current_state <= address;
                            s_byte_pos <= C_NUMB_ADDR_BYTES;
                    end if;

                -----------------------------------------------------------------------------------------------
                --Address read state
                when address =>

                    --If all address bytes have been received then latch address
                    if s_byte_pos = 0 then
                        s_s_tready <= '0';
                        s_byte_pos <= C_NUMB_LENGTH_BYTES;

                        --Set number of bytes flag based on message type.
                        if s_command = C_SINGLE_READ or s_command = C_SINGLE_WRITE then
                            s_num_bytes <= C_NUMB_AXIL_DATA_BYTES;
                        elsif s_command = C_BURST_READ or s_command = C_BURST_WRITE then
                            s_num_bytes <= C_NUMB_AXI4_DATA_BYTES;
                        end if;

                        --Initiate outputting of dummy bytes to SPI FIFO when doing a read
                        if (s_command = C_SINGLE_READ or s_command = C_BURST_READ) and G_MODE = "SYNC" then
                            s_dummy <= '1';
                        end if;

                        s_current_state <= length;  
                        
                    --Latch address words
                    elsif i_s_axis.s_tvalid = '1' and s_s_tready = '1'  then
                        s_address <= s_address(s_address'length-G_DATA_WIDTH_AXIS-1 downto 0) & i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0);
                        s_byte_pos <= s_byte_pos - 1;
                        if s_byte_pos = 1 then 
                            s_s_tready <= '0';
                        end if; 
                    end if;

                -----------------------------------------------------------------------------------------------
                --Read length state
                when length => 
                    s_write_byte_count <= (others => '0');
                    s_dummy <= '0';
                    if s_byte_pos = 0 then
                        s_s_tready <= '0';

                        --Decode command and move to appropriate state
                        if s_command = C_SINGLE_READ then
                            s_current_state <= read_axil; 
                            s_axi_type      <= 1;
                        elsif s_command = C_BURST_READ then 
                            s_current_state <= read_axi;
                            s_axi_type      <= 2;
                        elsif s_command = C_SINGLE_WRITE then
                            s_buf_cnt       <= (others =>'0');
                            s_byte_pos      <= C_NUMB_AXIL_DATA_BYTES;
                            s_current_state <= write_payload;
                        elsif s_command = C_BURST_WRITE then
                            s_buf_cnt       <= (others =>'0');
                            s_byte_pos      <= C_NUMB_AXI4_DATA_BYTES;
                            s_current_state <= write_payload;
                        end if;    

                    --Latch length when AXIS is valid
                    elsif i_s_axis.s_tvalid = '1' and s_s_tready = '1'  then

                        s_length <= (unsigned(i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0)) + 1 ) * to_unsigned(C_BYTES_PER_WORD, G_DATA_WIDTH_AXIS);

                        --Align length to the output data bus width by dividing the message length by the ratio of bus width to word width
                        if s_command = C_SINGLE_READ or s_command = C_SINGLE_WRITE then
                            s_length_axi        <= std_logic_vector(shift_right(unsigned(i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0)), C_AXIL_SHIFT));
                        elsif s_command = C_BURST_READ or s_command = C_BURST_WRITE then 
                            s_length_axi        <= std_logic_vector(shift_right(unsigned(i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0)), C_AXI4_SHIFT));
                        end if;

                        s_byte_pos <= s_byte_pos - 1;
                        s_s_tready <= '0';

                    end if;

                -----------------------------------------------------------------------------------------------
                --AXIL single word read
                when read_axil =>  
                    ip_axi_protocol.axi_protocol_axil_pkg.m_rx_data(s_address, s_axil_data, s_axil_valid, o_m_axil_mosi, i_m_axil_miso, s_axil_rdata_state);  
                    
                    if s_axil_valid = '1' then 
                        s_start <= '1';
                        s_read_buffer(C_DUMMY_WORDS)(G_AXIL_DATA_WIDTH-1 downto 0) <= s_axil_data;
                    end if;

                    if (s_axil_rdata_state = DONE) then
                        s_current_state <= read_payload;
                    end if;
                
                -----------------------------------------------------------------------------------------------
                --AXI4 burst read
                when read_axi =>

                    ip_axi_protocol.axi_protocol_axi4_pkg.m_rx_data(s_address, s_length_axi, s_axi4_user, s_axi4_id, s_axi4_odata, s_axi4_user, s_axi_valid, s_rptr, o_m_axi_mosi, i_m_axi_miso, s_axi4_rdata_state);  

                    if s_axi_valid = '1' then 
                        s_start <= '1';
                        s_read_buffer(to_integer(s_rptr+C_DUMMY_WORDS))(G_AXI4_DATA_WIDTH-1 downto 0) <= s_axi4_odata;
                    end if;

                    if (s_axi4_rdata_state = DONE) then
                        s_current_state <= idle;
                    end if;

                -----------------------------------------------------------------------------------------------
                --Read write data payload from SPI block
                when write_payload =>
                    -- new commnet
                    if s_buf_cnt(7 downto 0) = unsigned(s_length_axi) then 
                        s_s_tready <= '0';
                        if s_command = C_SINGLE_WRITE then
                            s_axil_idata <= s_write_buffer(0)(G_AXIL_DATA_WIDTH-1 downto 0); 
                            s_current_state <= write_axil;
                        else 
                            --s_axi4_idata <= s_write_buffer(to_integer(s_wptr))(G_AXI4_DATA_WIDTH-1 downto 0);
                            s_current_state <= write_axi;
                        end if;
                    else
                        --Handle case where only a partial AXI word has been requested
                        --Continue shifting the buffer until the words are in the correct place
                        if s_write_byte_count = s_length and s_byte_pos /= 0 then
                            s_write_buffer_temp <= s_write_buffer_temp(s_write_buffer_temp'length-G_DATA_WIDTH_AXIS-1 downto 0) & std_ulogic_vector(to_unsigned(0, G_DATA_WIDTH_AXIS));
                            s_byte_pos <= s_byte_pos - 1;  

                        --Once a whole AXI word has been buffered increment the buffer pointer
                        elsif s_byte_pos = 0 then 
                            s_s_tready <= '0';
                            s_byte_pos <= s_num_bytes;
                            s_write_buffer(to_integer(s_buf_cnt)) <= s_write_buffer_temp;
                            s_buf_cnt <= s_buf_cnt + 1;  

                        --Shift register to buffer incoming SPI words into AXI words
                        elsif (i_s_axis.s_tvalid = '1' and s_s_tready = '1')  then
                            s_write_buffer_temp <= s_write_buffer_temp(s_write_buffer_temp'length-G_DATA_WIDTH_AXIS-1 downto 0) & i_s_axis.s_tdata(G_DATA_WIDTH_AXIS-1 downto 0);
                            s_byte_pos <= s_byte_pos - 1;  
                            s_write_byte_count <= s_write_byte_count + 1;
                            if s_byte_pos = 1 then 
                                s_s_tready <= '0';
                            end if;   
                        end if;
                    end if;

                -----------------------------------------------------------------------------------------------
                --Burst write over AXI4
                when write_axi =>  
                    s_s_tready <= '0';
                    s_axi4_idata <= s_write_buffer(to_integer(s_wptr))(G_AXI4_DATA_WIDTH-1 downto 0);
                    ip_axi_protocol.axi_protocol_axi4_pkg.m_tx_data(s_address, s_length_axi, s_axi4_user, s_axi4_id, s_axi4_idata, s_axi4_user, s_wptr, o_m_axi_mosi, i_m_axi_miso, s_axi4_wdata_state);
                    if (s_axi4_wdata_state = DONE) then
                        s_current_state <= idle;
                    end if;    

                -----------------------------------------------------------------------------------------------
                --Single write over AXIL
                when write_axil =>  
                    s_s_tready <= '0';
                    s_axil_idata <= s_write_buffer(0)(G_AXIL_DATA_WIDTH-1 downto 0);
                    ip_axi_protocol.axi_protocol_axil_pkg.m_tx_data(s_address, s_axil_idata, o_m_axil_mosi, i_m_axil_miso, s_axil_wdata_state);  
                    if (s_axil_wdata_state = DONE) then
                        s_current_state <= idle;
                    end if;

                -----------------------------------------------------------------------------------------------
                --Read payload
                when read_payload =>
                    s_current_state <= idle;

                -----------------------------------------------------------------------------------------------
                when others => null;
            end case;
        end if;

    end process;

    -----------------------------------------------------------------------------------------------
    --Secondary FSM - sends read data to SPI block
    process(i_clk, i_aresetn)
    begin
        if (i_aresetn = '0') then 
            o_m_axis.s_tvalid   <= '0';
            o_m_axis.s_tdata    <= (others =>'0');
            o_m_axis.s_tuser    <= (others =>'0');
            o_m_axis.s_tlast    <= '0';
            s_opptr             <= (others => '0');
            s_byte_end          <= (others => '0');
            s_read_buffer_temp  <= (others =>'0');
            s_dummy_flag        <= '0';
            s_op_byte           <= C_NUMB_AXIL_DATA_BYTES;
            s_op_state          <= idle;
            s_byte_count        <= (others => '0');
        elsif rising_edge(i_clk) then 
            case s_op_state is  

                -----------------------------------------------------------------------------------------------
                --Idle state
                when idle => 
                    --Output dummy words when required
                    if s_dummy = '1' then 
                        s_byte_count <= (others => '0');
                        s_opptr <= (others => '0');
                        s_byte_end <= to_unsigned(C_DUMMY_BYTES, s_byte_end'length);
                        s_read_buffer_temp <= s_read_buffer(0);
                        s_op_byte <= C_BYTES_PER_WORD;
                        s_dummy_flag <= '1';
                        s_op_state <= output;
                    --Output data words
                    elsif s_start = '1' then
                        s_byte_count <= to_unsigned(C_DUMMY_BYTES, s_byte_end'length);
                        s_opptr <= to_unsigned(C_DUMMY_WORDS, s_opptr'length);
                        s_byte_end <=  s_length + to_unsigned(C_DUMMY_BYTES, s_byte_end'length);
                        s_op_byte <= s_num_bytes;
                        s_read_buffer_temp <= s_read_buffer(C_DUMMY_WORDS); 
                        s_dummy_flag <= '0';
                        s_op_state <= output;
                    end if;

                -----------------------------------------------------------------------------------------------
                --Output data to SPI block
                when output =>
                    o_m_axis.s_tvalid <= '0';

                    --When the correct number of bytes have been sent return to idle
                    --This is based on bytes to handle the case where a non-integer number of AXI words may be requested
                    if s_byte_count = s_byte_end then 
                        s_op_state <= idle;
                        s_opptr <= s_opptr + 1;
                    else
                        if i_m_axis.s_tready = '1' then    
                            
                            --Increment message buffer pointer and reset byte pointer, also load new word
                            if s_op_byte = 0 then 

                                if s_dummy_flag = '1' then
                                    s_op_byte <= C_BYTES_PER_WORD;
                                else
                                    s_op_byte <= s_num_bytes;
                                end if;

                                s_opptr <= s_opptr + 1;
                                s_read_buffer_temp <= s_read_buffer(to_integer(s_opptr) + 1); 

                            --Loop through selected word and output bytes
                            else
                                o_m_axis.s_tvalid <= '1';
                                
                                --If AXIL slice data from correct part of buffer
                                if s_axi_type = 1  then 
                                    o_m_axis.s_tdata <= s_read_buffer_temp(C_NUMB_AXIL_DATA_BYTES*G_DATA_WIDTH_AXIS-1 downto C_NUMB_AXIL_DATA_BYTES*G_DATA_WIDTH_AXIS-G_DATA_WIDTH_AXIS);
                                --If AXI4-full slice data from correct part of buffer
                                elsif s_axi_type = 2  then
                                    o_m_axis.s_tdata <= s_read_buffer_temp(C_NUMB_AXI4_DATA_BYTES*G_DATA_WIDTH_AXIS-1 downto C_NUMB_AXI4_DATA_BYTES*G_DATA_WIDTH_AXIS-G_DATA_WIDTH_AXIS);
                                end if;

                                s_read_buffer_temp <= s_read_buffer_temp(s_read_buffer_temp'length-G_DATA_WIDTH_AXIS-1 downto 0) & C_ZERO_PAD;
                                s_op_byte <= s_op_byte - 1; 
                                s_byte_count <= s_byte_count + 1;
                            end if;     
                        end if;      
                    end if;
            end case;
        end if;

    end process;

end architecture;