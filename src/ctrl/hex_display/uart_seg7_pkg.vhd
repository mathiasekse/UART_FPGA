library ieee;
use ieee.std_logic_1164.all;

package uart_seg7_pkg is
  -------------------
  -- NUMBERS 0 - 9 --
  -------------------
  constant DIGIT_0 : std_logic_vector(7 downto 0) := "11000000";
  constant DIGIT_1 : std_logic_vector(7 downto 0) := "11111001";
  constant DIGIT_2 : std_logic_vector(7 downto 0) := "10100100";
  constant DIGIT_3 : std_logic_vector(7 downto 0) := "10110000";
  constant DIGIT_4 : std_logic_vector(7 downto 0) := "10011001";
  constant DIGIT_5 : std_logic_vector(7 downto 0) := "10010010";
  constant DIGIT_6 : std_logic_vector(7 downto 0) := "10000010";
  constant DIGIT_7 : std_logic_vector(7 downto 0) := "11111000";
  constant DIGIT_8 : std_logic_vector(7 downto 0) := "10000000";
  constant DIGIT_9 : std_logic_vector(7 downto 0) := "10010000";

  -------------------
  -- LETTERS A - F --
  -------------------
  constant DIGIT_A : std_logic_vector(7 downto 0) := "10001000";
  constant DIGIT_B : std_logic_vector(7 downto 0) := "10000011";
  constant DIGIT_C : std_logic_vector(7 downto 0) := "11000110";
  constant DIGIT_D : std_logic_vector(7 downto 0) := "10100001";
  constant DIGIT_E : std_logic_vector(7 downto 0) := "10000110";
  constant DIGIT_F : std_logic_vector(7 downto 0) := "10001110";

  function hex_seg_decode(nibble : std_logic_vector(3 downto 0)) return std_logic_vector;
end package uart_seg7_pkg;

package body uart_seg7_pkg is
  function hex_seg_decode(nibble : std_logic_vector(3 downto 0)) return std_logic_vector is
  begin
    case nibble is
      when "0000" => return DIGIT_0;
      when "0001" => return DIGIT_1;
      when "0010" => return DIGIT_2;
      when "0011" => return DIGIT_3;
      when "0100" => return DIGIT_4;
      when "0101" => return DIGIT_5;
      when "0110" => return DIGIT_6;
      when "0111" => return DIGIT_7;
      when "1000" => return DIGIT_8;
      when "1001" => return DIGIT_9;
      when "1010" => return DIGIT_A;
      when "1011" => return DIGIT_B;
      when "1100" => return DIGIT_C;
      when "1101" => return DIGIT_D;
      when "1110" => return DIGIT_E;
      when "1111" => return DIGIT_F;
      when others => return DIGIT_0;
    end case;
  end function hex_seg_decode;
end package body uart_seg7_pkg;
