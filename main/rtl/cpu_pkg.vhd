-- Read this file first: these names are shared by all six CPU modules.
-- VHDL describes hardware. A "word" here is a bundle of 32 wires/bits.
library ieee;
use ieee.std_logic_1164.all;

package cpu_pkg is
  -- Bit 31 is the most significant bit; bit 0 is the least significant.
  subtype word_t is std_logic_vector(31 downto 0);
  subtype reg_index_t is natural range 0 to 31;
  -- Only operations actually used by this small CPU are included.
  type alu_op_t is (ALU_ADD, ALU_SUB);
  type instruction_kind_t is (INS_ADD, INS_SUB, INS_ADDI, INS_LUI, INS_ILLEGAL);
  -- A record groups the decoder's output wires into one readable value.
  type decoded_instruction_t is record
    kind : instruction_kind_t;
    rs1, rs2, rd : reg_index_t; -- Source 1, source 2, destination register numbers.
    immediate : word_t;       -- A constant encoded inside the instruction.
    alu_op : alu_op_t;
  end record;
  -- One instruction visits these four states before the next one begins.
  type cpu_state_t is (FETCH, DECODE, EXECUTE, WRITEBACK);
end package;
