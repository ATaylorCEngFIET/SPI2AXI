----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Richard
-- 
-- Create Date: 10/07/2022
-- Design Name: slave_spi_fsm
-- Module Name: slave_spi_fsm.vhd
-- Project Name: ip_axi_spi_controller
-- Target Devices: Xilinx, Zynq
-- Tool Versions: Vivado
-- Description: SPI slave FSM.  This FSM will provide an SPI slave for reading and
--              and writing data.  Data to be written is loaded in via an AXIS
--              FIFO.  Read data is stored in an output AXIS FIFO.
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

--Declare entity
entity slave_spi_fsm is
	generic(
			--Mode settings
			G_CS_MODE			:std_ulogic := '0';                                         --Chip select mode, sets the active level of CS
			G_SCLK_MODE			:std_ulogic := '0';	                                        --SCLK mode, sets the idle level of SCLK
			G_DATA_WIDTH		:integer := 8;                                              --Width of the AXIS data bus
			G_USER_WIDTH		:integer := 8;                                              --Width of the AXIS user bus
            G_BIT_ORDER         :string  := "LSB"                                           --Can be either MSB or LSB              
	);
	port(	
			--Master clock & reset
			i_clk 			     :in std_ulogic;                                            --System clock
			i_aresetn			 :in std_ulogic;                                            --System reset, async active low
			     
			--SPI signals     
			i_sdi 			     :in  std_ulogic;                                           --Serial data in (synchronised)
            o_sdo 			     :out std_ulogic;                                           --Serial data out
            i_sclk               :in  std_ulogic;                                           --Serial clock - not synchronised
            i_sclk_active_edge	 :in  std_ulogic;                                           --SCLK active edge from edge detector (synchronised)
			i_sclk_inactive_edge :in  std_ulogic;                                           --SCLK inactive edge from edge detector (synchronised)
			i_cs 			     :in  std_ulogic;                                           --Chip select (synchronised)
 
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
			o_irq				 :out std_ulogic;                                           --Interrupt request outputs
			i_irq_clear			 :in  std_ulogic                                            --Interrupt clear
		);
		
end entity slave_spi_fsm;

architecture behaviour of slave_spi_fsm is

    -----------------------------------------------------------------------------------------------
	--Function to return log to base 2 of a number
	function f_log2(val : integer) return integer is
		variable res : natural;
	begin
		for i in 0 to 31 loop
			if (val <= (2 ** i)) then
				res := i;
				exit;
			end if;
		end loop;
		return res;
	end function f_log2;

    -------------------------------------------------------------------------------------------------------------------------------
    --Function to return expected width of different delays, accounts for zero delays
	function f_set_first_bit(val : string) return integer is
		variable res : integer;
	begin
		if(val = "LSB") then
			res := 0;
		else
			res := G_DATA_WIDTH-1;
		end if;
		return res;
	end function f_set_first_bit;

	-----------------------------------------------------------------------------------------------
	--Constants
    constant c_count_width : integer := f_log2(G_DATA_WIDTH);
    constant c_bit_count_max : unsigned(c_count_width -1 downto 0) := unsigned(to_unsigned(G_DATA_WIDTH-1, c_count_width)); 
    constant c_zero : unsigned(c_count_width -1 downto 0) := unsigned(to_unsigned(0, c_count_width)); 
    constant c_first_bit : integer := f_set_first_bit(G_BIT_ORDER); 

    -------------------------------------------------------------------------------------------------------------------------------
    --Types
    type fsm_state is (IDLE, ACTIVE, END_OF_MESSAGE);
    
    -------------------------------------------------------------------------------------------------------------------------------
    --Signals
    signal state : fsm_state;

	signal s_read_word     	    : std_ulogic_vector(G_DATA_WIDTH-1 downto 0);
    signal s_read_word_latched  : std_ulogic_vector(G_DATA_WIDTH-1 downto 0);
	signal s_write_word    	    : std_ulogic_vector(G_DATA_WIDTH-1 downto 0);
	signal s_irq_set	   	    : std_ulogic;
	signal s_tlast    	   	    : std_ulogic;
	signal s_tvalid    	   	    : std_ulogic;
         
    signal s_s_axis_tready		: std_ulogic;
    signal s_m_axis_tuser		: std_ulogic_vector (G_USER_WIDTH-1 downto 0);
    signal s_m_axis_tvalid		: std_ulogic;
    signal s_m_axis_tlast 		: std_ulogic;
    signal s_irq				: std_ulogic;
    signal s_first_word_n 		: std_ulogic;

    signal s_count    			: unsigned(c_count_width-1 downto 0);
    signal s_count_temp 		: unsigned(c_count_width-1 downto 0);
    
    signal s_sdo_shift_reg      : std_ulogic_vector (G_DATA_WIDTH-1 downto 0); 
    signal s_shift_reg_value    : std_ulogic_vector (G_DATA_WIDTH-1 downto 0); 
    signal s_shift_reg_load     : std_ulogic;
    signal s_sclk               : std_ulogic;            

begin

    -------------------------------------------------------------------------------------------------------------------------------
    --Set interrupts and clear when requested
	s_irq  <= '0' when (i_irq_clear = '1' or i_aresetn ='0') else (s_irq or s_irq_set);

    --Assign signals to outputs
    o_s_axis_tready	     <= s_s_axis_tready;
    o_m_axis_tdata	     <= s_read_word_latched;
    o_m_axis_tuser	     <= s_m_axis_tuser;
    o_m_axis_tvalid	     <= s_m_axis_tvalid;
    o_m_axis_tlast 	     <= s_m_axis_tlast;
    o_irq			     <= s_irq;
    o_sdo                <= s_sdo_shift_reg(c_first_bit);

    s_m_axis_tuser   <= (others => '0');
    s_sclk <= not i_sclk;

    --Generate inverted counts for changing the bit order and shift registers for clocking out data.
    --The shift registers are in the SPI clock domain and are asynchronously loaded.  This relies on
    --load occuring well clear of the active SPI clock edge.
    lsb_gen : if G_BIT_ORDER = "LSB" generate
        s_count <= s_count_temp; 

        lsb_sr_process : process(s_shift_reg_load, s_sclk,s_count_temp) begin
            if (s_shift_reg_load = '1') then    
                s_sdo_shift_reg <= s_write_word;
            elsif rising_edge(s_sclk) then
              if s_count >= to_unsigned(1,3)  then 
                s_sdo_shift_reg <= '0' & s_sdo_shift_reg(G_DATA_WIDTH-1 downto 1);
              else
                s_sdo_shift_reg <= s_sdo_shift_reg;
              end if;
            end if;
        end process;

    end generate lsb_gen;

    msb_gen : if G_BIT_ORDER = "MSB" generate
        s_count <= c_bit_count_max - s_count_temp;

        msb_sr_process : process(s_shift_reg_load, s_sclk) begin
            if (s_shift_reg_load = '1') then    
                s_sdo_shift_reg <= s_write_word;
            elsif rising_edge(s_sclk) then
             if s_count >= to_unsigned(1,3)  then 
                s_sdo_shift_reg <= s_sdo_shift_reg(G_DATA_WIDTH-2 downto 0) & '0';
             end if;
            end if;
        end process;
    end generate msb_gen;

        -------------------------------------------------------------------------------------------------------------------------------
    --FSM process
	fsm_process : process(i_clk, i_aresetn) begin
		
		if(i_aresetn = '0') then

			state 			  <= IDLE;
			s_m_axis_tlast    <= '0';
			s_m_axis_tvalid   <= '0';
			s_s_axis_tready   <= '0';
			s_irq_set    	  <= '0';
			s_tlast      	  <= '0';
			s_tvalid		  <= '0';
            s_first_word_n    <= '0';
			s_read_word		  <= (others => '0');
			s_write_word	  <= (others => '0'); 
            s_count_temp      <= (others => '0'); 
            s_shift_reg_load  <= '1';

		elsif(rising_edge(i_clk)) then

			case state is
                -------------------------------------------------------------------------------------------------------------------------------
                --Idle state - detect CS going active
				when IDLE =>

                    s_count_temp      <= (others => '0'); 
					s_m_axis_tlast    <= '0';
					s_m_axis_tvalid   <= '0';
					s_irq_set         <= '0';

					if(i_cs = G_CS_MODE) then
						s_s_axis_tready <= '1';
                        s_first_word_n <= '0';
						s_write_word <= i_s_axis_tdata;
						s_tlast <= i_s_axis_tlast;
						s_tvalid <= i_s_axis_tvalid;
                        s_shift_reg_load <= '1';

						state <= ACTIVE;
					end if;
			
                -------------------------------------------------------------------------------------------------------------------------------
                --Read and write data
				when ACTIVE =>

					if ((i_sclk_active_edge = '1') and (s_count_temp = c_bit_count_max)) then

						s_read_word(to_integer(s_count)) <= i_sdi;
                        s_count_temp <= (others => '0');

                        s_shift_reg_load <= '1';

                        if (i_s_axis_tvalid = '1') then
						    s_write_word <= i_s_axis_tdata;
                            s_tlast <= i_s_axis_tlast;
                        else
                            s_write_word <= (others => '0');
                            s_tlast <= '0';
                        end if;

                        s_m_axis_tvalid  <= '0';

                        if (s_tlast = '0') then
                            s_s_axis_tready  <= '1';
                        end if;

					elsif((i_sclk_active_edge = '1') and (s_count_temp = c_zero)) then

                        s_shift_reg_load <= '0';
						s_read_word(to_integer(s_count)) <= i_sdi;
						s_count_temp <= s_count_temp + 1;
                        s_m_axis_tvalid  <= s_first_word_n;
                        s_s_axis_tready  <= '0';
                        s_first_word_n <= '1';

					elsif(i_sclk_active_edge = '1') then

                        s_shift_reg_load <= '0';
						s_read_word(to_integer(s_count)) <= i_sdi;
						s_count_temp <= s_count_temp + 1;
                        s_m_axis_tvalid   <= '0';
                        s_s_axis_tready  <= '0';

					elsif ((i_sclk_inactive_edge = '1')) then

                        s_read_word_latched <= s_read_word;
                        s_shift_reg_load <= '0';
                        s_m_axis_tvalid   <= '0';
                        s_s_axis_tready  <= '0';

					elsif (i_cs = not G_CS_MODE) then

                        s_shift_reg_load <= '0';
						state <= END_OF_MESSAGE;

                    else

                        s_shift_reg_load <= '0';
                        s_m_axis_tvalid   <= '0';
                        s_s_axis_tready  <= '0';

					end if;
                    
                -------------------------------------------------------------------------------------------------------------------------------
                --Carry out end of message actions
				when END_OF_MESSAGE =>

                    s_shift_reg_load <= '0';
					s_m_axis_tvalid   <= '1';
					s_m_axis_tlast    <= '1';
					s_irq_set         <= '1';

					state <= IDLE;

				when others =>
                        state <= IDLE;

				end case; 

		end if;

	end process;

end architecture behaviour;