-- A complete simulated system: CPU + tiny instruction memory + result checker.
-- Each machine word below has its readable assembly and answer beside it.
-- Tests stop after the final result; there is no made-up HALT instruction.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;
use work.cpu_pkg.all;

entity tb_cpu is
  -- Generics are test settings supplied by scripts/test.ps1, not CPU features.
  -- WAIT_CYCLES delays memory; RESTART_MID_FETCH tests reset during that delay.
  generic (WAIT_CYCLES : natural := 0; RESTART_MID_FETCH : boolean := false;
           ILLEGAL_PROGRAM : boolean := false; TRACE_ENABLE : boolean := false);
end entity;

architecture test of tb_cpu is
  type word_array_t is array(natural range <>) of word_t;
  type index_array_t is array(natural range <>) of reg_index_t;
  -- Each entry is one 32-bit instruction, at byte address index * 4.
  constant program : word_array_t(0 to 15) := (
    x"00700093", --  0: addi x1, x0, 7       -> 7
    x"00500113", --  4: addi x2, x0, 5       -> 5
    x"002081B3", --  8: add  x3, x1, x2      -> 12
    x"40118233", -- 12: sub  x4, x3, x1      -> 5
    x"FFF00293", -- 16: addi x5, x0, -1      -> FFFFFFFF
    x"00128313", -- 20: addi x6, x5, 1       -> 0
    x"123453B7", -- 24: lui  x7, 0x12345     -> 12345000
    x"67838393", -- 28: addi x7, x7, 0x678   -> 12345678
    x"06300013", -- 32: addi x0, x0, 99      -> discarded
    x"00300433", -- 36: add  x8, x0, x3      -> 12 (x0 remains zero)
    x"80000493", -- 40: addi x9, x0, -2048   -> FFFFF800
    x"7FF00513", -- 44: addi x10, x0, 2047   -> 000007FF
    x"409505B3", -- 48: sub  x11, x10, x9    -> 4095
    x"00528633", -- 52: add  x12, x5, x5     -> -2
    x"800006B7", -- 56: lui  x13, 0x80000    -> 80000000
    x"40568733"  -- 60: sub  x14, x13, x5    -> 80000001
  );
  -- Independent expected answers. For x0 we check the calculation AND no write.
  constant expected : word_array_t(0 to 15) := (
    x"00000007", x"00000005", x"0000000C", x"00000005",
    x"FFFFFFFF", x"00000000", x"12345000", x"12345678",
    x"00000063", x"0000000C", x"FFFFF800", x"000007FF",
    x"00000FFF", x"FFFFFFFE", x"80000000", x"80000001");
  constant destinations : index_array_t(0 to 15) := (1,2,3,4,5,6,7,7,0,8,9,10,11,12,13,14);
  signal clk : std_logic := '0';
  signal reset : std_logic := '1';
  signal valid, ready, retired, write_enable : std_logic;
  signal address, data, retired_pc, retired_instruction, retired_data : word_t;
  signal retired_rd : reg_index_t;
  signal memory_wait : natural := 0;
  signal accepted_count : natural := 0; -- Number of successful memory transfers.
begin
  clk <= not clk after 5 ns;
  -- Named connections make it possible to follow each wire back to cpu.vhd.
  dut : entity work.cpu port map (
    clk => clk, reset => reset,
    instruction_valid => valid, instruction_address => address,
    instruction_ready => ready, instruction_data => data,
    retire_valid => retired, retire_pc => retired_pc,
    retire_instruction => retired_instruction, retire_write_enable => write_enable,
    retire_rd => retired_rd, retire_data => retired_data);

  -- Tiny instruction ROM; interface itself is suitable for larger simulated RAM.
  process(all)
  begin
    ready <= '0'; data <= (others => '0');
    if reset = '0' and valid = '1' then
      if ILLEGAL_PROGRAM then
        data <= x"FFFFFFFF";
      elsif unsigned(address) < to_unsigned(program'length * 4, 32) then
        -- Dropping two low bits divides a byte address by four to index words.
        data <= program(to_integer(unsigned(address(31 downto 2))));
      end if;
      if memory_wait >= WAIT_CYCLES then ready <= '1'; end if;
    end if;
  end process;

  -- Memory latency and request stability checks.
  process(clk)
    variable waiting : boolean := false;
    variable held_address : word_t := (others => '0');
  begin
    if rising_edge(clk) then
      if reset = '1' then
        memory_wait <= 0; waiting := false; accepted_count <= 0;
      else
        if waiting then
          assert valid = '1' and address = held_address
            report "Instruction request changed while waiting for memory" severity failure;
        end if;
        waiting := valid = '1' and ready = '0';
        held_address := address;
        if valid = '1' then
          assert address(1 downto 0) = "00" report "Unaligned fetch" severity failure;
          assert ILLEGAL_PROGRAM or unsigned(address) < to_unsigned(program'length * 4, 32)
            report "Program fetched out-of-range instruction" severity failure;
          if ready = '1' then
            memory_wait <= 0; accepted_count <= accepted_count + 1;
          else
            memory_wait <= memory_wait + 1;
          end if;
        else
          memory_wait <= 0;
        end if;
      end if;
    end if;
  end process;

  process
  begin
    -- Change reset on falling edges, away from the CPU's rising-edge work.
    wait until falling_edge(clk); wait until falling_edge(clk);
    reset <= '0';
    if RESTART_MID_FETCH then
      -- Restart while the second instruction's memory request is stalled.
      wait until falling_edge(clk) and valid = '1' and address = x"00000004";
      reset <= '1';
      wait until falling_edge(clk); reset <= '0';
    end if;
    wait;
  end process;

  process
    variable n : natural := 0;
  begin
    loop
      -- Observe half a cycle after the CPU writes, so all signals have settled.
      wait until falling_edge(clk);
      if reset = '1' then
        n := 0;
        assert valid = '0' report "Fetch active during reset" severity failure;
      elsif retired = '1' then
        assert not ILLEGAL_PROGRAM report "Illegal instruction retired" severity failure;
        assert n < program'length report "Too many instructions retired" severity failure;
        assert retired_pc = std_logic_vector(to_unsigned(n*4,32))
          report "Retirement PC mismatch" severity failure;
        assert retired_instruction = program(n) and retired_rd = destinations(n)
          report "Retirement instruction/destination mismatch" severity failure;
        assert retired_data = expected(n)
          report "Wrong result at PC " & integer'image(n*4) & ": expected " &
                 to_hstring(expected(n)) & ", got " & to_hstring(retired_data) severity failure;
        assert (write_enable = '1') = (destinations(n) /= 0)
          report "Incorrect register write event (including x0)" severity failure;
        assert accepted_count = n+1
          report "Fetch and retirement counts differ" severity failure;
        if TRACE_ENABLE then
          report "TRACE pc=" & to_hstring(retired_pc) & " instruction=" &
            to_hstring(retired_instruction) & " rd=" & integer'image(retired_rd) &
            " data=" & to_hstring(retired_data) severity note;
        end if;
        n := n+1;
        if n = program'length then
          report "PASS: CPU executed 16 instructions; memory wait=" &
                 natural'image(WAIT_CYCLES) & "; reset restart=" &
                 boolean'image(RESTART_MID_FETCH) severity note;
          finish;
        end if;
      end if;
    end loop;
  end process;

  process
  begin
    -- A broken controller must fail instead of leaving the test running forever.
    wait for 20 us;
    assert false report "CPU test timed out" severity failure;
    wait;
  end process;
end architecture;
