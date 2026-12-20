--------------------------------------------------
-- uart_pulse_stretcher.vhd | Solves REQ_CTRL_02
--------------------------------------------------
-- Task: Stretch a pulse for received data and enable a std_logic signal for a given time duration

library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;

entity uart_pulse_stretcher is
  generic(
    CLK_FREQ      : natural := CFG_CLK_FREQ;
    PULSE_TIME_MS : natural := CFG_LED_TIME_MS
  );
  port(
    clk   : in  std_logic;
    rst_n : in  std_logic;
    trig  : in  std_logic; -- Incoming trigger
    pulse : out std_logic
  );
end entity uart_pulse_stretcher;



architecture rtl of uart_pulse_stretcher is
  ---------------------------
  -- SIGNALS AND CONSTANTS --
  ---------------------------
  constant MS_MULTIPLIER : natural := 1000;
  constant CNT_MAX_VAL   : natural := (CLK_FREQ / MS_MULTIPLIER) * PULSE_TIME_MS - 1;
  signal cnt             : natural range 0 to CNT_MAX_VAL := 0;

begin
  ---------------
  -- PROCESSES --
  ---------------
  p_pulse_stretch : process(clk, rst_n) is
  begin
    if rst_n = '0' then
      cnt <= 0;
    elsif rising_edge(clk) then
      if trig = '1' then
        cnt <= CNT_MAX_VAL;
      elsif cnt > 0 then
        cnt <= cnt - 1;
      else
        cnt <= 0;
      end if;
    end if;
  end process p_pulse_stretch;

  pulse <= '1' when cnt > 0 else '0';

end architecture rtl;
