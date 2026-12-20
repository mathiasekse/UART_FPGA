library ieee;
use ieee.std_logic_1164.all;

entity uart_tx_tb is
    generic
    (
        DATA_WIDTH   : integer := 8;
        SYS_CLK_FREQ : integer := 50000000;
        BAUDRATE     : integer := 115200  -- Bit Period = 8.7 us
    );
end entity uart_tx_tb;

architecture tb of uart_tx_tb is

    ----------------------------
    -- COMPONENT DECLARATIONS --
    ----------------------------

    component uart_tx is
        generic
        (
            DATA_WIDTH   : integer;
            SYS_CLK_FREQ : integer;
            BAUDRATE     : integer
        );
        port
        (
            clk         : in  std_logic;
            rst         : in  std_logic;
            tx_start    : in  std_logic;
            tx_data     : in  std_logic_vector(DATA_WIDTH - 1 downto 0);
            tx_ready    : out std_logic;
            uart_tx_pin : out std_logic
        );
    end component uart_tx;

    -------------------------
    -- SIGNAL DECLARATIONS --
    -------------------------

    signal clk         : std_logic := '0';
    signal rst         : std_logic;
    signal tx_start    : std_logic;
    signal tx_data     : std_logic_vector(DATA_WIDTH - 1 downto 0);
    signal tx_ready    : std_logic;
    signal uart_tx_pin : std_logic;

begin

    -- Simulate the 50 MHz clock input
    clk <= not clk after 10 ns;

    ------------------------------
    -- COMPONENT INSTANTIATIONS --
    ------------------------------

    uut : uart_tx
        generic map
        (
            DATA_WIDTH   => DATA_WIDTH,
            SYS_CLK_FREQ => SYS_CLK_FREQ,
            BAUDRATE     => BAUDRATE
        )
        port map
        (
            clk         => clk,
            rst         => rst,
            tx_start    => tx_start,
            tx_data     => tx_data,
            tx_ready    => tx_ready,
            uart_tx_pin => uart_tx_pin
        );

    ---------------
    -- PROCESSES --
    ---------------

    p_test : process
    begin
        rst     <= '1';
        tx_start <= '0';
        tx_data  <= (others => '0');
        wait for 100 ns;
        rst     <= '0';
        wait for 100 ns;

        wait until rising_edge(clk);
        tx_start <= '1';
        tx_data  <= x"AA";
        wait until rising_edge(clk);
        tx_start <= '0';
        tx_data  <= (others => '0');

        -- Stop at this line if the testbench runs without errors :)
        assert false report "Testbench finished" severity failure;
        wait;
    end process p_test;

end architecture tb;
