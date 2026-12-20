library ieee;
use ieee.std_logic_1164.all;

entity uart_baud_clk_generator_tb is
end entity uart_baud_clk_generator_tb;

architecture tb of uart_baud_clk_generator_tb is

    ----------------------------
    -- COMPONENT DECLARATIONS --
    ----------------------------

    component uart_baud_clk_generator is
        generic
        (
            NUMBER_OF_CLOCKS : integer;
            SYS_CLK_FREQ     : integer;
            IS_RX            : boolean;
            BAUDRATE         : integer
        );

        port
        (
            clk      : in  std_logic;
            rst      : in  std_logic;
            start    : in  std_logic;
            baud_clk : out std_logic;
            ready    : out std_logic
        );
    end component uart_baud_clk_generator;

    -------------------------
    -- SIGNAL DECLARATIONS --
    -------------------------

    signal clk      : std_logic := '0';
    signal rst      : std_logic;
    signal start    : std_logic;
    signal baud_clk : std_logic;
    signal ready    : std_logic;

begin
    clk <= not clk after 10 ns;

    ------------------------------
    -- COMPONENT INSTANTIATIONS --
    ------------------------------

    uut : uart_baud_clk_generator
        generic map
        (
            NUMBER_OF_CLOCKS => 10,
            SYS_CLK_FREQ     => 50000000,
            BAUDRATE         => 115200,
            IS_RX            => true
        )

        port map
        (
            clk      => clk,
            rst      => rst,
            start    => start,
            baud_clk => baud_clk,
            ready    => ready
        );

    ---------------
    -- PROCESSES --
    ---------------

    p_test : process
    begin
        rst <= '1';
        start <= '0';
        wait for 100 ns;
        rst <= '0';

        wait until rising_edge(clk);
        start <= '1';
        Wait until rising_edge(clk);
        start <= '0';

        --Stop at this line if the testbench runs without errors
        assert false report "Testbench finished" severity failure;
        wait;
    end process p_test;

end architecture tb;
