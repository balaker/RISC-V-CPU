-- Testbench = a simulation that drives inputs and checks the actual hardware.
-- This tests both supported ALU operations, including 32-bit wraparound.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.cpu_pkg.all;

entity tb_alu is end entity;
architecture test of tb_alu is
  signal a, b, result : word_t := (others => '0');
  signal op : alu_op_t := ALU_ADD;
begin
  dut : entity work.alu port map (a => a, b => b, op => op, result => result);
  process
    variable checks : natural := 0;
    procedure check(operation : alu_op_t; left_value, right_value, expected : word_t) is
    begin
      a <= left_value; b <= right_value; op <= operation;
      wait for 1 ns; -- Let the combinational circuit settle before inspecting it.
      assert result = expected
        report alu_op_t'image(operation) & ": expected " & to_hstring(expected) &
               ", got " & to_hstring(result) severity failure;
      checks := checks + 1;
    end procedure;
  begin
    -- x"..." is hexadecimal: eight hex digits represent one 32-bit word.
    -- Each expected result is written explicitly, independently of the ALU.
    check(ALU_ADD, x"00000003", x"00000004", x"00000007");
    check(ALU_ADD, x"FFFFFFFF", x"00000001", x"00000000");
    check(ALU_ADD, x"7FFFFFFF", x"00000001", x"80000000");
    check(ALU_SUB, x"00000000", x"00000001", x"FFFFFFFF");
    check(ALU_SUB, x"80000000", x"00000001", x"7FFFFFFF");
    check(ALU_SUB, x"12345678", x"12345678", x"00000000");
    check(ALU_ADD, x"FFFFFFFF", x"FFFFFFFF", x"FFFFFFFE"); -- -1 + -1 = -2.
    check(ALU_SUB, x"80000000", x"FFFFFFFF", x"80000001"); -- Subtract -1.
    check(ALU_ADD, x"80000000", x"80000000", x"00000000"); -- Carry discarded.
    check(ALU_SUB, x"00000007", x"00000003", x"00000004");
    report "PASS: ALU " & natural'image(checks) & " checks" severity note;
    finish; -- End the simulation successfully; assertions above fail on errors.
  end process;
end architecture;
