-- Systemtest for uart_top_level_module.
-- Testbenken spiller rollen til ESP32-en: den sender rammer inn på uart_rx_pin
-- og dekoder ekkoet på uart_tx_pin. Hver test skrives som én linje i
-- resultatfilen (generic RESULT_FILE), og testbenken teller feil.
--
-- RUN_ALL = false kjører bare ett tegn ('A'), brukes for å lage bølgeformfigur.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.uart_config_pkg.all;
use work.uart_seg7_pkg.all;

entity uart_top_level_module_tb is
  generic(
    RUN_ALL     : boolean := true;
    RESULT_FILE : string  := "sim_resultater.txt"
  );
end entity uart_top_level_module_tb;

architecture tb of uart_top_level_module_tb is

  constant CLK_PERIOD : time := 20 ns;  -- 50 MHz

  type baud_array is array (0 to 10) of natural;
  constant BAUDS : baud_array := (115_200, 100_000, 200_000, 300_000, 400_000, 500_000,
                                  600_000, 700_000, 800_000, 900_000, 1_000_000);

  signal clk         : std_logic := '0';
  signal rst_n       : std_logic := '0';
  signal hex1, hex0  : std_logic_vector(7 downto 0);
  signal led_en      : std_logic;
  signal btn_in      : std_logic := '1';
  signal str_sel     : std_logic := '0';
  signal baud_sel    : std_logic_vector(3 downto 0) := "0000";
  signal uart_rx_pin : std_logic := '1';  -- inn til FPGA
  signal uart_tx_pin : std_logic;         -- ut fra FPGA

  -- Monitor (dekoder ekkoet)
  signal mon_bit_t : time := 1 sec / 115_200;
  type byte_buf is array (0 to 16383) of std_logic_vector(7 downto 0);
  type time_buf is array (0 to 16383) of time;
  signal rx_buf    : byte_buf;
  signal rx_start  : time_buf;              -- tidspunkt for startbiten
  signal rx_span   : time_buf;              -- fra startflanke til siste flanke i rammen
  signal rx_stop   : std_logic_vector(0 to 16383);
  signal rx_cnt    : natural := 0;

  signal done : boolean := false;

  function hex(v : std_logic_vector(7 downto 0)) return string is
    constant H : string(1 to 16) := "0123456789ABCDEF";
  begin
    return H(to_integer(unsigned(v(7 downto 4))) + 1) & H(to_integer(unsigned(v(3 downto 0))) + 1);
  end function;

  function pick(c : boolean; a, b : string) return string is
  begin
    if c then return a; else return b; end if;
  end function;

begin

  clk <= not clk after CLK_PERIOD / 2 when not done;

  i_dut : entity work.uart_top_level_module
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

  ---------------------------------------------------------------------------
  -- Monitor: leser rammer fra FPGA-ens TX midt i hver bit, og måler tiden fra
  -- startflanken til siste flanke i rammen (for 0x55 er det 9 bitperioder).
  ---------------------------------------------------------------------------
  p_monitor : process
    variable t0, last : time;
    variable b        : std_logic_vector(7 downto 0);
    variable bt       : time;
    variable idx      : natural;
  begin
    wait until rst_n = '1';
    loop
      wait until falling_edge(uart_tx_pin) or done;
      exit when done;
      t0 := now;
      last := now;
      bt := mon_bit_t;
      -- Samle flanker og sample midt i bitene
      for i in 0 to 9 loop
        -- vent til midten av bit i, og noter flanker underveis
        while now < t0 + bt / 2 + i * bt loop
          wait on uart_tx_pin for (t0 + bt / 2 + i * bt) - now;
          if uart_tx_pin'event then
            last := now;
          end if;
        end loop;
        if i >= 1 and i <= 8 then
          b(i - 1) := uart_tx_pin;
        elsif i = 9 then
          rx_stop(rx_cnt) <= uart_tx_pin;
        end if;
      end loop;
      idx := rx_cnt;
      rx_buf(idx)   <= b;
      rx_start(idx) <= t0;
      rx_span(idx)  <= last - t0;
      rx_cnt        <= idx + 1;
      wait for 0 ns;
    end loop;
    wait;
  end process p_monitor;

  ---------------------------------------------------------------------------
  -- Hovedprosess: sender rammer og sjekker ekkoet.
  ---------------------------------------------------------------------------
  p_main : process
    file     fout   : text;
    variable l      : line;
    variable errors : natural := 0;
    variable total_errors : natural := 0;
    variable t_send : time;
    variable n0     : natural;

    procedure log(s : string) is
      variable ll : line;
    begin
      write(ll, s);
      writeline(fout, ll);
      write(ll, s);
      writeline(output, ll);
    end procedure;

    -- Sender én ramme 8N1. stop_val = '0' gir rammefeil.
    procedure send(data : std_logic_vector(7 downto 0); bit_t : time;
                   stop_val : std_logic := '1') is
    begin
      uart_rx_pin <= '0';
      wait for bit_t;
      for i in 0 to 7 loop
        uart_rx_pin <= data(i);
        wait for bit_t;
      end loop;
      uart_rx_pin <= stop_val;
      wait for bit_t;
      uart_rx_pin <= '1';
    end procedure;

    -- Venter til monitoren har mottatt n tegn totalt, eller til timeout.
    procedure wait_rx(n : natural; timeout : time) is
      variable t_end : time := now + timeout;
    begin
      while rx_cnt < n and now < t_end loop
        wait on rx_cnt for t_end - now;
      end loop;
    end procedure;

    procedure set_baud(sel : natural) is
    begin
      baud_sel  <= std_logic_vector(to_unsigned(sel, 4));
      mon_bit_t <= 1 sec / BAUDS(sel);
      wait for 1 us;  -- bryterne går gjennom to synkroniseringsregistre
    end procedure;

    -- Sender alle 256 verdier, ett tegn om gangen, og sjekker ekkoet.
    -- Returnerer antall feil.
    procedure test_all_values(bit_t : time; gap_bits : real; errs : out natural) is
      variable e : natural := 0;
      variable d : std_logic_vector(7 downto 0);
      variable n : natural;
    begin
      for v in 0 to 255 loop
        d := std_logic_vector(to_unsigned(v, 8));
        n := rx_cnt;
        send(d, bit_t);
        wait for bit_t * gap_bits;
        wait_rx(n + 1, 30 * bit_t);
        if rx_cnt /= n + 1 then
          e := e + 1;
          -- tøm eventuelle sene tegn
          wait for 20 * bit_t;
        elsif rx_buf(n) /= d or rx_stop(n) /= '1' then
          e := e + 1;
        end if;
      end loop;
      errs := e;
    end procedure;

    variable bit_t   : time;
    variable span_ns : real;
    variable lat     : time;
    variable errs    : natural;
    variable d       : std_logic_vector(7 downto 0);
    variable ok_cnt  : natural;
    variable eps     : real;

  begin
    file_open(fout, RESULT_FILE, write_mode);

    rst_n <= '0';
    wait for 200 ns;
    rst_n <= '1';
    wait for 1 us;

    -------------------------------------------------------------------------
    if not RUN_ALL then
      -- Ett tegn for bølgeformen
      bit_t := 1 sec / 115_200;
      send(x"41", bit_t);
      wait_rx(1, 30 * bit_t);
      wait for 2 * bit_t;
      log("Bolgeform: sendt 41, mottatt " & hex(rx_buf(0)));
      done <= true;
      wait;
    end if;

    -------------------------------------------------------------------------
    -- T1: Ekko og bittid for 0x55 på alle 11 baudrater
    -------------------------------------------------------------------------
    log("# T1 ekko av 0x55 og malt bittid per baudrate");
    log("# baud_sel;baudrate;ideell_bittid_ns;malt_bittid_ns;avvik_ppm;forsinkelse_us;ekko");
    for s in 0 to 10 loop
      set_baud(s);
      bit_t := 1 sec / BAUDS(s);
      n0 := rx_cnt;
      t_send := now;
      send(x"55", bit_t);
      wait_rx(n0 + 1, 30 * bit_t);
      wait for 2 * bit_t;
      if rx_cnt = n0 + 1 and rx_buf(n0) = x"55" then
        span_ns := real(rx_span(n0) / 1 fs) / 1.0e6 / 9.0;
        lat := rx_start(n0) - t_send;
        log(to_string(std_logic_vector(to_unsigned(s, 4))) & ";" & integer'image(BAUDS(s)) & ";" &
            real'image(1.0e9 / real(BAUDS(s))) & ";" & real'image(span_ns) & ";" &
            real'image((span_ns / (1.0e9 / real(BAUDS(s))) - 1.0) * 1.0e6) & ";" &
            real'image(real(lat / 1 ns) / 1000.0) & ";OK");
      else
        total_errors := total_errors + 1;
        log(to_string(std_logic_vector(to_unsigned(s, 4))) & ";" & integer'image(BAUDS(s)) & ";;;;;FEIL");
      end if;
    end loop;

    -------------------------------------------------------------------------
    -- T2: Alle 256 verdier på alle baudrater
    -------------------------------------------------------------------------
    log("# T2 alle 256 verdier per baudrate");
    log("# baudrate;sendt;feil");
    for s in 0 to 10 loop
      set_baud(s);
      bit_t := 1 sec / BAUDS(s);
      test_all_values(bit_t, 1.0, errs);
      total_errors := total_errors + errs;
      log(integer'image(BAUDS(s)) & ";256;" & integer'image(errs));
    end loop;

    -------------------------------------------------------------------------
    -- T3: Byge, 100 tegn helt tett (ingen pause mellom rammene)
    -------------------------------------------------------------------------
    log("# T3 byge med 100 tegn uten pause");
    log("# baudrate;sendt;mottatt;feil_verdi");
    for s in 0 to 10 loop
      if s = 0 or s = 10 then
        set_baud(s);
        bit_t := 1 sec / BAUDS(s);
        n0 := rx_cnt;
        for k in 0 to 99 loop
          send(std_logic_vector(to_unsigned((k * 37 + 11) mod 256, 8)), bit_t);
        end loop;
        wait_rx(n0 + 100, 40 * bit_t);
        wait for 20 * bit_t;
        errs := 0;
        for k in 0 to 99 loop
          if n0 + k < rx_cnt and rx_buf(n0 + k) /= std_logic_vector(to_unsigned((k * 37 + 11) mod 256, 8)) then
            errs := errs + 1;
          end if;
        end loop;
        if rx_cnt - n0 /= 100 or errs /= 0 then
          total_errors := total_errors + 1;
        end if;
        log(integer'image(BAUDS(s)) & ";100;" & integer'image(rx_cnt - n0) & ";" & integer'image(errs));
      end if;
    end loop;

    -------------------------------------------------------------------------
    -- T4: Toleranse for avvik i senderens baudrate (alle 256 verdier per punkt)
    -------------------------------------------------------------------------
    log("# T4 toleranse for baudavvik hos senderen");
    log("# baudrate;avvik_prosent;feil_av_256");
    for s in 0 to 10 loop
      if s = 0 or s = 10 then
        set_baud(s);
        for p in -7 to 7 loop
          eps := real(p) / 100.0;
          bit_t := (1 sec / BAUDS(s)) * (1.0 / (1.0 + eps));  -- p % raskere sender
          test_all_values(bit_t, 2.0, errs);
          log(integer'image(BAUDS(s)) & ";" & integer'image(p) & ";" & integer'image(errs));
        end loop;
      end if;
    end loop;

    -------------------------------------------------------------------------
    -- T5: Feilinnsprøyting på 115200 baud
    -------------------------------------------------------------------------
    log("# T5 feilinnsproyting (115200 baud)");
    log("# test;forventet;resultat;status");
    set_baud(0);
    bit_t := 1 sec / 115_200;

    -- a) Rammefeil: stoppbit = 0. Tegnet skal forkastes.
    n0 := rx_cnt;
    send(x"3C", bit_t, '0');
    wait for 30 * bit_t;
    if rx_cnt = n0 then
      log("Rammefeil (stoppbit=0);ingen ekko;ingen ekko;OK");
    else
      total_errors := total_errors + 1;
      log("Rammefeil (stoppbit=0);ingen ekko;ekko " & hex(rx_buf(n0)) & ";FEIL");
    end if;
    -- Neste gyldige tegn skal komme gjennom
    n0 := rx_cnt;
    send(x"C3", bit_t);
    wait_rx(n0 + 1, 30 * bit_t);
    if rx_cnt = n0 + 1 and rx_buf(n0) = x"C3" then
      log("Gyldig tegn etter rammefeil;C3;" & hex(rx_buf(n0)) & ";OK");
    else
      total_errors := total_errors + 1;
      log("Gyldig tegn etter rammefeil;C3;-;FEIL");
    end if;
    wait for 5 * bit_t;

    -- b) Falsk startbit: korte lave pulser på linja
    for g in 1 to 8 loop
      n0 := rx_cnt;
      uart_rx_pin <= '0';
      wait for g * 500 ns;
      uart_rx_pin <= '1';
      wait for 30 * bit_t;
      log("Lav puls " & integer'image(g * 500) & " ns;ingen ekko ved puls < ca. halv bit;" &
          pick(rx_cnt = n0, "ingen ekko", "ekko " & hex(rx_buf(n0))) & ";" &
          pick(rx_cnt = n0 or g * 500 ns > bit_t / 2, "OK", "FEIL"));
      if rx_cnt /= n0 and g * 500 ns <= bit_t / 2 then
        total_errors := total_errors + 1;
      end if;
    end loop;

    -- c) Støypuls midt i en databit (ett sample feil). Flertallsvalget skal rette den.
    for w in 1 to 3 loop
      n0 := rx_cnt;
      d := x"00";
      uart_rx_pin <= '0';            -- startbit
      wait for bit_t;
      for i in 0 to 7 loop
        uart_rx_pin <= d(i);
        if i = 3 then                -- støypuls midt i bit 3
          wait for bit_t / 2 - (w * 600 ns) / 2;
          uart_rx_pin <= '1';
          wait for w * 600 ns;
          uart_rx_pin <= d(i);
          wait for bit_t / 2 - (w * 600 ns) / 2;
        else
          wait for bit_t;
        end if;
      end loop;
      uart_rx_pin <= '1';
      wait for bit_t;
      wait_rx(n0 + 1, 30 * bit_t);
      wait for 2 * bit_t;
      if rx_cnt = n0 + 1 then
        log("Stoypuls " & integer'image(w * 600) & " ns i databit 3;00;" & hex(rx_buf(n0)) & ";" &
            pick(rx_buf(n0) = x"00", "OK", "FEIL"));
        if rx_buf(n0) /= x"00" and w = 1 then
          total_errors := total_errors + 1;
        end if;
      else
        log("Stoypuls " & integer'image(w * 600) & " ns i databit 3;00;ingen ekko;FEIL");
      end if;
    end loop;

    -------------------------------------------------------------------------
    -- T6: Kontrollmodulen: 7-segment, LED og knapp
    -------------------------------------------------------------------------
    log("# T6 kontrollmodul (115200 baud)");
    log("# test;forventet;resultat;status");
    set_baud(0);
    bit_t := 1 sec / 115_200;
    -- Vent til LED-en fra tidligere tester har sluknet
    if led_en = '1' then
      wait until led_en = '0';
    end if;
    wait for 10 * bit_t;

    -- a) 7-segment viser mottatt byte som to hex-siffer, og LED tennes
    for v in 0 to 2 loop
      case v is
        when 0 => d := x"41";
        when 1 => d := x"7E";
        when others => d := x"C9";
      end case;
      n0 := rx_cnt;
      send(d, bit_t);
      wait_rx(n0 + 1, 30 * bit_t);
      if hex0 = hex_seg_decode(d(7 downto 4)) and hex1 = hex_seg_decode(d(3 downto 0)) then
        log("7-segment for " & hex(d) & ";" & hex(d) & ";" & hex(d) & ";OK");
      else
        total_errors := total_errors + 1;
        log("7-segment for " & hex(d) & ";" & hex(d) & ";feil segmenter;FEIL");
      end if;
    end loop;

    -- b) LED-pulsens lengde (CFG_LED_TIME_MS)
    if led_en = '1' then
      wait until led_en = '0';
    end if;
    wait for 10 * bit_t;
    t_send := now;
    send(x"55", bit_t);
    wait until led_en = '1' for 30 * bit_t;
    if led_en = '1' then
      lat := now;
      wait until led_en = '0' for 1 sec;
      log("LED ved mottatt tegn;" & integer'image(CFG_LED_TIME_MS) & " ms;" &
          real'image(real((now - lat) / 1 us) / 1000.0) & " ms;" &
          pick(led_en = '0', "OK", "FEIL"));
      if led_en /= '0' then total_errors := total_errors + 1; end if;
    else
      total_errors := total_errors + 1;
      log("LED ved mottatt tegn;tennes;tennes ikke;FEIL");
    end if;
    wait for 10 * bit_t;

    -- c) Knapp med str_sel = 0: ett tegn (CFG_DEFINED_BYTE)
    n0 := rx_cnt;
    str_sel <= '0';
    wait for 1 us;
    btn_in <= '0'; wait for 2 us; btn_in <= '1';
    wait for 40 * bit_t;
    if rx_cnt = n0 + 1 and rx_buf(n0) = CFG_DEFINED_BYTE then
      log("Knapp, str_sel=0;" & hex(CFG_DEFINED_BYTE) & ";" & hex(rx_buf(n0)) & ";OK");
    else
      total_errors := total_errors + 1;
      log("Knapp, str_sel=0;" & hex(CFG_DEFINED_BYTE) & ";" & integer'image(rx_cnt - n0) & " tegn;FEIL");
    end if;

    -- d) Knapp med str_sel = 1: hele strengen
    n0 := rx_cnt;
    str_sel <= '1';
    wait for 1 us;
    btn_in <= '0'; wait for 2 us; btn_in <= '1';
    wait for (CFG_DEFINED_STRING'length + 5) * 12 * bit_t;
    errs := 0;
    for k in 0 to CFG_DEFINED_STRING'length - 1 loop
      if n0 + k >= rx_cnt or rx_buf(n0 + k) /= CFG_DEFINED_STRING(k) then
        errs := errs + 1;
      end if;
    end loop;
    if rx_cnt - n0 /= CFG_DEFINED_STRING'length then errs := errs + 1; end if;
    log("Knapp, str_sel=1;" & integer'image(CFG_DEFINED_STRING'length) & " tegn (Hello UART + LF);" &
        integer'image(rx_cnt - n0) & " tegn, " & integer'image(errs) & " feil;" & pick(errs = 0, "OK", "FEIL"));
    total_errors := total_errors + errs;
    str_sel <= '0';

    log("# TOTALT ANTALL FEIL (forventede tester): " & integer'image(total_errors));
    log("# Simulert tid: " & time'image(now));
    file_close(fout);
    done <= true;
    wait;
  end process p_main;

end architecture tb;
