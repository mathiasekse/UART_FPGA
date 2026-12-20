library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;

entity uart_baud_select is
  generic(
    BAUDRATE : natural := CFG_BAUDRATE
  );
  port(
    clk        : in  std_logic;
    rst_n      : in  std_logic;
    baud_sel_i : in  std_logic_vector(3 downto 0); -- Asynkrone brytere
    baudrate_o : out positive                      -- Valgt baudrate i bit/s
  );
end entity uart_baud_select;

architecture rtl of uart_baud_select is
  signal baud_sel_metastable : std_logic_vector(3 downto 0);
  signal baud_sel            : std_logic_vector(3 downto 0);
begin

  -- Bryterne er asynkrone, så de går gjennom to flip-flopper først
  p_baud_sel : process(clk, rst_n) is
  begin
    if rst_n = '0' then
      baud_sel_metastable <= (others => '0');
      baud_sel            <= (others => '0');
    elsif rising_edge(clk) then
      baud_sel_metastable <= baud_sel_i;
      baud_sel            <= baud_sel_metastable;
    end if;
  end process p_baud_sel;

  with baud_sel select
    baudrate_o <= BAUDRATE  when "0000",
                  100_000   when "0001",
                  200_000   when "0010",
                  300_000   when "0011",
                  400_000   when "0100",
                  500_000   when "0101",
                  600_000   when "0110",
                  700_000   when "0111",
                  800_000   when "1000",
                  900_000   when "1001",
                  1_000_000 when others;

end architecture rtl;