-------------------------------------------------
-- uart_top_level_module_tb.vhd
-------------------------------------------------
-- System test of the whole UART project, only via the pins of uart_top_level_module.
-- uart_tx_pin is decoded by a monitor process, and uart_rx_pin is driven by stimuli.
-- The testbench uses the values in uart_config_pkg (data bits, parity, shift direction).
--
--  1. Reset:               tx idle high, LED off, display 00
--  2. Echo of one char:    RX_01-04, TX_01-04, CTRL_01-03 (tx, display, LED)
--  3. Different pattern values
--  4. 20 characters back to back (FIFO, no loss, correct order)
--  5. LED goes out after LED_TIME_MS
--  6. Button press:        one character (CTRL_04), LED stays off
--  7. Button and received character at the same time (arbitration, both are sent)
--  8. String on button press (CTRL_05), then normal echo
--  9. Baud rate selection with switches (CTRL_06), 100k, 500k, 1M and back
-- 10. Error handling:      stop bit low, parity error, false start, short noise pulse
-- 11. Reset during operation
-------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.uart_config_pkg.all;

entity uart_top_level_module_tb is
end entity uart_top_level_module_tb;

architecture tb of uart_top_level_module_tb is

  ----------------------------
  -- COMPONENT DECLARATIONS --
  ----------------------------
  component uart_top_level_module is
    generic(
      DATA_WIDTH      : natural;
      SYS_CLK_FREQ    : natural;
      BAUDRATE        : natural;
      LED_TIME_MS     : natural;
      SHIFT_DIRECTION : character;
      PARITY_MODE     : natural
    );
    port(
      clk         : in  std_logic;
      rst_n       : in  std_logic;
      hex1        : out std_logic_vector(7 downto 0);
      hex0        : out std_logic_vector(7 downto 0);
      led_en      : out std_logic;
      btn_in      : in  std_logic;
      str_sel     : in  std_logic;
      baud_sel    : in  std_logic_vector(3 downto 0);
      uart_rx_pin : in  std_logic;
      uart_tx_pin : out std_logic
    );
  end component uart_top_level_module;

  ---------------
  -- CONSTANTS --
  ---------------
  constant DATA_WIDTH      : natural   := CFG_DATA_WIDTH;
  constant PARITY_MODE     : natural   := CFG_PARITY_MODE;
  constant SHIFT_DIRECTION : character := CFG_SHIFT_DIRECTION;
  constant LED_TIME_MS     : natural   := 1;          -- short for fast simulation
  constant CLK_PER         : time      := 1 sec / CFG_CLK_FREQ;
  constant BTN_BYTE        : std_logic_vector(DATA_WIDTH - 1 downto 0) := CFG_DEFINED_BYTE;
  constant STR_LEN         : natural   := CFG_DEFINED_STRING'length;

  -- 7-segment, active low, bit 7 = decimal point (off)
  type seg_array_t is array (0 to 15) of std_logic_vector(7 downto 0);
  constant SEG : seg_array_t := (
    "11000000", "11111001", "10100100", "10110000",  -- 0 1 2 3
    "10011001", "10010010", "10000010", "11111000",  -- 4 5 6 7
    "10000000", "10010000", "10001000", "10000011",  -- 8 9 A b
    "11000110", "10100001", "10000110", "10001110"   -- C d E F
  );

  -------------
  -- SIGNALS --
  -------------
  signal clk         : std_logic := '0';
  signal rst_n       : std_logic := '0';
  signal hex1        : std_logic_vector(7 downto 0);
  signal hex0        : std_logic_vector(7 downto 0);
  signal led_en      : std_logic;
  signal baud_sel    : std_logic_vector(3 downto 0) := "0000";
  signal str_sel     : std_logic := '0';
  signal btn_in      : std_logic := '1';  -- button: '1' = released
  signal uart_rx_pin : std_logic := '1';  -- idle high
  signal uart_tx_pin : std_logic;

  -- The bit period the testbench is using right now (changed together with baud_sel)
  signal bit_time : time := 1 sec / CFG_BAUDRATE;

  -- From the monitor on uart_tx_pin
  type byte_log_t is array (0 to 127) of std_logic_vector(DATA_WIDTH - 1 downto 0);
  signal tx_log   : byte_log_t := (others => (others => '0'));
  signal tx_count : natural := 0;
  signal mon_errs : natural := 0;

  ---------------
  -- FUNCTIONS --
  ---------------
  function to_str(v : std_logic_vector) return string is
  begin
    return integer'image(to_integer(unsigned(v)));
  end function;

  -- Number of data bit no. k that is sent (0 = first on the line)
  function bit_idx(k : natural) return natural is
  begin
    if SHIFT_DIRECTION = 'R' then
      return k;
    else
      return DATA_WIDTH - 1 - k;
    end if;
  end function;

  -- Parity bit: mode 1 = odd, mode 2 = even (own calculation, not from the package)
  function parity_of(d : std_logic_vector; mode : natural) return std_logic is
    variable p : std_logic := '0';
  begin
    for i in d'range loop
      p := p xor d(i);
    end loop;
    if mode = 1 then
      p := not p;
    end if;
    return p;
  end function;

  -- Baud rate for a switch value (CTRL_06)
  function baud_of(sel : std_logic_vector(3 downto 0)) return natural is
    variable n : natural := to_integer(unsigned(sel));
  begin
    if n = 0 then
      return CFG_BAUDRATE;
    elsif n <= 10 then
      return n * 100_000;
    else
      return 1_000_000;
    end if;
  end function;

begin

  clk <= not clk after CLK_PER / 2;

  i_dut : uart_top_level_module
    generic map(
      DATA_WIDTH      => DATA_WIDTH,
      SYS_CLK_FREQ    => CFG_CLK_FREQ,
      BAUDRATE        => CFG_BAUDRATE,
      LED_TIME_MS     => LED_TIME_MS,
      SHIFT_DIRECTION => SHIFT_DIRECTION,
      PARITY_MODE     => PARITY_MODE
    )
    port map(
      clk         => clk,
      rst_n       => rst_n,
      hex1        => hex1,
      hex0        => hex0,
      led_en      => led_en,
      btn_in      => btn_in,
      str_sel     => str_sel,
      baud_sel    => baud_sel,
      uart_rx_pin => uart_rx_pin,
      uart_tx_pin => uart_tx_pin
    );

  ------------------------------------------------
  -- MONITOR: decodes frames on uart_tx_pin
  -- (start, data bits, possibly parity, stop. Read in the middle of each bit)
  ------------------------------------------------
  p_tx_monitor : process is
    variable b  : std_logic_vector(DATA_WIDTH - 1 downto 0);
    variable bt : time;
  begin
    wait until rising_edge(rst_n);
    loop
      wait until falling_edge(uart_tx_pin);
      if rst_n = '1' then
        bt := bit_time;
        wait for bt / 2;
        if uart_tx_pin /= '0' then
          report "TX: startbit er ikke lav midt i biten" severity error;
          mon_errs <= mon_errs + 1;
        end if;
        for k in 0 to DATA_WIDTH - 1 loop
          wait for bt;
          b(bit_idx(k)) := uart_tx_pin;
        end loop;
        if PARITY_MODE /= 0 then
          wait for bt;
          if uart_tx_pin /= parity_of(b, PARITY_MODE) then
            report "TX: feil paritetsbit" severity error;
            mon_errs <= mon_errs + 1;
          end if;
        end if;
        wait for bt;
        if uart_tx_pin /= '1' then
          report "TX: stoppbit mangler" severity error;
          mon_errs <= mon_errs + 1;
        end if;
        report "TX ut: " & to_str(b) & " ved " & integer'image(now / 1 us) & " us";
        tx_log(tx_count) <= b;
        tx_count         <= tx_count + 1;
      end if;
    end loop;
  end process p_tx_monitor;

  ------------------------------------------------
  -- STIMULI
  ------------------------------------------------
  p_stimuli : process is
    variable errs : natural := 0;
    variable n    : natural;
    variable last : std_logic_vector(DATA_WIDTH - 1 downto 0) := (others => '0');

    procedure expect(constant ok : in boolean; constant msg : in string) is
    begin
      if not ok then
        report "FEIL: " & msg severity error;
        errs := errs + 1;
      end if;
    end procedure;

    -- Sends a frame on uart_rx_pin.
    --   stop_ok    : false gives a low stop bit (framing error)
    --   parity_ok  : false inverts the parity bit (only if parity is on)
    --   glitch_bit : data bit no. (0 = first on the line) that gets a short noise pulse
    --                in the middle of the bit (1/16 bit period). -1 = no noise pulse.
    procedure uart_send(constant b          : in std_logic_vector(DATA_WIDTH - 1 downto 0);
                        constant stop_ok    : in boolean := true;
                        constant parity_ok  : in boolean := true;
                        constant glitch_bit : in integer := -1) is
      variable bt : time := bit_time;
      variable v  : std_logic;
    begin
      report "RX inn: " & to_str(b) & " ved " & integer'image(now / 1 us) & " us";
      uart_rx_pin <= '0';                 -- start bit
      wait for bt;
      for k in 0 to DATA_WIDTH - 1 loop
        v := b(bit_idx(k));
        uart_rx_pin <= v;
        if k = glitch_bit then
          wait for bt * 2 / 5;
          uart_rx_pin <= not v;
          wait for bt / 16;
          uart_rx_pin <= v;
          wait for bt - bt * 2 / 5 - bt / 16;
        else
          wait for bt;
        end if;
      end loop;
      if PARITY_MODE /= 0 then
        v := parity_of(b, PARITY_MODE);
        if not parity_ok then
          v := not v;
        end if;
        uart_rx_pin <= v;
        wait for bt;
      end if;
      if stop_ok then
        uart_rx_pin <= '1';               -- stop bit
      else
        uart_rx_pin <= '0';               -- error: stop bit low
      end if;
      wait for bt;
      uart_rx_pin <= '1';
    end procedure;

    -- Waits until the monitor has received n characters in total
    procedure wait_tx(constant total : in natural) is
    begin
      if tx_count < total then
        wait until tx_count >= total for (total - tx_count + 4) * 12 * bit_time;
      end if;
      expect(tx_count >= total,
             "timeout, fikk " & integer'image(tx_count) & " av " &
             integer'image(total) & " tegn paa uart_tx_pin");
    end procedure;

    procedure check_tx(constant idx : in natural;
                       constant b   : in std_logic_vector(DATA_WIDTH - 1 downto 0)) is
    begin
      expect(tx_log(idx) = b,
             "ekko nr " & integer'image(idx) & ": fikk " & to_str(tx_log(idx)) &
             ", ventet " & to_str(b));
    end procedure;

    -- The display shows the two hex digits of the last received character
    procedure check_hex(constant b : in std_logic_vector(DATA_WIDTH - 1 downto 0)) is
      variable u : unsigned(7 downto 0) := resize(unsigned(b), 8);
    begin
      expect(hex1 = SEG(to_integer(u(7 downto 4))), "hex1 for " & to_str(b));
      expect(hex0 = SEG(to_integer(u(3 downto 0))), "hex0 for " & to_str(b));
    end procedure;

    -- Sends one character, and checks echo, display and (optionally) LED
    procedure send_and_check(constant b : in std_logic_vector(DATA_WIDTH - 1 downto 0)) is
      variable m : natural := tx_count;
    begin
      uart_send(b);
      wait_tx(m + 1);
      check_tx(m, b);
      check_hex(b);
      last := b;
    end procedure;

    -- Presses the button (active low) for hold times bit periods
    procedure press_button(constant hold : in natural := 10) is
    begin
      report "KNAPP trykket ved " & integer'image(now / 1 us) & " us";
      btn_in <= '0';
      wait for hold * bit_time;
      btn_in <= '1';
    end procedure;

    -- Selects baud rate with switches. Waits for the synchronisation, and updates bit_time.
    procedure set_baud(constant sel : in std_logic_vector(3 downto 0)) is
    begin
      baud_sel <= sel;
      bit_time <= 1 sec / baud_of(sel);
      wait for 20 * CLK_PER;
      report "Baudrate " & integer'image(baud_of(sel)) & " valgt";
    end procedure;

    type pattern_t is array (natural range <>) of std_logic_vector(DATA_WIDTH - 1 downto 0);
    constant PATTERNS : pattern_t := (
      (DATA_WIDTH - 1 downto 0 => '0'),                                  -- 00...
      (DATA_WIDTH - 1 downto 0 => '1'),                                  -- FF...
      std_logic_vector(to_unsigned(16#55#, DATA_WIDTH)),
      std_logic_vector(to_unsigned(16#AA#, DATA_WIDTH)),
      std_logic_vector(to_unsigned(16#01#, DATA_WIDTH)),
      std_logic_vector(to_unsigned(16#80#, DATA_WIDTH))
    );

    variable frame_time : time;
    variable seen_btn, seen_rx : boolean;

  begin
    ------------------------------------------------
    -- 1. Reset
    ------------------------------------------------
    report "--- 1. Reset ---";
    rst_n <= '0';
    wait for 10 * CLK_PER;
    rst_n <= '1';
    wait for 10 * CLK_PER;
    expect(uart_tx_pin = '1', "uart_tx_pin skal vaere hoy (idle) etter reset");
    expect(led_en = '0',      "LED skal vaere av etter reset");
    check_hex(x"00");
    wait for 3 * bit_time;
    expect(tx_count = 0,      "ingen tegn skal sendes etter reset");

    ------------------------------------------------
    -- 2. One character: echo, display and LED
    ------------------------------------------------
    report "--- 2. Ett tegn ---";
    uart_send(x"3C");
    wait for 2 * bit_time;
    check_hex(x"3C");
    expect(led_en = '1', "LED skal lyse etter mottatt tegn");
    wait_tx(1);
    check_tx(0, x"3C");
    last := x"3C";
    wait for 3 * bit_time;

    ------------------------------------------------
    -- 3. Patterns
    ------------------------------------------------
    report "--- 3. Monstre ---";
    for i in PATTERNS'range loop
      send_and_check(PATTERNS(i));
      wait for 2 * bit_time;
    end loop;

    ------------------------------------------------
    -- 4. 20 characters back to back
    ------------------------------------------------
    report "--- 4. 20 tegn uten pause ---";
    n := tx_count;
    for i in 0 to 19 loop
      uart_send(std_logic_vector(to_unsigned(16#30# + i, DATA_WIDTH)));
    end loop;
    last := std_logic_vector(to_unsigned(16#30# + 19, DATA_WIDTH));
    wait_tx(n + 20);
    for i in 0 to 19 loop
      check_tx(n + i, std_logic_vector(to_unsigned(16#30# + i, DATA_WIDTH)));
    end loop;
    expect(tx_count = n + 20, "feil antall tegn etter 20 rett etter hverandre");
    check_hex(last);

    ------------------------------------------------
    -- 5. LED goes out after LED_TIME_MS
    ------------------------------------------------
    report "--- 5. LED slukker ---";
    wait for LED_TIME_MS * 1 ms + 100 us;
    expect(led_en = '0', "LED skal vaere slukket etter LED_TIME_MS");

    ------------------------------------------------
    -- 6. Button press: one character
    ------------------------------------------------
    report "--- 6. Knapp, ett tegn ---";
    str_sel <= '0';
    wait for 10 * CLK_PER;
    n := tx_count;
    press_button;
    wait_tx(n + 1);
    check_tx(n, BTN_BYTE);
    check_hex(last);                   -- the display still shows the last received character
    expect(led_en = '0', "LED skal ikke lyse ved knappetrykk");
    wait for 15 * bit_time;
    expect(tx_count = n + 1, "ett knappetrykk ga mer enn ett tegn");

    -- A long press still gives only one character
    n := tx_count;
    press_button(60);
    wait_tx(n + 1);
    wait for 20 * bit_time;
    expect(tx_count = n + 1, "langt knappetrykk ga mer enn ett tegn");
    check_tx(n, BTN_BYTE);

    ------------------------------------------------
    -- 7. Button and received character at the same time
    ------------------------------------------------
    report "--- 7. Knapp og rx samtidig ---";
    n := tx_count;
    -- press in the middle of a received frame: both characters must be sent
    btn_in <= '0' after 4 * bit_time, '1' after 4 * bit_time + 10 * bit_time;
    uart_send(x"5A");
    last := x"5A";
    wait_tx(n + 2);
    seen_btn := (tx_log(n) = BTN_BYTE) or (tx_log(n + 1) = BTN_BYTE);
    seen_rx  := (tx_log(n) = x"5A")    or (tx_log(n + 1) = x"5A");
    expect(seen_btn, "knapptegnet mangler naar knapp og rx kommer samtidig");
    expect(seen_rx,  "ekkoet mangler naar knapp og rx kommer samtidig");
    wait for 20 * bit_time;
    expect(tx_count = n + 2, "feil antall tegn ved samtidig knapp og rx");
    check_hex(x"5A");

    ------------------------------------------------
    -- 8. String on button press
    ------------------------------------------------
    report "--- 8. Streng ---";
    str_sel <= '1';
    wait for 10 * CLK_PER;
    n := tx_count;
    press_button;
    wait_tx(n + STR_LEN);
    for i in 0 to STR_LEN - 1 loop
      check_tx(n + i, CFG_DEFINED_STRING(CFG_DEFINED_STRING'low + i));
    end loop;
    wait for 15 * bit_time;
    expect(tx_count = n + STR_LEN, "strengen hadde feil lengde");

    -- Echo still works after the string
    send_and_check(x"C3");
    wait for 3 * bit_time;

    -- Back to one character
    str_sel <= '0';
    wait for 10 * CLK_PER;
    n := tx_count;
    press_button;
    wait_tx(n + 1);
    check_tx(n, BTN_BYTE);
    wait for 15 * bit_time;
    expect(tx_count = n + 1, "ett tegn skal sendes naar str_sel er 0");

    ------------------------------------------------
    -- 9. Baud rate with switches
    ------------------------------------------------
    report "--- 9. Baudrate ---";
    for s in 1 to 11 loop
      if s = 1 or s = 5 or s = 10 or s = 11 then   -- 100k, 500k, 1M and "over 1M"
        set_baud(std_logic_vector(to_unsigned(s, 4)));
        send_and_check(x"96");
        wait for 3 * bit_time;
        send_and_check(x"69");
        wait for 3 * bit_time;
        -- The button sends with the selected baud rate
        n := tx_count;
        press_button(20);
        wait_tx(n + 1);
        check_tx(n, BTN_BYTE);
        wait for 3 * bit_time;
      end if;
    end loop;
    set_baud("0000");
    send_and_check(x"E1");
    wait for 3 * bit_time;

    ------------------------------------------------
    -- 10. Error handling
    ------------------------------------------------
    report "--- 10. Feil ---";
    -- Stop bit low: the character is discarded, no echo, display unchanged
    n := tx_count;
    uart_send(x"77", stop_ok => false);
    wait for 15 * bit_time;
    expect(tx_count = n, "tegn med lavt stoppbit skal forkastes");
    check_hex(last);

    -- The receiver is ready for the next frame afterwards
    send_and_check(x"77");
    wait for 3 * bit_time;

    -- Parity error (only if parity is on)
    if PARITY_MODE /= 0 then
      n := tx_count;
      uart_send(x"42", parity_ok => false);
      wait for 15 * bit_time;
      expect(tx_count = n, "tegn med feil paritet skal forkastes");
      check_hex(last);
      send_and_check(x"42");
      wait for 3 * bit_time;
    end if;

    -- False start: short pulse (1/4 bit) on the line must not give a character
    n := tx_count;
    uart_rx_pin <= '0';
    wait for bit_time / 4;
    uart_rx_pin <= '1';
    wait for 15 * bit_time;
    expect(tx_count = n, "kort puls skal ikke tolkes som startbit");
    check_hex(last);
    send_and_check(x"1E");
    wait for 3 * bit_time;

    -- Short noise pulse in the middle of a data bit: the majority vote must give the correct character
    for k in 0 to DATA_WIDTH - 1 loop
      n := tx_count;
      uart_send(x"A5", glitch_bit => k);
      wait_tx(n + 1);
      check_tx(n, x"A5");
      last := x"A5";
      wait for 2 * bit_time;
    end loop;
    check_hex(x"A5");

    -- Transmission that starts with no fixed relation to the clock
    wait for 123 ns;
    send_and_check(x"0F");
    wait for 77 ns;
    send_and_check(x"F0");

    ------------------------------------------------
    -- 11. Reset during operation
    ------------------------------------------------
    report "--- 11. Reset midt i drift ---";
    wait for 5 * bit_time;
    n := tx_count;
    rst_n <= '0';
    wait for 10 * CLK_PER;
    check_hex(x"00");
    expect(led_en = '0',      "LED skal vaere av under reset");
    expect(uart_tx_pin = '1', "uart_tx_pin skal vaere hoy under reset");
    rst_n <= '1';
    wait for 15 * bit_time;
    expect(tx_count = n, "ingen tegn skal sendes etter reset");

    -- The system works again after reset
    send_and_check(x"A5");

    ------------------------------------------------
    -- Result
    ------------------------------------------------
    wait for 5 * bit_time;
    errs := errs + mon_errs;
    if errs = 0 then
      report "TESTBENCH FERDIG: ingen feil" severity note;
    else
      report "TESTBENCH FERDIG: " & integer'image(errs) & " feil" severity error;
    end if;
    finish;
  end process p_stimuli;

end architecture tb;
