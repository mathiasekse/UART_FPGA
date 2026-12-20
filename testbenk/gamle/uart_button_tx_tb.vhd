library ieee;
use ieee.std_logic_1164.all;

entity button_tx_tb is
end entity button_tx_tb;

architecture SimulationModel of button_tx_tb is
  --------------------------
  -- SIGNALS BEGIN
  --------------------------
  signal clk : std_logic := '1';
  signal rst : std_logic := '1';
  signal btn_in : std_logic := '0';
  signal btn_data : std_logic_vector(7 downto 0);
  signal btn_req : std_logic;
  signal btn_ack : std_logic := '0';

  -- Clock
  constant CLK_PER : time := 20 ns;
  constant DEFINED_BYTE : std_logic_vector(7 downto 0) := "01000001";
  --------------------------
  -- COMPONENT DECLARATION
  --------------------------
  component button_tx is
    generic(
      constant DEFINED_BYTE : std_logic_vector(7 downto 0) := "01000001"
    );
    port(
      clk, rst : in std_logic;
      btn_in   : in std_logic;
      btn_data : out std_logic_vector(7 downto 0);
      btn_req   : out std_logic;
      btn_ack   : in std_logic
    );
  end component button_tx;

begin

   ----------------------------
  -- COMPONENT INSTANTIATION
  ----------------------------
  DUT : button_tx
  port map(
    clk      => clk,
    rst      => rst,
    btn_in   => btn_in,
    btn_data => btn_data,
    btn_req  => btn_req,
    btn_ack  => btn_ack
  );
  --------------------------
  -- CLOCK GENERATION
  --------------------------
  clk <= not clk after CLK_PER/2;

  --------------------------
  -- PROCESS BEGIN
  --------------------------
  p_sim : process is
  begin
    rst <= '0';
    wait for 2 * CLK_PER;
    assert btn_req = '0'
      report "Ingen knappetrykk skal registreres under reset" severity error;
    assert btn_data = x"00"
      report "Knappedata ikke resatt" severity error;
    wait until rising_edge(clk);
    rst <= '1';
    wait until rising_edge(clk);
    btn_in <= '1';
    wait until rising_edge(clk);
    wait for 1 ns;
    assert btn_req = '1'
      report "Knappetrykk ikke registrert" severity error;
    
    wait until btn_data = DEFINED_BYTE for 2 * CLK_PER;
    assert btn_data = DEFINED_BYTE 
      report "Data ikke endret fra knappetrykk" severity error;
    wait until rising_edge(clk);
    btn_ack <= '1';
    btn_in <= '0';
    wait until rising_edge(clk);
    btn_ack <= '0';
    wait for 1 ns;
    assert btn_req = '0'
      report "Knappetrykk request ikke nullstilt etter mottatt ack" severity error;
    wait until rising_edge(clk);
    std.env.stop;
    wait;
  end process p_sim;

end architecture SimulationModel;