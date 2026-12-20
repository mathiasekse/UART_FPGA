library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;

entity uart_ctrl is
  generic(
    CLK_FREQ      : natural := CFG_CLK_FREQ;
    DATA_WIDTH    : natural := CFG_DATA_WIDTH;
    LED_TIME_MS   : natural := CFG_LED_TIME_MS;
    BAUDRATE      : natural := CFG_BAUDRATE
  );
  port(
    clk : in std_logic;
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
end entity uart_ctrl;

architecture rtl of uart_ctrl is
  ---------------------------
  -- SIGNALS AND CONSTANTS --
  ---------------------------
   -- loopback
  signal lb_data : std_logic_vector(DATA_WIDTH - 1 downto 0);
  signal lb_ack  : std_logic;
  signal lb_req  : std_logic;
  
  -- button_tx
  signal btn_ack  : std_logic;
  signal btn_req  : std_logic;
  signal btn_data : std_logic_vector(DATA_WIDTH - 1 downto 0);

  -- tx id fsm
  type id_t is (IDLE, LB_TX, BTN_TX);
  signal tx_id : id_t;

  -- Copy of rx data to be displayed
  signal display_data : std_logic_vector(DATA_WIDTH - 1 downto 0);

  ----------------------------
  -- COMPONENT DECLARATIONS --
  ----------------------------
  component uart_hex_display is
    generic(
      DATA_WIDTH    : natural
    );
    port(
      seg7_0_o       : out std_logic_vector(7 downto 0);
      seg7_1_o       : out std_logic_vector(7 downto 0);
      display_data_i : in  std_logic_vector(DATA_WIDTH - 1 downto 0)
    );
  end component uart_hex_display;


  component uart_baud_select is
    generic(
      BAUDRATE : natural
    );
    port(
      clk        : in  std_logic;
      rst_n      : in  std_logic;
      baud_sel_i : in  std_logic_vector(3 downto 0);
      baudrate_o : out positive
    );
  end component uart_baud_select;


  component uart_pulse_stretcher is
    generic(
      CLK_FREQ      : natural;
      PULSE_TIME_MS : natural
    );
    port(
      clk   : in std_logic;
      rst_n : in std_logic;
      trig  : in std_logic; -- Incoming trigger
      pulse : out std_logic
    );
  end component uart_pulse_stretcher;
  

  component uart_loopback is
    generic(
      DATA_WIDTH : natural
    );
    port(
      clk, rst_n    : in std_logic;
      
      -- From rx module
      rx_irq_i       : in std_logic;
      rx_irq_clear_o : out std_logic;
      rx_data_i      : in std_logic_vector(DATA_WIDTH - 1 downto 0);
  
      -- Databyte that copies the rx data or sends predefined string
      lb_data_o : out std_logic_vector(DATA_WIDTH - 1 downto 0);

      lb_ack_i  : in std_logic;
      lb_req_o  : out std_logic
    );
  end component uart_loopback;


  component uart_button_tx is
    generic(
      DATA_WIDTH   : natural;
      DEFINED_BYTE : std_logic_vector(DATA_WIDTH - 1 downto 0)
    );
    port(
      clk, rst_n : in std_logic;
      btn_in_i   : in std_logic;
      str_sel_i  : in std_logic;
      btn_data_o : out std_logic_vector(DATA_WIDTH - 1 downto 0);
      btn_req_o  : out std_logic;
      btn_ack_i  : in std_logic
    );
  end component uart_button_tx;


begin
  ------------------------------
  -- COMPONENT INSTANTIATIONS --
  ------------------------------
  i_hex_display : uart_hex_display
    generic map(
      DATA_WIDTH    => DATA_WIDTH
    )
    port map(
      seg7_1_o       => seg7_1,
      seg7_0_o       => seg7_0,
      display_data_i => display_data
    );
    
  
  i_baud_select : uart_baud_select
  generic map(
    BAUDRATE => BAUDRATE
  )
  port map(
    clk        => clk,
    rst_n      => rst_n,
    baud_sel_i => baud_sel_i,
    baudrate_o => baudrate_o
  );


  i_pulse_stretcher : uart_pulse_stretcher
    generic map(
      CLK_FREQ      => CLK_FREQ,
      PULSE_TIME_MS => LED_TIME_MS
    )
    port map(
      clk   => clk,
      rst_n => rst_n,
      trig  => rx_irq_i,
      pulse => led_en_o
    );

  i_loopback : uart_loopback
    generic map(
      DATA_WIDTH => DATA_WIDTH
    )
    port map(
      clk            => clk,
      rst_n          => rst_n,
      rx_irq_i       => rx_irq_i,
      rx_irq_clear_o => rx_irq_clear_o,
      rx_data_i      => rx_data_i,
      lb_data_o      => lb_data,
      lb_ack_i       => lb_ack,
      lb_req_o       => lb_req
    );

  i_button_tx : uart_button_tx
    generic map(
      DATA_WIDTH   => DATA_WIDTH,
      DEFINED_BYTE => CFG_DEFINED_BYTE
    )
    port map(
      clk        => clk,
      rst_n      => rst_n,
      btn_in_i   => btn_in_i,
      str_sel_i  => str_sel_i,
      btn_data_o => btn_data,
      btn_ack_i  => btn_ack,
      btn_req_o  => btn_req
    );
  
  ---------------
  -- PROCESSES --
  ---------------
  ------------------------------
  -- DISPLAY REGISTER --
  ------------------------------
  -- Display data register. Copies incoming rx data so a valid byte always is displayed.
  p_display_reg : process(clk, rst_n) is
  begin
    if rst_n = '0' then
      display_data <= (others => '0');
    elsif rising_edge(clk) then
      if rx_irq_i = '1' then
        display_data <= rx_data_i;
      end if;
    end if;
  end process p_display_reg;
  

  p_uart_ctrl : process(clk, rst_n) is
  begin
    if rst_n = '0' then
      tx_id <= IDLE;

    elsif rising_edge(clk) then
      case tx_id is
        when IDLE     =>
          if btn_req = '1' then
            tx_id <= BTN_TX;
          elsif lb_req = '1' then
            tx_id <= LB_TX;
          end if;

        when LB_TX    =>
          if tx_ready_i = '1' then
            tx_id  <= IDLE;
          end if;

        when BTN_TX   =>
          if tx_ready_i = '1' then
            tx_id <= IDLE;
          end if;
      end case;
    end if;
  end process p_uart_ctrl;


  ----------------
  -- CONCURRENT --
  ----------------
  -- Kombinatorisk mux mot tx (sender request puls når tx er ledig)
  tx_req_o <= lb_req and tx_ready_i when tx_id = LB_TX else
              btn_req and tx_ready_i when tx_id = BTN_TX else
              '0';

  tx_data_o <= lb_data  when tx_id = LB_TX else
             btn_data when tx_id = BTN_TX else
            (others => '0');

  -- Ack sendes til den som eier tx
  lb_ack  <= tx_ready_i when tx_id = LB_TX else '0';
  btn_ack <= tx_ready_i when tx_id = BTN_TX else '0';
end architecture rtl;

