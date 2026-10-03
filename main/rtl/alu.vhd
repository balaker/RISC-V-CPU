-- ALU = arithmetic logic unit. This version only needs addition/subtraction.
-- ADD and ADDI use addition; SUB uses subtraction; LUI bypasses this module.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cpu_pkg.all;

-- Combinational: no clock, storage, or arithmetic overflow trap.
entity alu is
  port (a, b : in word_t; op : in alu_op_t; result : out word_t);
end entity;

architecture rtl of alu is
begin
  process(all)
    variable value : word_t;
  begin
    -- process(all) recalculates whenever an input changes (combinational logic).
    -- numeric_std needs an unsigned cast to treat a bundle of bits as a number.
    -- The 32-bit result wraps around: FFFFFFFF + 1 = 00000000.
    -- These same bit operations also work for two's-complement negative numbers.
    case op is
      when ALU_ADD  => value := std_logic_vector(unsigned(a) + unsigned(b));
      when ALU_SUB  => value := std_logic_vector(unsigned(a) - unsigned(b));
    end case;
    result <= value; -- Every case assigns a result, so no storage is inferred.
  end process;
end architecture;
