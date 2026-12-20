library ieee;
use ieee.std_logic_1164.all;

-- Gir en puls på en klokkeperiode når sig_i går fra '1' til '0'.
-- sig_i må være synkronisert før den kommer hit.
entity uart_edge_detector is
  port(
    clk       : in  std_logic;
    rst_n     : in  std_logic;
    sig_i     : in  std_logic;
    falling_o : out std_logic
  );
end entity uart_edge_detector;

architecture rtl of uart_edge_detector is
  signal sig_delay : std_logic;
begin

  p_edge_detect : process(rst_n, clk)
  begin
    if rst_n = '0' then
      sig_delay <= '1';
      falling_o <= '0';
    elsif rising_edge(clk) then
      sig_delay <= sig_i;

      if sig_i = '0' and sig_delay = '1' then
        falling_o <= '1';
      else
        falling_o <= '0';
      end if;
    end if;
  end process p_edge_detect;

end architecture rtl;
