library ieee;
use ieee.std_logic_1164.all;

entity uart_serialiser is
    generic
    (
        DATA_WIDTH    : integer;
        DEFAULT_STATE : std_logic
    );
    port
    (
        clk      : in  std_logic;
        rst_n    : in  std_logic;
        load     : in  std_logic;
        din      : in  std_logic_vector(DATA_WIDTH - 1 downto 0);
        shift_en : in  std_logic;
        dout     : out std_logic
    );
end entity uart_serialiser;

architecture rtl of uart_serialiser is

    -------------------------
    -- SIGNAL DECLARATIONS --
    -------------------------

    signal shift_reg : std_logic_vector(DATA_WIDTH - 1 downto 0);

begin

    dout <= shift_reg(0);

    ---------------
    -- PROCESSES --
    ---------------

    p_serialiser : process(rst_n, clk)
    begin
        if rst_n = '0' then
            shift_reg <= (others => DEFAULT_STATE);
        elsif rising_edge(clk) then
            if load = '1' then
                shift_reg <= din;
            elsif shift_en = '1' then
                shift_reg <= DEFAULT_STATE & shift_reg(shift_reg'left downto 1);
            end if;
        end if;
    end process;

end architecture rtl;
