library ieee;
use ieee.std_logic_1164.all;

entity uart_synchroniser is
  generic(
    IDLE_STATE : std_logic
  );
  port(
    clk    : in  std_logic;
    rst_n  : in  std_logic;
    async  : in  std_logic;
    synced : out std_logic
  );
end entity uart_synchroniser;



architecture rtl of uart_synchroniser is
  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------
  signal sr : std_logic_vector(1 downto 0);

begin

  synced <= sr(1);
  ---------------
  -- PROCESSES --
  ---------------
  p_synchroniser : process(rst_n, clk) is
  begin
    if rst_n = '0' then
      sr <= (others => IDLE_STATE);
    elsif rising_edge(clk) then
      sr(0) <= async;
      sr(1) <= sr(0);
    end if;
  end process p_synchroniser;

end architecture rtl;
