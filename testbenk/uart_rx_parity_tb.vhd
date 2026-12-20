-- Testbenk for paritet: uart_tx koblet direkte til uart_rx med samme PARITY_MODE.
-- Sender alle 256 verdier og sjekker at RX leverer riktig byte. Til slutt sendes
-- en ramme med feil paritetsbit rett inn på RX, som skal forkastes.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.uart_parity_pkg.all;

entity uart_rx_parity_tb is
  generic(
    PARITY_MODE : natural := 1;  -- 0 = ingen, 1 = odde, 2 = like
    RESULT_FILE : string  := "sim_paritet.txt"
  );
end entity uart_rx_parity_tb;

architecture tb of uart_rx_parity_tb is
  constant CLK_PERIOD : time    := 20 ns;
  constant BAUD       : positive := 115_200;
  constant BIT_T      : time    := 1 sec / BAUD;

  signal clk        : std_logic := '0';
  signal rst_n      : std_logic := '0';
  signal tx_start   : std_logic := '0';
  signal tx_data    : std_logic_vector(7 downto 0) := (others => '0');
  signal tx_ready   : std_logic;
  signal tx_line    : std_logic;
  signal inj_line   : std_logic := '1';
  signal use_inj    : boolean := false;
  signal rx_line    : std_logic;
  signal rx_clear   : std_logic := '0';
  signal rx_irq     : std_logic;
  signal rx_data    : std_logic_vector(7 downto 0);
  signal done       : boolean := false;
begin
  clk <= not clk after CLK_PERIOD / 2 when not done;
  rx_line <= inj_line when use_inj else tx_line;

  i_tx : entity work.uart_tx
    generic map(DATA_WIDTH => 8, CLK_FREQ => 50_000_000, PARITY_MODE => PARITY_MODE)
    port map(clk => clk, rst_n => rst_n, baudrate_i => BAUD, tx_start_i => tx_start,
             tx_data_i => tx_data, tx_ready_o => tx_ready, uart_tx_pin_o => tx_line);

  i_rx : entity work.uart_rx
    generic map(DATA_WIDTH => 8, CLK_FREQ => 50_000_000, SHIFT_DIRECTION => 'R', PARITY_MODE => PARITY_MODE)
    port map(clk => clk, rst_n => rst_n, baudrate_i => BAUD, uart_rx_pin_i => rx_line,
             rx_irq_clear_i => rx_clear, rx_irq_o => rx_irq, rx_data_o => rx_data);

  p_main : process
    file fout : text;
    variable l : line;
    variable errs : natural := 0;
    variable d : std_logic_vector(7 downto 0);
    variable got : boolean;
    variable p : std_logic;
  begin
    file_open(fout, RESULT_FILE, write_mode);
    wait for 100 ns;
    rst_n <= '1';
    wait until rising_edge(clk);

    for v in 0 to 255 loop
      d := std_logic_vector(to_unsigned(v, 8));
      wait until rising_edge(clk) and tx_ready = '1';
      tx_data  <= d;
      tx_start <= '1';
      wait until rising_edge(clk);
      tx_start <= '0';
      -- vent på rx_irq
      got := false;
      for k in 0 to 15 * BIT_T / CLK_PERIOD loop
        wait until rising_edge(clk);
        if rx_irq = '1' then got := true; exit; end if;
      end loop;
      if not got or rx_data /= d then
        errs := errs + 1;
      end if;
      rx_clear <= '1';
      wait until rising_edge(clk);
      rx_clear <= '0';
    end loop;
    write(l, string'("PARITY_MODE=") & integer'image(PARITY_MODE) & string'(";alle 256 verdier TX->RX;feil=") & integer'image(errs));
    writeline(fout, l);

    -- Ramme med feil paritetsbit (bare meningsfullt med paritet på)
    if PARITY_MODE /= 0 then
      wait for 3 * BIT_T;
      use_inj <= true;
      d := x"5A";
      p := not calc_parity(d, PARITY_MODE);
      inj_line <= '0'; wait for BIT_T;
      for i in 0 to 7 loop inj_line <= d(i); wait for BIT_T; end loop;
      inj_line <= p; wait for BIT_T;
      inj_line <= '1'; wait for 5 * BIT_T;
      if rx_irq = '1' then
        errs := errs + 1;
        write(l, string'("PARITY_MODE=") & integer'image(PARITY_MODE) & string'(";feil paritetsbit;tegnet ble IKKE forkastet;FEIL"));
      else
        write(l, string'("PARITY_MODE=") & integer'image(PARITY_MODE) & string'(";feil paritetsbit;tegnet forkastet;OK"));
      end if;
      writeline(fout, l);
    end if;

    file_close(fout);
    report "Paritetstest ferdig, feil = " & integer'image(errs);
    done <= true;
    wait;
  end process;
end architecture tb;
