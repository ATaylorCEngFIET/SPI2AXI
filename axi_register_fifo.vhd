----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Richard
-- 
-- Create Date: 09/07/2022
-- Design Name: axi_register_fifo
-- Module Name: axi_register_fifo.vhd
-- Project Name: cl_axi_common
-- Target Devices: All
-- Tool Versions: All
-- Description: This file contains a generic AXI FIFO implementation.  The AXI FIFO
--              contains sufficient I/O to handle any single AXI channel.  The FIFO
--              can be used to implement AXI slices or to create a standalone FIFO.
--              The FIFO is implemented as a set of registers.
--
--              The FIFO supports asymmetric behaviour.  The generics G_M_WIDTH_RATIO
--              and G_S_WIDTH_RATIO can be used to define asymmetry.  These generics
--              define how many times wider the master/slave side are than the width
--              generics that have been defined.  For symmetric operation set both
--              to 1.  As an asymmetric example, for a 4:1 master to slave ratio set 
--              G_M_WIDTH_RATIO to 4 and G_S_WIDTH_RATIO to 1.
--
-- Dependencies: None
-- Limitations: None
-- 
-- Revision: Revision 1.0 - File Created
--      
-- Additional Comments: 
----------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity axi_register_fifo is
	generic (
		G_SIG_A_WIDTH          : integer := 1;                                    --Signal A width
        G_SIG_B_WIDTH          : integer := 1;                                    --Signal B width
        G_SIG_C_WIDTH          : integer := 1;                                    --Signal C width
        G_SIG_D_WIDTH          : integer := 1;                                    --Signal D width
        G_SIG_E_WIDTH          : integer := 1;                                    --Signal E width
        G_SIG_F_WIDTH          : integer := 1;                                    --Signal F width
        G_SIG_G_WIDTH          : integer := 1;                                    --Signal G width
        G_SIG_H_WIDTH          : integer := 1;                                    --Signal H width
        G_SIG_I_WIDTH          : integer := 1;                                    --Signal I width
        G_SIG_J_WIDTH          : integer := 1;                                    --Signal J width
        G_FIFO_DEPTH           : integer := 2;                                    --Depth of the slice FIFO
        G_M_WIDTH_RATIO        : integer := 1;                                    --How many times the master side is wider than the width generics
        G_S_WIDTH_RATIO        : integer := 1                                     --How many times the slave side is wider than the width generics
	);
	port (
        		
        --Slave side signals
		i_s_aclk		    : in  std_ulogic;                                     --Slave side clock input
		i_s_aresetn	        : in  std_ulogic;                                     --Slave side async active low reset input

        i_s_sig_a   		: in  std_ulogic_vector (G_SIG_A_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal A input on slave side
		i_s_sig_b   		: in  std_ulogic_vector (G_SIG_B_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal B input on slave side
        i_s_sig_c   		: in  std_ulogic_vector (G_SIG_C_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal C input on slave side
        i_s_sig_d   		: in  std_ulogic_vector (G_SIG_D_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal D input on slave side
        i_s_sig_e   		: in  std_ulogic_vector (G_SIG_E_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal E input on slave side
        i_s_sig_f   		: in  std_ulogic_vector (G_SIG_F_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal F input on slave side
		i_s_sig_g   		: in  std_ulogic_vector (G_SIG_G_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal G input on slave side
        i_s_sig_h   		: in  std_ulogic_vector (G_SIG_H_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal H input on slave side
        i_s_sig_i   		: in  std_ulogic_vector (G_SIG_I_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal I input on slave side
        i_s_sig_j   		: in  std_ulogic_vector (G_SIG_J_WIDTH*G_S_WIDTH_RATIO-1 downto 0);   --Signal J input on slave side

        i_s_valid   		: in  std_ulogic;                                     --Valid inout on slave side
		o_s_ready		    : out std_ulogic;                                     --Slave side ready output
		
        --Master side signals
		o_m_aclk    	    : out std_ulogic;                                     --Master side clock output
		o_m_aresetn	        : out std_ulogic;                                     --Master side async active low reset output
		
        o_m_sig_a   		: out std_ulogic_vector (G_SIG_A_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal A output on master side
		o_m_sig_b   		: out std_ulogic_vector (G_SIG_B_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal B output on master side
        o_m_sig_c   		: out std_ulogic_vector (G_SIG_C_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal C output on master side
        o_m_sig_d   		: out std_ulogic_vector (G_SIG_D_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal D output on master side
        o_m_sig_e   		: out std_ulogic_vector (G_SIG_E_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal E output on master side
        o_m_sig_f   		: out std_ulogic_vector (G_SIG_F_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal F output on master side
		o_m_sig_g   		: out std_ulogic_vector (G_SIG_G_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal G output on master side
        o_m_sig_h   		: out std_ulogic_vector (G_SIG_H_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal H output on master side
        o_m_sig_i   		: out std_ulogic_vector (G_SIG_I_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal I output on master side
        o_m_sig_j   		: out std_ulogic_vector (G_SIG_J_WIDTH*G_M_WIDTH_RATIO-1 downto 0);   --Signal J output on master side
       
        o_m_valid   		: out std_ulogic;                                     --Valid output on master side
		i_m_ready		    : in  std_ulogic                                      --Master side ready input
		
	);
end axi_register_fifo;

architecture behaviour of axi_register_fifo is

    constant c_fifo_words : integer := G_FIFO_DEPTH * G_S_WIDTH_RATIO;

    --Signal FIFO types
	type t_sig_a_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_A_WIDTH-1 downto 0);
	type t_sig_b_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_B_WIDTH-1 downto 0);
    type t_sig_c_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_C_WIDTH-1 downto 0);
    type t_sig_d_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_D_WIDTH-1 downto 0);
    type t_sig_e_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_E_WIDTH-1 downto 0);
    type t_sig_f_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_F_WIDTH-1 downto 0);
	type t_sig_g_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_G_WIDTH-1 downto 0);
    type t_sig_h_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_H_WIDTH-1 downto 0);
    type t_sig_i_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_I_WIDTH-1 downto 0);
    type t_sig_j_array is array (0 to c_fifo_words - 1) of std_ulogic_vector (G_SIG_J_WIDTH-1 downto 0);

    --Signal FIFO registers
	signal s_sig_a_reg	: t_sig_a_array;
    signal s_sig_b_reg  : t_sig_b_array;
	signal s_sig_c_reg  : t_sig_c_array;
    signal s_sig_d_reg  : t_sig_d_array;
    signal s_sig_e_reg  : t_sig_e_array;
    signal s_sig_f_reg	: t_sig_f_array;
    signal s_sig_g_reg  : t_sig_g_array;
    signal s_sig_h_reg  : t_sig_h_array;
    signal s_sig_i_reg  : t_sig_i_array;
	signal s_sig_j_reg  : t_sig_j_array;

    --Pointers
    signal s_wr_ptr    : integer range 0  to c_fifo_words - 1;
    signal s_rd_ptr    : integer range 0  to c_fifo_words - 1;
    signal s_fifo_ptr  : integer range -1 to c_fifo_words + 1;

    --Read and write enables
    signal s_wr_en     : std_ulogic;
    signal s_rd_en     : std_ulogic;

    --Full and empty signals
    signal s_full      : std_ulogic;
    signal s_empty     : std_ulogic;

begin
    
    --Assign output signals
    o_m_aresetn <= i_s_aresetn;
	o_m_aclk 	<= i_s_aclk;

    output_map : for i in 0 to G_M_WIDTH_RATIO-1 generate
        o_m_sig_a(G_SIG_A_WIDTH * (i + 1) - 1 downto G_SIG_A_WIDTH * i) <= s_sig_a_reg(s_rd_ptr + i);
        o_m_sig_b(G_SIG_B_WIDTH * (i + 1) - 1 downto G_SIG_B_WIDTH * i) <= s_sig_b_reg(s_rd_ptr + i);
        o_m_sig_c(G_SIG_C_WIDTH * (i + 1) - 1 downto G_SIG_C_WIDTH * i) <= s_sig_c_reg(s_rd_ptr + i);
        o_m_sig_d(G_SIG_D_WIDTH * (i + 1) - 1 downto G_SIG_D_WIDTH * i) <= s_sig_d_reg(s_rd_ptr + i);
        o_m_sig_e(G_SIG_E_WIDTH * (i + 1) - 1 downto G_SIG_E_WIDTH * i) <= s_sig_e_reg(s_rd_ptr + i);
        o_m_sig_f(G_SIG_F_WIDTH * (i + 1) - 1 downto G_SIG_F_WIDTH * i) <= s_sig_f_reg(s_rd_ptr + i);
        o_m_sig_g(G_SIG_G_WIDTH * (i + 1) - 1 downto G_SIG_G_WIDTH * i) <= s_sig_g_reg(s_rd_ptr + i);
        o_m_sig_h(G_SIG_H_WIDTH * (i + 1) - 1 downto G_SIG_H_WIDTH * i) <= s_sig_h_reg(s_rd_ptr + i);
        o_m_sig_i(G_SIG_I_WIDTH * (i + 1) - 1 downto G_SIG_I_WIDTH * i) <= s_sig_i_reg(s_rd_ptr + i);
        o_m_sig_j(G_SIG_J_WIDTH * (i + 1) - 1 downto G_SIG_J_WIDTH * i) <= s_sig_j_reg(s_rd_ptr + i);
    end generate output_map;

    --Create the FIFO read and write enables based on the AXI signals
    s_wr_en     <= i_s_valid and not s_full;
    s_rd_en     <= not s_empty and i_m_ready;

    --Create the output ready and valid signals
    o_s_ready   <= not s_full;
    o_m_valid   <= not s_empty;

    --Create the FIFO full and empty flags
    s_full      <= '1' when s_fifo_ptr >= c_fifo_words - G_S_WIDTH_RATIO + 1 else '0';
    s_empty     <= '1' when s_fifo_ptr < G_M_WIDTH_RATIO else '0';

    ----------------------------------------------------------------------------------------------------------
    --FIFO process
    pointer_process : process (i_s_aclk, i_s_aresetn) begin

        if (i_s_aresetn = '0') then

            s_wr_ptr   <= 0;
            s_rd_ptr   <= 0;
            s_fifo_ptr <= 0;
            
        elsif (rising_edge(i_s_aclk)) then

            --If a write occurs then increment the write pointer
            if (s_wr_en = '1' and s_full = '0') then   
                if (s_wr_ptr = c_fifo_words - G_S_WIDTH_RATIO) then
                    s_wr_ptr <= 0;
                else
                    s_wr_ptr <= s_wr_ptr + G_S_WIDTH_RATIO;
                end if;
            end if;

            --If a read occurs increment the read pointer
            if (s_rd_en = '1' and s_empty = '0') then   
                if (s_rd_ptr = c_fifo_words - G_M_WIDTH_RATIO) then
                    s_rd_ptr <= 0;
                else
                    s_rd_ptr <= s_rd_ptr + G_M_WIDTH_RATIO;
                end if;
            end if;

            --Track the FIFO pointer to enable tracking of full and empty
            if (s_wr_en = '1' and s_rd_en = '0') then
                s_fifo_ptr <= s_fifo_ptr + G_S_WIDTH_RATIO;
            elsif (s_wr_en = '0' and s_rd_en = '1') then
                s_fifo_ptr <= s_fifo_ptr - G_M_WIDTH_RATIO;
            elsif (s_wr_en = '1' and s_rd_en = '1') then
                s_fifo_ptr <= s_fifo_ptr + G_S_WIDTH_RATIO - G_M_WIDTH_RATIO;
            end if;

		end if;

    end process;

    --Create the register FIFOs for the signals
	register_process : process (i_s_aclk, i_s_aresetn) begin
	
		if (i_s_aresetn = '0') then

            s_sig_a_reg <= (others => (others => '0'));
            s_sig_b_reg <= (others => (others => '0'));
            s_sig_c_reg <= (others => (others => '0'));
            s_sig_d_reg <= (others => (others => '0'));
            s_sig_e_reg <= (others => (others => '0'));
            s_sig_f_reg <= (others => (others => '0'));
            s_sig_g_reg <= (others => (others => '0'));
            s_sig_h_reg <= (others => (others => '0'));
            s_sig_i_reg <= (others => (others => '0'));
            s_sig_j_reg <= (others => (others => '0'));

        elsif (rising_edge(i_s_aclk)) then
	
            if (s_wr_en = '1') then
                for i in 0 to G_S_WIDTH_RATIO-1 loop
                    s_sig_a_reg(s_wr_ptr + i) <= i_s_sig_a(G_SIG_A_WIDTH * (i + 1) - 1 downto G_SIG_A_WIDTH * i); 
                    s_sig_b_reg(s_wr_ptr + i) <= i_s_sig_b(G_SIG_B_WIDTH * (i + 1) - 1 downto G_SIG_B_WIDTH * i);
                    s_sig_c_reg(s_wr_ptr + i) <= i_s_sig_c(G_SIG_C_WIDTH * (i + 1) - 1 downto G_SIG_C_WIDTH * i);
                    s_sig_d_reg(s_wr_ptr + i) <= i_s_sig_d(G_SIG_D_WIDTH * (i + 1) - 1 downto G_SIG_D_WIDTH * i);
                    s_sig_e_reg(s_wr_ptr + i) <= i_s_sig_e(G_SIG_E_WIDTH * (i + 1) - 1 downto G_SIG_E_WIDTH * i);
                    s_sig_f_reg(s_wr_ptr + i) <= i_s_sig_f(G_SIG_F_WIDTH * (i + 1) - 1 downto G_SIG_F_WIDTH * i); 
                    s_sig_g_reg(s_wr_ptr + i) <= i_s_sig_g(G_SIG_G_WIDTH * (i + 1) - 1 downto G_SIG_G_WIDTH * i);
                    s_sig_h_reg(s_wr_ptr + i) <= i_s_sig_h(G_SIG_H_WIDTH * (i + 1) - 1 downto G_SIG_H_WIDTH * i);
                    s_sig_i_reg(s_wr_ptr + i) <= i_s_sig_i(G_SIG_I_WIDTH * (i + 1) - 1 downto G_SIG_I_WIDTH * i);
                    s_sig_j_reg(s_wr_ptr + i) <= i_s_sig_j(G_SIG_J_WIDTH * (i + 1) - 1 downto G_SIG_J_WIDTH * i);
                end loop;
            end if;

		end if;
	
	end process;

end;

	
