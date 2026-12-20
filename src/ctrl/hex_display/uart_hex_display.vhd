-----------------------------------------------
-- uart_hex_dispalay.vhd | Solves REQ_CTRL_01
-----------------------------------------------
-- Takes a data byte as input and decodes the binary value to 7 segment displays HEX values on two displays (HEX1 and HEX0)
------------------------------

library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;
use work.uart_seg7_pkg.all;

entity uart_hex_display is
  generic(
    DATA_WIDTH    : natural := CFG_DATA_WIDTH
  );
  port(
    seg7_0_o       : out std_logic_vector(7 downto 0);
    seg7_1_o       : out std_logic_vector(7 downto 0);
    display_data_i : in  std_logic_vector(DATA_WIDTH - 1 downto 0)
  );
end entity uart_hex_display;



architecture rtl of uart_hex_display is
begin
    seg7_1_o <= hex_seg_decode(display_data_i(7 downto 4));
    seg7_0_o <= hex_seg_decode(display_data_i(3 downto 0));
end architecture rtl;
