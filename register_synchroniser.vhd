----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Richard
-- 
-- Create Date: 05/05/2022
-- Design Name: register_synchroniser
-- Module Name: register_synchroniser
-- Project Name: cl_common
-- Target Devices: Any
-- Tool Versions: Any
-- Description: Configurable multi register synchroniser.
-- 
-- Dependencies: None
-- Limitations: None
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments: None
-- 
----------------------------------------------------------------------------------


library ieee;
use ieee.std_logic_1164.ALL;

entity register_synchroniser is
    generic(
        G_SYNCHRONISER_DEPTH  : integer := 2
    );
    port(
		i_clock                 : in std_ulogic;
        i_input                 : in std_ulogic;
        o_syncrhonised_output   : out std_ulogic
    );
end register_synchroniser;

architecture behaviour of register_synchroniser is

    signal s_synchroniser_register : std_ulogic_vector(G_SYNCHRONISER_DEPTH - 1 downto 0);

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of s_synchroniser_register : signal is "TRUE";

    attribute SRL_STYLE : string;
    attribute SRL_STYLE of s_synchroniser_register : signal is "REGISTER";

begin

    synchroniser_process : process (i_clock) begin
        if rising_edge(i_clock) then
            s_synchroniser_register <= s_synchroniser_register(G_SYNCHRONISER_DEPTH - 2 downto 0) & i_input;
        end if;
    end process;

    o_syncrhonised_output <= s_synchroniser_register(G_SYNCHRONISER_DEPTH - 1);

end behaviour;
