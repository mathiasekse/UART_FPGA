library ieee;
use ieee.std_logic_1164.all;

package uart_parity_pkg is
  -- Paritetsbit for en databyte
  -- Modus 1 = odde paritet
  -- Modus 2 = jevn paritet
  function calc_parity(data : std_logic_vector; mode : natural) return std_logic;

end package uart_parity_pkg;


package body uart_parity_pkg is

  function calc_parity(data : std_logic_vector; mode : natural) return std_logic is
    variable parity : std_logic := '0';
  begin
    for i in data'range loop
      parity := parity xor data(i);
    end loop;

    if mode = 1 then
      parity := not parity;
    end if;

    return parity;
  end function calc_parity;

end package body uart_parity_pkg;
