library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;
use work.uart_parity_pkg.all;

entity uart_rx is
  generic(
    DATA_WIDTH      : natural   := CFG_DATA_WIDTH;
    CLK_FREQ        : natural   := CFG_CLK_FREQ;
    SHIFT_DIRECTION : character := CFG_SHIFT_DIRECTION;
    PARITY_MODE     : natural   := CFG_PARITY_MODE
  );
  port(
    clk            : in  std_logic;
    rst_n          : in  std_logic;
    baudrate_i     : in  positive; -- Baudrate i bit/s

    uart_rx_pin_i  : in  std_logic; -- Async serial data incoming
    rx_irq_clear_i : in  std_logic;
    rx_irq_o       : out std_logic;
    rx_data_o      : out std_logic_vector(DATA_WIDTH - 1 downto 0)
  );
end entity uart_rx;



architecture rtl of uart_rx is
  ----------------------------
  -- COMPONENT DECLARATIONS --
  ----------------------------
  component uart_shift_register is
      generic(
          DATA_WIDTH      : natural;
          SHIFT_DIRECTION : character -- 'L' generates a shift to the left. 'R' generates shift to the right
      );
      port(
          clk      : in  std_logic;
          rst_n    : in  std_logic;

          shift_en : in  std_logic;
          din      : in  std_logic;
          dout     : out std_logic_vector(DATA_WIDTH - 1 downto 0)
      );
  end component uart_shift_register;


  component uart_baud_clk_generator is
      generic(
          NUMBER_OF_CLOCKS : natural;
          CLK_FREQ         : natural
      );
      port(
          clk      : in  std_logic;
          rst_n    : in  std_logic;
          rate_i   : in  positive;
          start    : in  std_logic;
          baud_clk : out std_logic;
          ready    : out std_logic
      );
  end component uart_baud_clk_generator;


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

  component uart_fifo is
    generic(
      DATA_WIDTH : natural;
      DEPTH      : natural
    );
    port(
      clk, rst_n  : in  std_logic;
      push_i      : in  std_logic;
      push_data_i : in  std_logic_vector(DATA_WIDTH - 1 downto 0);
      pop_i       : in  std_logic;
      data_o      : out std_logic_vector(DATA_WIDTH - 1 downto 0);
      empty_o     : out std_logic;
      full_o      : out std_logic
    );
  end component uart_fifo;
  ---------------------------
  -- CONSTANT DECLARATIONS --
  ---------------------------
  -- Baudgeneratoren gir 8 pulser per bit (8x oversampling).
  -- Hver bit samples 5 ganger rundt midten, i pulse nr. 1 til 5 av de 8.
  constant OVERSAMPLING : natural := 8;
  constant SAMPLE_FIRST : natural := 1;
  constant SAMPLE_LAST  : natural := 5;

  -- FIFO
  constant FIFO_DEPTH      : natural := 16;


  ---------------------------
  -- FUNCTION DECLARATIONS --
  ---------------------------
  -- Bitnummer i rammen: startbit = 0, databit = 1 til DATA_WIDTH, paritetsbit (hvis paritet er på)
  -- = DATA_WIDTH + 1, og stoppbit er den siste.
  function calc_stop_index return natural is
  begin
    if PARITY_MODE = 0 then
      return DATA_WIDTH + 1;
    else
      return DATA_WIDTH + 2;
    end if;
  end function calc_stop_index;

  constant STOP_INDEX : natural := calc_stop_index;

  -- Antall pulser baudgeneratoren skal gi før stoppbiten er ferdig samplet.
  -- Alle bit før stoppbiten bruker 8 pulser hver, og stoppbiten bruker puls 0 til SAMPLE_LAST.
  constant NUMBER_OF_TICKS : natural := OVERSAMPLING * STOP_INDEX + SAMPLE_LAST + 1;
  
  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------

  signal uart_rx_synced       : std_logic;
  signal rx_falling_edge      : std_logic;
  signal start                : std_logic;
  signal baud_clk             : std_logic;
  signal ready                : std_logic;
  signal os_count             : natural range 0 to OVERSAMPLING - 1;
  signal bit_count            : natural range 0 to STOP_INDEX + 1;
  signal stop_bit             : std_logic;
  signal parity_bit           : std_logic;
  signal rx_data_int          : std_logic_vector(DATA_WIDTH - 1 downto 0);
  signal ones                 : natural range 0 to 5; -- antall enere av de 5 samplingene
  signal sample_value         : natural range 0 to 1;
  signal majority             : std_logic;
  signal rx_shift_en          : std_logic;

  -- Signaler til uart_fifo
  signal rx_push    : std_logic;
  signal fifo_empty : std_logic;


  type rx_state_type is (IDLE, START_BAUD, COLLECT_DATA, CHECK_FRAME, ASSERT_IRQ);
  signal state : rx_state_type;

begin

  -- Fra FIFO: rx_irq_o er '1' så lenge fifo ikke er tom
  rx_irq_o <= not fifo_empty;

  rx_push <= '1' when state = ASSERT_IRQ else '0';

  -- Flertallsvalg: minst 3 av 5 samplinger må være '1'
  sample_value <= 1 when uart_rx_synced = '1' else 0;
  majority     <= '1' when ones + sample_value >= 3 else '0';

  -- Skift inn en bit per bitperiode, ved siste sampling. Gjelder startbit og databit
  -- (bit_count 0 til DATA_WIDTH). Startbiten skiftes ut igjen av de siste databitene.
  rx_shift_en <= baud_clk when os_count = SAMPLE_LAST and bit_count <= DATA_WIDTH else '0';

  ------------------------------
  -- COMPONENT INSTANTIATIONS --
  ------------------------------
  i_synchroniser_rx : uart_synchroniser
    generic map(
        IDLE_STATE => '1'
    )
    port map(
      clk    => clk,
      rst_n  => rst_n,
      async  => uart_rx_pin_i,
      synced => uart_rx_synced
    );

  
  i_edge_detector_rx : uart_edge_detector
  port map(
    clk       => clk,
    rst_n     => rst_n,
    sig_i     => uart_rx_synced,
    falling_o => rx_falling_edge
  );

  i_baud_clk_generator_rx : uart_baud_clk_generator
    generic map(
      NUMBER_OF_CLOCKS => NUMBER_OF_TICKS,
      CLK_FREQ         => CLK_FREQ
    )
    port map(
      clk      => clk,
      rst_n    => rst_n,
      rate_i   => OVERSAMPLING * baudrate_i,
      start    => start,
      baud_clk => baud_clk,
      ready    => ready
    );


  i_shift_register_rx : uart_shift_register
    generic map(
      DATA_WIDTH      => DATA_WIDTH,
      SHIFT_DIRECTION => SHIFT_DIRECTION
    )
    port map(
      clk      => clk,
      rst_n    => rst_n,

      shift_en => rx_shift_en,
      din      => majority,
      dout     => rx_data_int
    );


  i_fifo_rx : uart_fifo
  generic map(
    DATA_WIDTH => DATA_WIDTH,
    DEPTH      => FIFO_DEPTH
  )
  port map(
    clk         => clk,
    rst_n       => rst_n,
    push_i      => rx_push,
    push_data_i => rx_data_int,
    pop_i       => rx_irq_clear_i,
    data_o      => rx_data_o,
    empty_o     => fifo_empty,
    full_o      => open
  );
  ---------------
  -- PROCESSES --
  ---------------
  p_rx_state_machine : process(rst_n, clk)
    variable frame_ok        : std_logic;
  begin
    if rst_n = '0' then
      start      <= '0';
      os_count   <= 0;
      bit_count  <= 0;
      ones       <= 0;
      parity_bit <= '0';
      stop_bit   <= '0';
      state      <= IDLE;

    elsif rising_edge(clk) then

      case state is
          when IDLE =>
            os_count  <= 0;
            bit_count <= 0;
            if rx_falling_edge = '1' then
              state <= START_BAUD;
              start <= '1';
            end if;

          when START_BAUD =>
            start <= '0';
            state <= COLLECT_DATA;

          when COLLECT_DATA =>
            if baud_clk = '1' then
              -- Tell enere i de 5 samplingene rundt midten av biten
              if os_count = SAMPLE_FIRST then
                ones <= sample_value;
              elsif os_count > SAMPLE_FIRST and os_count <= SAMPLE_LAST then
                ones <= ones + sample_value;
              end if;

              -- Ved siste sampling er bitet ferdig
              if os_count = SAMPLE_LAST then
                bit_count <= bit_count + 1;

                -- Startbiten må fortsatt være lav midt i biten, ellers var det bare støy
                if bit_count = 0 and majority = '1' then
                  state <= IDLE;
                end if;

                -- Paritetsbiten (hvis paritet er på)
                if PARITY_MODE /= 0 and bit_count = DATA_WIDTH + 1 then
                  parity_bit <= majority;
                end if;
            
                -- Stoppbiten er den siste biten i rammen
                if bit_count = STOP_INDEX then
                  stop_bit <= majority;
                end if;

              end if;

              if os_count = OVERSAMPLING - 1 then
                os_count <= 0;
              else
                os_count <= os_count + 1;
              end if;
            end if;

            if ready = '1' then
                state <= CHECK_FRAME;
            end if;

          when CHECK_FRAME =>
            frame_ok := stop_bit;
            if PARITY_MODE /= 0 then
              if parity_bit /= calc_parity(rx_data_int, PARITY_MODE) then
                frame_ok := '0';
              end if;
            end if;

            -- Ved rammefeil eller paritetsfeil forkastes tegnet (ingen rx_irq)
            if frame_ok = '1' then
              state <= ASSERT_IRQ;
            else
              state <= IDLE;
            end if;

          when ASSERT_IRQ =>
            -- rx_push er '1' i denne tilstanden, og uart_fifo lagrer byten
            state <= IDLE;

          when others =>
            state <= IDLE;
      end case;

    end if;
  end process p_rx_state_machine;

end architecture rtl;
