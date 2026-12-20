library ieee;
use ieee.std_logic_1164.all;

entity uart_baud_clk_generator is
  generic(
    NUMBER_OF_CLOCKS : integer;
    CLK_FREQ         : integer
  );
  port(
    clk      : in  std_logic;
    rst_n    : in  std_logic;
    rate_i   : in  positive;
    start    : in  std_logic;
    baud_clk : out std_logic;
    ready    : out std_logic
  );
end entity uart_baud_clk_generator;



architecture rtl of uart_baud_clk_generator is
  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------
  signal rate               : positive;
  signal tick_accumulator   : natural range 0 to CLK_FREQ;
  signal clocks_left        : natural range 0 to NUMBER_OF_CLOCKS;
  signal baud_clk_int       : std_logic;

begin

  baud_clk <= baud_clk_int;

  ---------------
  -- PROCESSES --
  ---------------
  p_bit_period : process(rst_n, clk)
  begin
    if rst_n = '0' then
      baud_clk_int <= '0';
      tick_accumulator    <= 0;
    elsif rising_edge(clk) then
      if start = '1' then
        baud_clk_int     <= '0';
        tick_accumulator <= 0;
      elsif clocks_left > 0 then
        -- Legger til rate hver klokkeperiode, og gir en puls hver gang summen
        -- passerer CLK_FREQ. Gir riktig gjennomsnittlig frekvens for alle rater.
        if tick_accumulator + rate >= CLK_FREQ then
          baud_clk_int <= '1';
          tick_accumulator    <= tick_accumulator + rate - CLK_FREQ;
        else
          baud_clk_int <= '0';
          tick_accumulator    <= tick_accumulator + rate;
        end if;
      else
        baud_clk_int <= '0';
        tick_accumulator    <= 0;
      end if;
    end if;
  end process;



  p_period : process(rst_n, clk)
  begin
    if rst_n = '0' then
      rate <= 1;
    elsif rising_edge(clk) then
      if start = '1' then
        rate <= rate_i;
      end if;
    end if;
  end process;



  p_baud_clk_gate : process(rst_n, clk)
  begin
    if rst_n = '0' then
      clocks_left <= 0;
    elsif rising_edge(clk) then
      if start = '1' then
        clocks_left <= NUMBER_OF_CLOCKS;
      elsif baud_clk_int = '1' then
        clocks_left <= clocks_left - 1;
      end if;
    end if;
  end process;



  p_ready : process(rst_n, clk)
  begin
    if rst_n = '0' then
      ready <= '0';
    elsif rising_edge(clk) then
      if start = '1' then
        ready <= '0';
      elsif clocks_left = 0 then
        ready <= '1';
      end if;
    end if;
  end process;

end architecture rtl;
