library ieee;
use ieee.std_logic_1164.all;

entity uart_ctrl_tb is
end entity uart_ctrl_tb;

architecture SimulationModel of uart_ctrl_tb is
  ----------------------------
  -- COMPONENT DECLARATIONS --
  ----------------------------

  component uart_ctrl is
    generic(
      SYS_CLK_FREQ : natural := 50_000_000;
      DATA_WIDTH   : natural := 8;
      LED_TIME_MS  : natural := 100
    );
    port(
      clk   : in std_logic;
      rst_n : in std_logic;
      
      -- 7 Segment Displays
      seg7_1 : out std_logic_vector(7 downto 0);
      seg7_0 : out std_logic_vector(7 downto 0);
  
      -- Led pulse stretcher
      led_en        : out std_logic;
  
      -- button tx
      btn_in   : in std_logic;
  
      -- rx general
      rx_data      : in std_logic_vector(7 downto 0);
      rx_irq       : in std_logic;
      rx_irq_clear : out std_logic;
  
      -- tx general
      tx_ack  : in std_logic;
      tx_req  : out std_logic;
      tx_data : out std_logic_vector(7 downto 0)
    );
  end component uart_ctrl;
  -- Signals
  -- General
  signal clk           : std_logic := '1';
  signal rst_n         : std_logic := '1';

  -- 7 Segment Display
  signal seg7_1        : std_logic_vector(7 downto 0);
  signal seg7_0        : std_logic_vector(7 downto 0);

  -- Rx
  signal rx_irq        : std_logic := '0';
  signal rx_irq_clear  : std_logic;
  signal rx_data       : std_logic_vector(7 downto 0);
  
  -- Tx
  signal tx_ack        : std_logic := '0';
  signal tx_req        : std_logic;
  signal tx_data       : std_logic_vector(7 downto 0);
  
  -- Led
  signal led_en        : std_logic;

  -- Button
  signal btn_in        : std_logic := '0';
  constant CLK_PER     : time := 20 ns;


begin

  ------------------------------
  -- COMPONENT INSTANTIATIONS --
  ------------------------------

  i_uart_ctrl : uart_ctrl
  generic map(
    SYS_CLK_FREQ => 5_000_000,
    LED_TIME_MS  => 1 -- short time for fast simulation
  )
  port map(
    clk           => clk,
    rst_n         => rst_n,
    seg7_1        => seg7_1,
    seg7_0        => seg7_0,
    led_en        => led_en,
    btn_in        => btn_in,
    rx_data       => rx_data,
    rx_irq        => rx_irq,
    rx_irq_clear  => rx_irq_clear,
    tx_ack        => tx_ack,
    tx_req        => tx_req,
    tx_data       => tx_data
  );

  clk <= not clk after CLK_PER/2;
 /*
  p_7seg_led : process is
  begin
    -- Reset
    rst_n <= '0';
    wait for 5 * CLK_PER;
    wait until rising_edge(clk);
    rst_n <= '1';
    wait for 1 ns;
    assert led_en = '0'
      report "Led skal være slukket etter reset" severity error;

    ----------------------------------------------------------
    -- Display: spot checks (HEX_DISPLAY is tested for all 256 values)
    -- Assumes that the display is combinational from rx_data
    ----------------------------------------------------------
    rx_data <= "01000001";  -- 0x41 ("A") -> HEX1 = 4, HEX0 = 1
    wait for 1 ns;
    assert seg7_1 = "10011001"
      report "seg7_1 skal vise 4 for 0x41" severity error;
    assert seg7_0 = "11111001"
      report "seg7_0 skal vise 1 for 0x41" severity error;

    rx_data <= "10111000";  -- 0xB8 -> HEX1 = b, HEX0 = 8
    wait for 1 ns;
    assert seg7_1 = "10000011"
      report "seg7_1 skal vise b for 0xB8" severity error;
    assert seg7_0 = "10000000"
      report "seg7_0 skal vise 8 for 0xB8" severity error;

    ----------------------------------------------------------
    -- LED: lit for approx. 1 ms after byte_received
    ----------------------------------------------------------
    wait until rising_edge(clk);
    byte_received <= '1';
    wait until rising_edge(clk);   -- here the pulse stretcher loads the counter
    byte_received <= '0';
    wait for 1 ns;
    assert led_en = '1'
      report "Led skal lyse etter byte_received" severity error;

    wait for 0.9 ms;
    assert led_en = '1'
      report "Led skal fortsatt lyse like før tiden er ute" severity error;

    wait for 0.2 ms;
    assert led_en = '0'
      report "Led skal være slukket etter 1 ms" severity error;

    assert false report "Testbench finished" severity failure;
  end process p_7seg_led;
*/

p_tx : process is
begin
  -- Reset
  rst <= '0';
  wait for 2.2*CLK_PER;
  wait until rising_edge(clk);
  rst <= '1';

  -- Test 1 : Loopback
  wait until rising_edge(clk);
  rx_data <= x"55";
  rx_irq  <= '1';
  wait until rising_edge(clk);
  rx_irq <= '0';
  wait until tx_req = '1' for 10*CLK_PER;
  assert tx_req = '1' 
    report "tx_req bør bli 1 etter rx_irq puls" severity error;
  
  assert tx_data = x"55"
    report "Tx data ble ikke kopiert fra Rx" severity error;
  
  wait for 8*CLK_PER;
  wait until rising_edge(clk);
  tx_ack <= '1';
  wait until rising_edge(clk);
  tx_ack <= '0';
  wait until tx_req = '0' for 5*CLK_PER;

  assert tx_req = '0'
    report "tx_req bør bli 0 etter tx_ack puls" severity error;

  assert tx_data = x"00" 
    report "Tx data ble ikke nullstilt etter tx_ack puls" severity error;

  wait for 4*CLK_PER;
  assert tx_req = '0'
    report "tx_req ble 1 igjen uten ny rx_irq (sendes byten to ganger?)" severity error;
  
  -- Test 2 : Button press
  wait until rising_edge(clk);
  btn_in <= '1';
  wait until tx_req = '1' for 10*CLK_PER;
  assert tx_req = '1'
    report "tx_req ble ikke 1 etter knappetrykk" severity error;
  assert tx_data = x"41"
    report "Tx data ble ikke den predefinerte karakteren A (0x41)" severity error;
  wait until rising_edge(clk);
  btn_in <= '0';
  wait for 7*CLK_PER;
  wait until rising_edge(clk);
  tx_ack <= '1';
  wait until rising_edge(clk);
  tx_ack <= '0';
  wait until tx_req = '0' for 5*CLK_PER;
  assert tx_req = '0'
    report "tx_req ble ikke nullstilt etter knappedata" severity error;
  wait for 2*CLK_PER;
  wait until rising_edge(clk);


  -- Test 3 : Simultaneous
  btn_in  <= '1';
  rx_data <= x"77";
  rx_irq  <= '1';
  wait until rising_edge(clk);
  rx_irq <= '0';
  wait until tx_req = '1' for 10*CLK_PER;
  assert tx_req = '1'
    report "tx_req ble ikke 1 etter knappetrykk eller rx trigger" severity error;
  assert tx_data = x"41"
    report "tx_data fikk ikke verdien fra knappetrykket" severity error;
  wait for 2 * CLK_PER;
  btn_in <= '0';
  wait for 5 * CLK_PER;
  wait until rising_edge(clk);
  tx_ack <= '1';
  wait until rising_edge(clk);
  tx_ack <= '0';
  wait until tx_req = '0' for 5*CLK_PER;
  assert tx_req = '0'
    report "tx_req ble ikke nullstilt etter knappedata" severity error;
  wait until tx_req = '1' for 10*CLK_PER;
  assert tx_req = '1'
    report "tx_req ble ikke fra loopback" severity error;
  assert tx_data = x"77"
    report "tx_data ble ikke 0x77 kopi fra rx_data" severity error;
  wait for 7*CLK_PER;
  wait until rising_edge(clk);
  tx_ack <= '1';
  wait until rising_edge(clk);
  tx_ack <= '0';
  wait until tx_req = '0' for 5*CLK_PER;
  assert tx_req = '0'
    report "tx_req ble ikke nullstilt etter rx kopi" severity error;
  
  assert tx_data = x"00"
    report "tx_data ble ikke resatt etter tx_ack" severity error;
  
  std.env.stop;
  wait;
end process p_tx;
end architecture SimulationModel;
