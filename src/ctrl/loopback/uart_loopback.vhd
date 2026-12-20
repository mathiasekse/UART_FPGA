-------------------------------------
-- uart_loopback.vhd | Solves REQ_CTRL_03
-------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;

entity uart_loopback is
  generic(
    DATA_WIDTH   : natural := CFG_DATA_WIDTH
  );
  port(
    clk          : in  std_logic;
    rst_n        : in  std_logic;

    -- From rx module
    rx_irq_i       : in  std_logic;
    rx_irq_clear_o : out std_logic;
    rx_data_i      : in  std_logic_vector(DATA_WIDTH-1 downto 0);

    -- From/to ctrl module
    lb_data_o : out std_logic_vector(DATA_WIDTH - 1 downto 0);
    lb_ack_i  : in std_logic;
    lb_req_o  : out std_logic
  );
end entity uart_loopback;



architecture rtl of uart_loopback is

  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------
  -- Register status
  signal pending : std_logic := '0';

begin

  -- lb_req_o gets '1' when a byte is received from the rx, then cleared when lb_ack_i is received. Default value '0'.
  lb_req_o <= pending;

  ---------------
  -- PROCESSES --
  ---------------
  p_loopback : process(clk, rst_n) is
  begin
    if rst_n = '0' then
      lb_data_o      <= (others => '0');
      pending        <= '0';
      rx_irq_clear_o <= '0';

    elsif rising_edge(clk) then
      rx_irq_clear_o <= '0';

      if lb_ack_i = '1' then
        pending <= '0';
      end if;

      if rx_irq_i = '1' and pending = '0' then
        lb_data_o      <= rx_data_i;
        pending        <= '1';
        rx_irq_clear_o <= '1';
      end if;
    end if;
  end process p_loopback;

end architecture rtl;
