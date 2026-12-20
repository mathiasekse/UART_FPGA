library ieee;
use ieee.std_logic_1164.all;

entity uart_serialiser_tb is
    generic
    (
        DATA_WIDTH    : integer   := 8;
        DEFAULT_STATE : std_logic := '1'
    );
end entity uart_serialiser_tb;

architecture tb of uart_serialiser_tb is

    ----------------------------
    -- COMPONENT DECLARATIONS --
    ----------------------------

    component uart_serialiser is
        generic
        (
            DATA_WIDTH    : integer;
            DEFAULT_STATE : std_logic
        );

        port
        (
            clk      : in  std_logic;
            rst      : in  std_logic;
            load     : in  std_logic;
            din      : in  std_logic_vector(DATA_WIDTH - 1 downto 0);
            shift_en : in  std_logic;
            dout     : out std_logic
        );
    end component uart_serialiser;

  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------

signal clk      : std_logic := '0';
signal rst      : std_logic;

signal load     : std_logic;
signal din      : std_logic_vector(DATA_WIDTH - 1 downto 0);
signal shift_en : std_logic;
signal dout     : std_logic;

begin

    clk <= not clk after 10 ns;

    ------------------------------
    -- COMPONENT INSTANTIATIONS --
    ------------------------------

    uut: uart_serialiser
        generic map
        (
            DATA_WIDTH    => DATA_WIDTH,
            DEFAULT_STATE => DEFAULT_STATE
        )

        port map
        (
            clk      => clk,
            rst      => rst,
            load     => load,
            din      => din,
            shift_en => shift_en,
            dout     => dout
        );

    ---------------
    -- PROCESSES --
    ---------------

    p_test : process
    begin
        rst <= '1';
        load <= '0';
        shift_en <= '0';
        din <= (others => '0');
        wait for 100 ns;
        rst <= '0';
        wait for 100 ns;

        wait until rising_edge(clk);
        load <= '1';
        din <= x"AA";
        wait until rising_edge(clk);
        load <= '0';
        din <= (others => '0');

        for i in 0 to 7 loop
            wait for 8.7 us;
            wait until rising_edge(clk);
            shift_en <= '1';
            wait until rising_edge(clk);
            shift_en <= '0';
        end loop;

        --Stop at this line if the testbench runs without errors:)
        assert false report "Testbench finished" severity failure;
        wait;
    end process p_test;

end architecture tb;
