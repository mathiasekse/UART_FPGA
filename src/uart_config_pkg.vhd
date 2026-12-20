library ieee;
use ieee.std_logic_1164.all;

package uart_config_pkg is

  ------------------------
  -- KLOKKE OG BAUDRATE --
  ------------------------
  constant CFG_CLK_FREQ  : natural := 50_000_000;  -- Systemklokke
  constant CFG_BAUDRATE  : natural := 115_200;     -- Default baudrate

  ---------------------
  -- RAMMEFORMAT     --
  ---------------------
  constant CFG_DATA_WIDTH      : natural   := 8;    -- antall databit
  constant CFG_PARITY_MODE     : natural   := 0;    -- 0 = ingen, 1 = odde, 2 = like
  constant CFG_SHIFT_DIRECTION : character := 'R';  -- 'R' = minst signifikante bit først

  ---------------------
  -- KONTROLLMODUL   --
  ---------------------
  constant CFG_LED_TIME_MS  : natural := 100;       -- hvor lenge LED lyser etter mottatt tegn
  -- Tegnet som sendes ved knappetrykk. Må ha like mange bit som CFG_DATA_WIDTH.
  constant CFG_DEFINED_BYTE : std_logic_vector(CFG_DATA_WIDTH - 1 downto 0) := "01000001";  -- "A"

  -- Strengen som sendes ved knappetrykk når str_sel er '1' (brytere). Minst 8 tegn.
  
  -- Hvert tegn er én byte (hex), her "Hello UART" og linjeskift.
  type byte_array is array (natural range <>) of std_logic_vector(CFG_DATA_WIDTH - 1 downto 0);
    constant CFG_DEFINED_STRING : byte_array := (
      x"48", x"65", x"6C", x"6C", x"6F", -- H e l l o
      x"20",                             -- (mellomrom)
      x"55", x"41", x"52", x"54",        -- U A R T
      x"0A"                              -- linjeskift
    );
end package uart_config_pkg;
