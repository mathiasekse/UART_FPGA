library ieee;
use ieee.std_logic_1164.all;

entity uart_shift_register_tb is
end entity uart_shift_register_tb;

architecture tb of uart_shift_register_tb is

    ----------------------------
    -- COMPONENT DECLARATIONS --
    ----------------------------

    component uart_shift_register is
        generic
        (
            DATA_WIDTH      : integer;
            SHIFT_DIRECTION : character -- 'L' generates a shift to the left. 'R' generates shift to the right
        );

        port
        (
            clk      : in  std_logic;
            rst      : in  std_logic;

            shift_en : in  std_logic;
            din      : in  std_logic;
            dout     : out std_logic_vector(DATA_WIDTH - 1 downto 0)
        );
    end component uart_shift_register;

  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------

signal clk      : std_logic := '0';
signal rst      : std_logic;
signal shift_en : std_logic;
signal din      : std_logic;
signal dout     : std_logic_vector(7 downto 0);

begin

    clk <= not clk after 10 ns;

    ------------------------------
    -- COMPONENT INSTANTIATIONS --
    ------------------------------

    uut: uart_shift_register
        generic map
        (
            DATA_WIDTH      => 8,
            SHIFT_DIRECTION => 'R'
        )

        port map
        (
            clk      => clk,
            rst      => rst,

            shift_en => shift_en,
            din      => din,
            dout     => dout
        );

    ---------------
    -- PROCESSES --
    ---------------

    p_test : process
    begin
        rst <= '1';
        shift_en <= '0';
        din <= '0';
        wait for 100 ns;
        rst <= '0';
        wait for 100 ns;

        -- UART transmitted here is 0x51 -> 0101 0001

        din <= '1';
        wait for 4.3 us;
        wait until rising_edge(clk);
        shift_en <= '1';
        wait until rising_edge(clk);
        shift_en <= '0';
        wait for 4.3 us;

        for i in 0 to 2 loop
            din <= '0';
            wait for 4.3 us;
            wait until rising_edge(clk);
            shift_en <= '1';
            wait until rising_edge(clk);
            shift_en <= '0';
            wait for 4.3 us;
        end loop;

        for i in 0 to 1 loop
            din <= '1';
            wait for 4.3 us;
            wait until rising_edge(clk);
            shift_en <= '1';
            wait until rising_edge(clk);
            shift_en <= '0';
            wait for 4.3 us;

            din <= '0';
            wait for 4.3 us;
            wait until rising_edge(clk);
            shift_en <= '1';
            wait until rising_edge(clk);
            shift_en <= '0';
            wait for 4.3 us;
        end loop;

        --Stop at this line if the testbench runs without errors:)
        assert false report "Testbench finished" severity failure;
        wait;
    end process;

end architecture tb;
