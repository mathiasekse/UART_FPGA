library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;
use work.uart_parity_pkg.all;

entity uart_tx is
    generic
    (
        DATA_WIDTH  : natural := CFG_DATA_WIDTH;
        CLK_FREQ    : natural := CFG_CLK_FREQ;
        PARITY_MODE : natural := CFG_PARITY_MODE
    );
    port
    (
        clk           : in  std_logic;
        rst_n         : in  std_logic;
        baudrate_i    : in  positive; -- bit/s
        tx_start_i    : in  std_logic;
        tx_data_i     : in  std_logic_vector(DATA_WIDTH - 1 downto 0);
        tx_ready_o    : out std_logic;
        uart_tx_pin_o : out std_logic
    );
end entity uart_tx;

architecture rtl of uart_tx is

    ----------------------------
    -- COMPONENT DECLARATIONS --
    ----------------------------

    component uart_serialiser is
        generic
        (
            DATA_WIDTH    : natural;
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
    end component uart_serialiser;

    component uart_baud_clk_generator is
        generic
        (
            NUMBER_OF_CLOCKS : natural;
            CLK_FREQ         : natural
        );
        port
        (
            clk      : in  std_logic;
            rst_n    : in  std_logic;
            rate_i   : in  positive;
            start    : in  std_logic;
            baud_clk : out std_logic;
            ready    : out std_logic
        );
    end component uart_baud_clk_generator;

    -------------------------
    -- CONSTANTS           --
    -------------------------

    -- Antall ekstra bit i rammen: 1 med paritet, 0 uten
    function calc_parity_bits return natural is
    begin
        if PARITY_MODE = 0 then
            return 0;
        else
            return 1;
        end if;
    end function calc_parity_bits;

    constant PARITY_BITS : natural := calc_parity_bits;


    -------------------------
    -- SIGNAL DECLARATIONS --
    -------------------------

    signal tx_packet  : std_logic_vector(DATA_WIDTH + 1 + PARITY_BITS downto 0);
    signal parity_bit : std_logic;
    signal baud_tick  : std_logic;  -- fra baud_clk-porten
    signal tx_ready   : std_logic;  -- fra ready-porten
    signal tx_accept  : std_logic;  -- start-pulsen, kun når senderen er klar

begin

    -- Ekstra vern som ignorerer start når senderen er opptatt
    tx_ready_o <= tx_ready;
    tx_accept  <= tx_start_i and tx_ready;

    parity_bit <= calc_parity(tx_data_i, PARITY_MODE);

    -- Ramme, minst signifikante bit først: startbit, databit, (paritetsbit), stoppbit
    g_no_parity : if PARITY_MODE = 0 generate
        tx_packet <= '1' & tx_data_i & '0';
    end generate g_no_parity;

    g_parity : if PARITY_MODE /= 0 generate
        tx_packet <= '1' & parity_bit & tx_data_i & '0';
    end generate g_parity;

    ------------------------------
    -- COMPONENT INSTANTIATIONS --
    ------------------------------

    i_serialiser : uart_serialiser
        generic map
        (
            DATA_WIDTH    => DATA_WIDTH + 2 + PARITY_BITS,
            DEFAULT_STATE => '1'
        )
        port map
        (
            clk      => clk,
            rst_n    => rst_n,
            load     => tx_accept,
            din      => tx_packet,
            shift_en => baud_tick,
            dout     => uart_tx_pin_o
        );

    i_baud_clk_generator : uart_baud_clk_generator
        generic map
        (
            NUMBER_OF_CLOCKS => DATA_WIDTH + 2 + PARITY_BITS,
            CLK_FREQ         => CLK_FREQ
        )
        port map
        (
            clk      => clk,
            rst_n    => rst_n,
            start    => tx_accept,
            rate_i   => baudrate_i,
            baud_clk => baud_tick,
            ready    => tx_ready
        );

end architecture rtl;