library ieee;
use ieee.std_logic_1164.all;

entity uart_loopback_tb is
end entity uart_loopback_tb;

architecture tb of uart_loopback_tb is

  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------

  signal clk          : std_logic := '1';
  signal rst_n        : std_logic := '1';

  signal rx_irq       : std_logic := '0';
  signal rx_irq_clear : std_logic;
  signal rx_data      : std_logic_vector(7 downto 0) := "00000000";

  signal lb_data  : std_logic_vector(7 downto 0);

  signal lb_ack   : std_logic := '0';
  signal lb_req   : std_logic;

  constant CLK_PER    : time := 20 ns;

  ----------------------------
  -- COMPONENT DECLARATIONS --
  ----------------------------

  component uart_loopback is
    generic(
      DATA_WIDTH   : natural := 8
    );
    port(
      clk          : in  std_logic;
      rst_n        : in  std_logic;

      -- From rx module
      rx_irq       : in  std_logic;
      rx_irq_clear : out std_logic;
      rx_data      : in  std_logic_vector(7 downto 0);

      -- Databyte that copies the rx data
      lb_data      : out std_logic_vector(7 downto 0);
  
      -- From tx module
      lb_ack       : in std_logic;
      lb_req       : out std_logic
    );
  end component uart_loopback;

begin

  ------------------------------
  -- COMPONENT INSTANTIATIONS --
  ------------------------------

  i_loopback : uart_loopback
  port map(
    clk          => clk,
    rst_n        => rst_n,
    rx_irq       => rx_irq,
    rx_irq_clear => rx_irq_clear,
    rx_data      => rx_data,
    lb_data      => lb_data,
    lb_ack       => lb_ack,
    lb_req       => lb_req
  );


  clk <= not clk after CLK_PER/2;

  ---------------
  -- PROCESSES --
  ---------------

  p_sim : process is
  begin
    -- Reset test
    rst_n <= '0';
    wait for 1 ns;
    assert lb_req = '0' report "No lb request should be active under reset" severity error;
    assert rx_irq_clear = '0' report "Rx interrupt request should be cleared under reset" severity error;
    wait until rising_edge(clk);
    wait for 1 ns;
    rst_n <= '1';
    wait until rising_edge(clk);

    -- Test 1: Ascii character A (0x41)
    rx_data <= "01000001";
    rx_irq  <= '1';
    wait until rising_edge(clk);
    rx_irq <= '0';
    wait for 1 ns;
    assert rx_irq_clear = '1' report "Data should have been copies and rx_irq_clear flag should therefore have been raised" severity error;
    assert lb_data = "01000001" report "rx_data should have been copied to lb_data" severity error;
    assert lb_req = '1' report "tx_req should be high after copy" severity error;

    -- Test 2:  Ascii character B (0x62)
    wait until rising_edge(clk);
    rx_data <= "01100010";
    rx_irq  <= '1';
    wait until rising_edge(clk);
    wait for 1 ns;
    assert lb_data = "01000001" report "lb_data should not be overwritten while echo is waiting" severity error;
    assert rx_irq_clear = '0' report "rx_irq_clear should not pulse for ignored byte" severity error;

    -- Test 3: tx_ack releases, and the waiting byte is captured
    lb_ack <= '1';
    wait until rising_edge(clk);
    lb_ack <= '0';
    wait for 1 ns;
    assert lb_req = '0' report "lb request should have been cleared when lb_ack was received" severity error;
    wait until rising_edge(clk);
    rx_irq <= '0';
    wait for 1 ns;
    assert lb_data = "01100010" report "Waiting byte (0x62) should be captured after lb_ack" severity error;
    assert lb_req = '1' report "lb_req should be high for the new byte" severity error;
    
    assert false report "Testbench finished" severity failure;
  end process p_sim;

end architecture tb;
