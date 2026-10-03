-- Verify storage separately from instruction execution so failures are easy to find.
-- Test every register, both read ports, x0, reset, and exactly when writes appear.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.cpu_pkg.all;

entity tb_register_file is end entity;
architecture test of tb_register_file is
  signal clk : std_logic := '0';
  signal reset, write_enable : std_logic := '0';
  signal read_addr_a, read_addr_b, write_addr : reg_index_t := 0;
  signal write_data, read_data_a, read_data_b : word_t := (others => '0');
begin
  clk <= not clk after 5 ns; -- A 10 ns simulated clock period (not measured speed).
  dut : entity work.register_file port map (
    clk, reset, write_enable, read_addr_a, read_addr_b, write_addr,
    write_data, read_data_a, read_data_b);
  process
    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns; -- Clocked signal updates settle AFTER the edge, not during it.
    end procedure;
  begin
    reset <= '1'; tick; reset <= '0'; -- Reset must span a rising clock edge.
    for i in 0 to 31 loop
      read_addr_a <= i; read_addr_b <= 31-i; wait for 1 ns;
      assert read_data_a = x"00000000" and read_data_b = x"00000000"
        report "Reset did not clear both read ports" severity failure;
    end loop;
    -- Write every register, including a deliberately ignored write to x0.
    write_enable <= '1';
    for i in 0 to 31 loop
      write_addr <= i;
      write_data <= std_logic_vector(to_unsigned(100+i, 32));
      tick;
    end loop;
    write_enable <= '0';
    for i in 1 to 31 loop
      read_addr_a <= i; read_addr_b <= 32-i; wait for 1 ns;
      assert read_data_a = std_logic_vector(to_unsigned(100+i, 32))
        report "Read port A failed for register " & integer'image(i) severity failure;
      assert read_data_b = std_logic_vector(to_unsigned(132-i, 32))
        report "Read port B failed for register " & integer'image(32-i) severity failure;
    end loop;
    read_addr_a <= 0; read_addr_b <= 0; wait for 1 ns;
    assert read_data_a = x"00000000" and read_data_b = x"00000000"
      report "x0 accepted a write" severity failure;
    -- Disabled writes must leave data unchanged.
    write_addr <= 5; write_data <= x"DEADBEEF"; tick;
    read_addr_a <= 5; wait for 1 ns;
    assert read_data_a = x"00000069" report "Disabled write changed x5" severity failure;
    -- Set up a write on the falling edge to inspect behavior before/after commit.
    wait until falling_edge(clk);
    write_enable <= '1'; write_data <= x"12345678"; read_addr_b <= 5;
    wait for 1 ns;
    assert read_data_a = x"00000069" and read_data_b = x"00000069"
      report "Register write occurred before rising edge" severity failure;
    tick;
    assert read_data_a = x"12345678" and read_data_b = x"12345678"
      report "Read ports did not reflect committed write" severity failure;
    -- Reset must win over simultaneous write.
    reset <= '1'; tick; reset <= '0'; write_enable <= '0';
    for i in 0 to 31 loop
      read_addr_a <= i; read_addr_b <= 31-i; wait for 1 ns;
      assert read_data_a = x"00000000" and read_data_b = x"00000000"
        report "Reset priority or register clearing failed" severity failure;
    end loop;
    report "PASS: register file reset, all registers, both ports, x0, write timing" severity note;
    finish;
  end process;
end architecture;
