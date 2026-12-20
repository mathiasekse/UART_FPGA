library ieee;
use ieee.std_logic_1164.all;

entity uart_pulse_stretcher_tb is
end entity uart_pulse_stretcher_tb;

architecture tb of uart_pulse_stretcher_tb is

  ----------------------------
  -- COMPONENT DECLARATIONS --
  ----------------------------

  component uart_pulse_stretcher is
    generic(
      SYS_CLK_FREQ  : natural := 50_000_000; --SYS_CLK;
      PULSE_TIME_MS : natural := 100 -- ms
    );
    port(
      clk   : in  std_logic;
      rst_n : in  std_logic;
      trig  : in  std_logic; -- Incoming trigger
      pulse : out std_logic
    );
  end component uart_pulse_stretcher;

  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------

  constant CLK_PER : time := 20 ns;  -- 50 MHz
  signal clk       : std_logic := '0';
  signal rst_n     : std_logic := '1';
  signal trig      : std_logic := '0';
  signal pulse     : std_logic;
begin

  ------------------------------
  -- COMPONENT INSTANTIATIONS --
  ------------------------------

  i_pulse_stretcher : uart_pulse_stretcher
  generic map(
    PULSE_TIME_MS => 1
  )
  port map(
    clk   => clk,
    rst_n => rst_n,
    trig  => trig,
    pulse => pulse
  );

  -- Clock generator
  clk <= not clk after CLK_PER/2;

  ---------------
  -- PROCESSES --
  ---------------

  p_test : process is
  begin
    rst_n <= '0';
    wait for 5 * CLK_PER;
    wait until rising_edge(clk);
    rst_n <= '1';

    wait until rising_edge(clk);
    assert pulse = '0' report "Pulse skal være lav etter reset" severity error;

    trig <= '1';
    wait until rising_edge(clk);
    trig <= '0';
    wait for 1 ns;
    assert pulse = '1' report "Pulse skal være høy etter trigg" severity error;

    wait for 1.1 ms;
    assert pulse = '0' report "Pulse skal være lav etter tiden" severity error;

    assert false report "Testbench finished" severity failure;
  end process p_test;

end architecture tb;
