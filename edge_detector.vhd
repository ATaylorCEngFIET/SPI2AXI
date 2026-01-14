----------------------------------------------------------------------------------
-- Company: Adiuvo Engineering
-- Engineer: Richard
-- 
-- Create Date: 05/05/2022
-- Design Name: cl_common
-- Module Name: edge_detector.vhd
-- Project Name: cl_common
-- Target Devices: Any
-- Tool Versions: Any
-- Description: This is an edge detector that detects both rising and falling edges.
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

entity edge_detector is
    port(
		i_clock                 : in std_ulogic;    --System clock
        i_input                 : in std_ulogic;    --Signal for edge detecting
        o_rising_edge           : out std_ulogic;   --Rising edge
        o_falling_edge          : out std_ulogic    --Falling edge
    );
end edge_detector;

architecture behaviour of edge_detector is

    signal s_buffered_signal : std_ulogic;

begin

    --Buffer the signal for edge detecting
    buffer_process : process (i_clock) begin
        if rising_edge(i_clock) then
            s_buffered_signal <= i_input;
        end if;
    end process;

    --Detect both edge types
    o_rising_edge <= not s_buffered_signal and i_input;
    o_falling_edge <= s_buffered_signal and not i_input;

end behaviour;