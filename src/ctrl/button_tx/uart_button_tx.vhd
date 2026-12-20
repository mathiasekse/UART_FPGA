library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;

entity uart_button_tx is
  generic(
    DATA_WIDTH   : natural := CFG_DATA_WIDTH;
    DEFINED_BYTE : std_logic_vector(DATA_WIDTH - 1 downto 0) := CFG_DEFINED_BYTE
  );
  port(
    clk, rst_n  : in std_logic;
    btn_in_i    : in std_logic;
    str_sel_i   : in std_logic;
    btn_data_o  : out std_logic_vector(DATA_WIDTH - 1 downto 0);
    btn_req_o   : out std_logic;
    btn_ack_i   : in std_logic
  );
end entity uart_button_tx;



architecture rtl of uart_button_tx is
  ---------------------------
  -- COMPONENT DECLARATION --
  ---------------------------
  component uart_synchroniser is
    generic(
      IDLE_STATE : std_logic
    );
    port(
      clk    : in  std_logic;
      rst_n  : in  std_logic;
      async  : in  std_logic;
      synced : out std_logic
    );
  end component uart_synchroniser;


  component uart_edge_detector is
    port(
      clk       : in  std_logic;
      rst_n     : in  std_logic;
      sig_i     : in  std_logic;
      falling_o : out std_logic
    );
  end component uart_edge_detector;
  ---------------------------
  -- SIGNALS AND CONSTANTS --
  ---------------------------
  signal pending     : std_logic := '0';
  signal btn_synced  : std_logic;
  signal btn_pressed : std_logic;

  constant STR_LAST : natural := CFG_DEFINED_STRING'length - 1;
  signal str_synced : std_logic;
  signal send_str   : std_logic;                   -- '1' mens strengen sendes
  signal str_idx    : natural range 0 to STR_LAST; -- tegnet som ligger klart i btn_data_o

begin

  btn_req_o <= pending;

  -- Knappen er asynkron, så den går gjennom to flip-flopper først
  i_synchroniser_btn : uart_synchroniser
    generic map(
      IDLE_STATE => '1'
    )
    port map(
      clk    => clk,
      rst_n  => rst_n,
      async  => btn_in_i,
      synced => btn_synced
    );
  

  i_synchroniser_str : uart_synchroniser
  generic map(
    IDLE_STATE => '0'
  )
  port map(
    clk    => clk,
    rst_n  => rst_n,
    async  => str_sel_i,
    synced => str_synced
  );


  i_edge_detector_btn : uart_edge_detector
  port map(
    clk       => clk,
    rst_n     => rst_n,
    sig_i     => btn_synced,
    falling_o => btn_pressed
  );


  ---------------
  -- PROCESSES --
  ---------------
  p_button_tx : process(clk, rst_n) is
  begin
    if rst_n = '0' then
      btn_data_o <= (others => '0');
      pending    <= '0';
      send_str <= '0';
      str_idx  <= 0;
    elsif rising_edge(clk) then

      if btn_ack_i = '1' then
        if send_str = '1' and str_idx < STR_LAST then
          -- Tegnet er tatt imot av tx. Legg klar neste tegn og behold req
          str_idx    <= str_idx + 1;
          btn_data_o <= CFG_DEFINED_STRING(str_idx + 1);
        else
          pending  <= '0';
          send_str <= '0';
        end if;
      end if;

      -- Fallende flanke = knapp trykket ned (aktiv lav)
      if btn_pressed = '1' and pending = '0' then
        if str_synced = '1' then
          btn_data_o <= CFG_DEFINED_STRING(0);
          str_idx    <= 0;
          send_str   <= '1';
        else
          btn_data_o <= DEFINED_BYTE;
        end if;
        pending <= '1';
      end if;
    end if;
  end process p_button_tx;

end architecture rtl;