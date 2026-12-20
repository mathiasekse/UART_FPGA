library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;

entity uart_top_level_module is
    generic(
        -- Values can be changed in uart_config_pkg.vhd
        DATA_WIDTH      : natural   := CFG_DATA_WIDTH;
        SYS_CLK_FREQ    : natural   := CFG_CLK_FREQ;
        BAUDRATE        : natural   := CFG_BAUDRATE;
        LED_TIME_MS     : natural   := CFG_LED_TIME_MS;
        SHIFT_DIRECTION : character := CFG_SHIFT_DIRECTION;
        PARITY_MODE     : natural   := CFG_PARITY_MODE
    );
    port
    (
        clk             : in  std_logic;
        rst_n           : in  std_logic;
        
        -- 7 Segment Displays
        hex1            : out std_logic_vector(7 downto 0);
        hex0            : out std_logic_vector(7 downto 0);
        
        led_en          : out std_logic;
        btn_in          : in  std_logic;
        str_sel         : in  std_logic;
        baud_sel        : in  std_logic_vector(3 downto 0);
        uart_rx_pin     : in  std_logic;
        uart_tx_pin     : out std_logic
    );
end entity uart_top_level_module;

architecture rtl of uart_top_level_module is

    ----------------------------
    -- COMPONENT DECLARATIONS --
    ----------------------------

    component uart_tx is
        generic(
            DATA_WIDTH   : natural;
            CLK_FREQ     : natural;
            PARITY_MODE  : natural
        );
        port(
            clk           : in  std_logic;
            rst_n         : in  std_logic;
            baudrate_i    : in  positive;
            tx_start_i    : in  std_logic;
            tx_data_i     : in  std_logic_vector(DATA_WIDTH - 1 downto 0);
            tx_ready_o    : out std_logic;
            uart_tx_pin_o : out std_logic
        );
    end component uart_tx;

    component uart_rx is
        generic(
            DATA_WIDTH      : natural;
            CLK_FREQ        : natural;
            SHIFT_DIRECTION : character;
            PARITY_MODE     : natural
        );
        port(
            clk            : in  std_logic;
            rst_n          : in  std_logic;
            baudrate_i     : in  positive;
            rx_irq_clear_i : in  std_logic;
            rx_irq_o       : out std_logic;
            rx_data_o      : out std_logic_vector(DATA_WIDTH - 1 downto 0);
            uart_rx_pin_i  : in  std_logic -- Async signal transmitted by COM-port of PC
        );
    end component uart_rx;

    component uart_ctrl is
      generic(
        CLK_FREQ    : natural;
        DATA_WIDTH  : natural;
        LED_TIME_MS : natural;
        BAUDRATE    : natural
      );
      port(
        clk   : in std_logic;
        rst_n : in std_logic;
        
        -- 7 Segment Displays
        seg7_1 : out std_logic_vector(7 downto 0);
        seg7_0 : out std_logic_vector(7 downto 0);
    
        -- Led pulse stretcher
        led_en_o     : out std_logic;
    
        -- button tx
        btn_in_i   : in std_logic;
        str_sel_i  : in std_logic;
        -- Baud ctrl
        baud_sel_i : in std_logic_vector(3 downto 0);
        baudrate_o : out positive;
        -- From/to Rx
        rx_data_i      : in std_logic_vector(DATA_WIDTH - 1 downto 0);
        rx_irq_i       : in std_logic;
        rx_irq_clear_o : out std_logic;
    
        -- From/to Tx
        tx_ready_i : in std_logic;
        tx_req_o   : out std_logic;
        tx_data_o  : out std_logic_vector(DATA_WIDTH - 1 downto 0)
      );
    end component uart_ctrl;

    -------------------------
    -- SIGNAL DECLARATIONS --
    -------------------------
    signal current_baud    : positive;
    signal rx_irq          : std_logic;
    signal tx_start        : std_logic;
    signal rx_data         : std_logic_vector(DATA_WIDTH - 1 downto 0);
    signal tx_ready        : std_logic;
    signal rx_irq_clear    : std_logic;
    signal tx_data         : std_logic_vector(DATA_WIDTH - 1 downto 0);

begin


    ------------------------------
    -- COMPONENT INSTANTIATIONS --
    ------------------------------

    i_uart_tx : uart_tx
        generic map
        (
            DATA_WIDTH   => DATA_WIDTH,
            CLK_FREQ     => SYS_CLK_FREQ,
            PARITY_MODE  => PARITY_MODE
        )
        port map
        (
            clk           => clk,
            rst_n         => rst_n,
            baudrate_i    => current_baud,
            tx_start_i    => tx_start,
            tx_data_i     => tx_data,
            tx_ready_o    => tx_ready,
            uart_tx_pin_o => uart_tx_pin
        );

    i_uart_rx : uart_rx

        generic map
        (
            DATA_WIDTH      => DATA_WIDTH,
            CLK_FREQ        => SYS_CLK_FREQ,
            SHIFT_DIRECTION => SHIFT_DIRECTION,
            PARITY_MODE     => PARITY_MODE
        )
        port map
        (
            clk              => clk,
            rst_n            => rst_n,
            baudrate_i       => current_baud,
            uart_rx_pin_i    => uart_rx_pin,
            rx_irq_clear_i   => rx_irq_clear,
            rx_irq_o         => rx_irq,
            rx_data_o        => rx_data
        );

    i_uart_ctrl : uart_ctrl
        generic map
        (
            CLK_FREQ      => SYS_CLK_FREQ,
            DATA_WIDTH    => DATA_WIDTH,
            BAUDRATE      => BAUDRATE,
            LED_TIME_MS   => LED_TIME_MS
        )
        port map
        (
            -- 7 Segment Displays
            seg7_1       => hex0,
            seg7_0       => hex1,

            -- Led pulse stretcher
            clk           => clk,
            rst_n         => rst_n,
            led_en_o      => led_en,

            -- button tx
            btn_in_i      => btn_in,
            str_sel_i     => str_sel,
            -- baud ctrl
            baud_sel_i    => baud_sel,
            baudrate_o    => current_baud,
            -- loopback
            rx_irq_i       => rx_irq,
            rx_irq_clear_o => rx_irq_clear,
            rx_data_i      => rx_data,
            tx_ready_i     => tx_ready,
            tx_req_o       => tx_start,
            tx_data_o      => tx_data
        );

end architecture rtl;
