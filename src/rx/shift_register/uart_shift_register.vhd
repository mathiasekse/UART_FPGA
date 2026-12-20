library ieee;
use ieee.std_logic_1164.all;

entity uart_shift_register is
  generic(
    DATA_WIDTH      : integer;
    SHIFT_DIRECTION : character -- 'L' generates a shift to the left. 'R' generates shift to the right
  );
  port(
    clk      : in  std_logic;
    rst_n    : in  std_logic;

    shift_en : in  std_logic;
    din      : in  std_logic;
    dout     : out std_logic_vector(DATA_WIDTH - 1 downto 0)
  );
end entity uart_shift_register;



architecture rtl of uart_shift_register is
  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------
  signal sr : std_logic_vector(DATA_WIDTH - 1 downto 0);

begin
  ----------------
  -- CONCURRENT --
  ----------------
  dout <= sr;


  ---------------
  -- PROCESSES --
  ---------------
  g_shift_right : if SHIFT_DIRECTION = 'R' generate
  -- Shift SR to the right (when the serial data is transmitted LSB first)
    p_shift : process(rst_n, clk)
    begin
      if rst_n = '0' then
        sr <= (others => '0');

      elsif rising_edge(clk) then
        if shift_en = '1' then
            sr <= din & sr(sr'left downto 1);
        end if;

      end if;
    end process p_shift;
  end generate;


  g_shift_left : if SHIFT_DIRECTION = 'L' generate
  -- Shift SR to the left (when the serial data is transmitted MSB first)
    p_shift : process(rst_n, clk)
    begin
      if rst_n = '0' then
        sr <= (others => '0');

      elsif rising_edge(clk) then
        if shift_en = '1' then
          sr <= sr(sr'left - 1 downto 0) & din;
        end if;

      end if;
    end process p_shift;
  end generate;

end architecture rtl;
