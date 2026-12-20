library ieee;
use ieee.std_logic_1164.all;
use work.uart_config_pkg.all;

entity uart_fifo is
  generic(
    DATA_WIDTH : natural := CFG_DATA_WIDTH;
    DEPTH      : natural := 16
  );
  port(
    clk, rst_n  : in  std_logic;

    -- Skriv. Er FIFO full, kastes ny data
    push_i      : in  std_logic;
    push_data_i : in  std_logic_vector(DATA_WIDTH - 1 downto 0);

    -- Les. data_o er eldste data, og pop_i fjerner den
    pop_i       : in  std_logic;
    data_o      : out std_logic_vector(DATA_WIDTH - 1 downto 0);

    empty_o     : out std_logic;
    full_o      : out std_logic
  );
end entity uart_fifo;


architecture rtl of uart_fifo is

  -------------------------
  -- SIGNAL DECLARATIONS --
  -------------------------
  type fifo_type is array (0 to DEPTH - 1) of std_logic_vector(DATA_WIDTH - 1 downto 0);
  signal mem   : fifo_type := (others => (others => '0'));
  signal wr_ptr : natural range 0 to DEPTH - 1;
  signal rd_ptr : natural range 0 to DEPTH - 1;
  signal count  : natural range 0 to DEPTH;

begin

  data_o  <= mem(rd_ptr);
  empty_o <= '1' when count = 0     else '0';
  full_o  <= '1' when count = DEPTH else '0';

  ---------------
  -- PROCESSES --
  ---------------
  p_fifo : process(rst_n, clk)
    variable push_ok : boolean;
    variable pop_ok  : boolean;
  begin
    if rst_n = '0' then
      wr_ptr <= 0;
      rd_ptr <= 0;
      count  <= 0;
    elsif rising_edge(clk) then
      push_ok := push_i = '1' and count < DEPTH;
      pop_ok  := pop_i = '1' and count > 0;

      if push_ok then
        mem(wr_ptr) <= push_data_i;
        if wr_ptr = DEPTH - 1 then
          wr_ptr <= 0;
        else
          wr_ptr <= wr_ptr + 1;
        end if;
      end if;

      if pop_ok then
        if rd_ptr = DEPTH - 1 then
          rd_ptr <= 0;
        else
          rd_ptr <= rd_ptr + 1;
        end if;
      end if;

      if push_ok and not pop_ok then
        count <= count + 1;
      elsif pop_ok and not push_ok then
        count <= count - 1;
      end if;
    end if;
  end process p_fifo;

end architecture rtl;