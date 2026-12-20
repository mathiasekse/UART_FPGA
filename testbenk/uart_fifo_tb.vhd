-- Testbenk for uart_fifo (DEPTH = 16): rekkefølge, full/tom, overflyt og
-- samtidig skriv og les.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity uart_fifo_tb is
  generic(RESULT_FILE : string := "sim_fifo.txt");
end entity uart_fifo_tb;

architecture tb of uart_fifo_tb is
  constant CLK_PERIOD : time := 20 ns;
  signal clk    : std_logic := '0';
  signal rst_n  : std_logic := '0';
  signal push   : std_logic := '0';
  signal pdata  : std_logic_vector(7 downto 0) := (others => '0');
  signal pop    : std_logic := '0';
  signal dout   : std_logic_vector(7 downto 0);
  signal empty  : std_logic;
  signal full   : std_logic;
  signal done   : boolean := false;
begin
  clk <= not clk after CLK_PERIOD / 2 when not done;

  i_fifo : entity work.uart_fifo
    generic map(DATA_WIDTH => 8, DEPTH => 16)
    port map(clk => clk, rst_n => rst_n, push_i => push, push_data_i => pdata,
             pop_i => pop, data_o => dout, empty_o => empty, full_o => full);

  p_main : process
    file fout : text;
    variable l : line;
    variable errs : natural := 0;
    procedure check(c : boolean; name : string) is
      variable ll : line;
    begin
      if c then write(ll, name & ";OK"); else write(ll, name & ";FEIL"); errs := errs + 1; end if;
      writeline(fout, ll);
    end procedure;
    variable ok : boolean;
  begin
    file_open(fout, RESULT_FILE, write_mode);
    wait for 100 ns; rst_n <= '1';
    wait until rising_edge(clk);
    check(empty = '1' and full = '0', "Tom etter reset");

    -- Skriv 17 byte (0..16). Den siste skal kastes fordi FIFO-en er full.
    for i in 0 to 16 loop
      push <= '1'; pdata <= std_logic_vector(to_unsigned(i, 8));
      wait until rising_edge(clk);
    end loop;
    push <= '0';
    wait until rising_edge(clk);
    check(full = '1' and empty = '0', "Full etter 16 skriv");

    -- Les ut 16 byte, sjekk rekkefølgen
    ok := true;
    for i in 0 to 15 loop
      wait until falling_edge(clk);
      if dout /= std_logic_vector(to_unsigned(i, 8)) then ok := false; end if;
      pop <= '1'; wait until rising_edge(clk); pop <= '0';
    end loop;
    pop <= '0'; wait until rising_edge(clk);
    check(ok, "Riktig rekkefolge 0..15 (FIFO)");
    check(empty = '1', "Tom etter 16 les, byte 16 ble forkastet ved overflyt");

    -- Les fra tom FIFO skal ikke endre noe
    pop <= '1'; wait until rising_edge(clk); pop <= '0'; wait until rising_edge(clk);
    check(empty = '1' and full = '0', "Les fra tom FIFO ignoreres");

    -- Samtidig skriv og les med 1 byte i bufferen: antallet skal være uendret
    push <= '1'; pdata <= x"AA"; wait until rising_edge(clk); push <= '0';
    wait until rising_edge(clk);
    push <= '1'; pdata <= x"BB"; pop <= '1'; wait until rising_edge(clk);
    push <= '0'; pop <= '0'; wait until rising_edge(clk);
    check(dout = x"BB" and empty = '0', "Samtidig skriv og les");
    pop <= '1'; wait until rising_edge(clk); pop <= '0'; wait until rising_edge(clk);
    check(empty = '1', "Tom igjen");

    -- Pekerne går rundt: skriv og les 40 byte én og én
    ok := true;
    for i in 0 to 39 loop
      push <= '1'; pdata <= std_logic_vector(to_unsigned(100 + i, 8)); wait until rising_edge(clk); push <= '0';
      wait until rising_edge(clk);
      if dout /= std_logic_vector(to_unsigned(100 + i, 8)) then ok := false; end if;
      pop <= '1'; wait until rising_edge(clk); pop <= '0';
    end loop;
    check(ok, "Pekerne gar rundt (40 byte)");

    write(l, string'("# TOTALT ANTALL FEIL: ") & integer'image(errs)); writeline(fout, l);
    file_close(fout);
    report "FIFO-test ferdig, feil = " & integer'image(errs);
    done <= true;
    wait;
  end process;
end architecture tb;
