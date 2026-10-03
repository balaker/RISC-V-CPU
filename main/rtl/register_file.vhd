-- The CPU's working storage: x1..x31 hold 32-bit values; x0 is always zero.
-- Two independent read ports let ADD/SUB read two operands at once.
library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;

entity register_file is
  port (
    clk, reset, write_enable : in std_logic;
    read_addr_a, read_addr_b, write_addr : in reg_index_t;
    write_data : in word_t;
    read_data_a, read_data_b : out word_t
  );
end entity;

architecture rtl of register_file is
  -- x0 needs no storage: we generate zero on reads and ignore writes to it.
  type register_array_t is array (1 to 31) of word_t;
  signal registers : register_array_t := (others => (others => '0'));
begin
  -- Reset is synchronous and has priority over a write. x0 is always zero.
  process(clk)
  begin
    if rising_edge(clk) then
      if reset = '1' then
        registers <= (others => (others => '0'));
      elsif write_enable = '1' and write_addr /= 0 then
        registers(write_addr) <= write_data;
      end if;
    end if;
  end process;

  -- Asynchronous reads: changing an address immediately selects that register.
  -- There is no bypass: a pending write becomes visible only after its clock edge.
  process(all)
  begin
    read_data_a <= (others => '0');
    read_data_b <= (others => '0');
    if read_addr_a /= 0 then read_data_a <= registers(read_addr_a); end if;
    if read_addr_b /= 0 then read_data_b <= registers(read_addr_b); end if;
  end process;
end architecture;
