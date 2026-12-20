library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_hex_display_tb is
end entity uart_hex_display_tb;

architecture tb of uart_hex_display_tb is

  ----------------------------
  -- COMPONENT DECLARATIONS --
  ----------------------------

  component uart_hex_display is
    port(
      seg7_0  : out std_logic_vector(7 downto 0);
      seg7_1  : out std_logic_vector(7 downto 0);
      data_in : in  std_logic_vector(7 downto 0)
    );
  end component uart_hex_display;

  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------

  signal data_in : std_logic_vector(7 downto 0) := (others => '0');
  signal seg7_0  : std_logic_vector(7 downto 0);
  signal seg7_1  : std_logic_vector(7 downto 0);

  type seg_array_t is array (0 to 15) of std_logic_vector(7 downto 0);
    constant EXPECTED : seg_array_t := (
      0  => "11000000",  -- 0
      1  => "11111001",  -- 1
      2  => "10100100",  -- 2
      3  => "10110000",  -- 3
      4  => "10011001",  -- 4
      5  => "10010010",  -- 5
      6  => "10000010",  -- 6
      7  => "11111000",  -- 7
      8  => "10000000",  -- 8
      9  => "10010000",  -- 9
      10 => "10001000",  -- A
      11 => "10000011",  -- b
      12 => "11000110",  -- C
      13 => "10100001",  -- d
      14 => "10000110",  -- E
      15 => "10001110"   -- F
    );

begin

  ------------------------------
  -- COMPONENT INSTANTIATIONS --
  ------------------------------

  i_hex_display : uart_hex_display
    port map (
      seg7_0  => seg7_0,
      seg7_1  => seg7_1,
      data_in => data_in
    );

  -- Start simulation

  ---------------
  -- PROCESSES --
  ---------------

  p_test : process is
  begin
    for i in 0 to 255 loop
      data_in <= std_logic_vector(to_unsigned(i, 8));
      wait for 5 ns;
      assert seg7_1 = EXPECTED(i / 16)
        report "seg7_1 feil for data_in = " & integer'image(i)
        severity error;
      assert seg7_0 = EXPECTED(i mod 16)
        report "seg7_0 feil for data_in = " & integer'image(i)
        severity error;
    end loop;

    assert false report "Testbench finished" severity failure;
  end process p_test;
end architecture tb;
