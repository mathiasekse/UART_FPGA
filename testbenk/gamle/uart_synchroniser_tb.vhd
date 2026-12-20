library ieee;
use ieee.std_logic_1164.all;

entity uart_synchroniser_tb is

    generic
    (
        IDLE_STATE : std_logic
    );

end entity uart_synchroniser_tb;

architecture tb of uart_synchroniser_tb is

    ----------------------------
    -- COMPONENT DECLARATIONS --
    ----------------------------

    component uart_synchroniser is
        generic
        (
            IDLE_STATE : std_logic
        );

        port
        (
            clk    : in  std_logic;
            rst    : in  std_logic;
            async  : in  std_logic;
            synced : out std_logic
        );
    end component uart_synchroniser;

  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------

signal clk    : std_logic := '0';
signal rst    : std_logic;
signal async  : std_logic;
signal synced : std_logic;

begin

    -- Simulate the 50 MHz clock input
    clk <= not clk after 10 ns;

    ------------------------------
    -- COMPONENT INSTANTIATIONS --
    ------------------------------

    uut : uart_synchroniser
        generic map
        (
            IDLE_STATE => '1'
        )

        port map
        (
            clk    => clk,
            rst    => rst,
            async  => async,
            synced => synced
        );

    ---------------
    -- PROCESSES --
    ---------------

    p_test : process
    begin
        rst <= '1';
        async <= '1';
        wait for 100 ns;
        rst <= '0';
        wait for 103 ns;
        async <= '0';

       assert false report "Testbench finished" severity failure;
        wait;
    end process p_test;

end architecture tb;
