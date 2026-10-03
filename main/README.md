# Learn this CPU

This project turns arithmetic instructions into register values. Its scope is
deliberately small: **ADD, SUB, ADDI, LUI**. All four run through a VHDL datapath
with simulated instruction memory and self-checking tests. It cannot run general
compiled RISC-V programs yet: those need more instructions, data memory, and
control flow. Unsupported instructions stop the simulation.

## Why these file types exist

| File type | Purpose | What to learn |
| --- | --- | --- |
| `.vhd` | VHDL describes the CPU circuits and the simulations testing them. | This is the core of the project. |
| `.ps1` | PowerShell starts the simulator and checks its results. | How to run the one script. |
| `.md` | Markdown is plain-text documentation like this page. | Read it; it is not executable code. |
| `.gitignore` | Keeps generated files and tools out of commits. | No CPU logic lives here. |

Assembly is the readable spelling of an instruction, such as `add x3, x1, x2`.
It appears as comments beside the machine words in `tb/tb_cpu.vhd`. There is no
separate assembler, C/C++ dependency, or Python model to learn for this version.

## Read the hardware in this order

| File | Its job |
| --- | --- |
| [rtl/cpu_pkg.vhd](rtl/cpu_pkg.vhd) | Define shared words, register numbers, instruction fields, and states. |
| [rtl/alu.vhd](rtl/alu.vhd) | Add or subtract two 32-bit numbers. |
| [rtl/register_file.vhd](rtl/register_file.vhd) | Store x1 through x31; always return zero for x0. |
| [rtl/decoder.vhd](rtl/decoder.vhd) | Read instruction bits to select registers, constants, and an operation. |
| [rtl/controller.vhd](rtl/controller.vhd) | Sequence FETCH, DECODE, EXECUTE, WRITEBACK. |
| [rtl/cpu.vhd](rtl/cpu.vhd) | Connect the parts and save intermediate results. |

Separate modules let you understand and test one circuit at a time. `rtl` means
register-transfer level: hardware described by stored values and the operations
between them. `tb` means testbench: a simulated environment that provides inputs
and checks outputs. The testbench is not part of the CPU hardware.

## A few VHDL ideas

- `entity` lists external connections (ports); `architecture` describes internals.
- `signal` represents a connection or stored hardware value. `<=` schedules a
  signal update. `:=` updates a process-local variable immediately.
- `process(all)` describes logic that recalculates when an input changes.
- `if rising_edge(clk)` describes storage updated on the clock's 0-to-1 edge.
  All clocked processes see the old values on that edge, then writes settle.
- `std_logic` is one digital signal; `std_logic_vector(31 downto 0)` is 32 bits.
- `unsigned(...)` and `signed(...)` tell arithmetic how to interpret the same bits.
  Signed negative numbers use two's complement.
- `x"FFFFFFFF"` is hexadecimal: unsigned 4,294,967,295 or signed -1 in 32 bits.
- `--` starts a comment. `assert` reports a failed assumption or test.

Addition/subtraction retain only 32 bits: `FFFFFFFF + 1 = 00000000`. There is no
overflow exception. Instruction encodings and arithmetic rules follow the
[official RV32I specification](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html),
but this CPU implements only the four instructions below.

## The four instructions

`rd` means destination register; `rs1` and `rs2` are source registers.

| Instruction | Meaning | Example |
| --- | --- | --- |
| `ADD rd, rs1, rs2` | Add two register values. | `add x3, x1, x2` writes x1 + x2 to x3. |
| `SUB rd, rs1, rs2` | Subtract the second value from the first. | `sub x4, x3, x1` writes x3 - x1 to x4. |
| `ADDI rd, rs1, constant` | Add a signed constant from -2048 to 2047. | `addi x1, x0, 7` puts 7 in x1. |
| `LUI rd, constant` | Put a 20-bit constant in the high bits; zero the low 12 bits. | `lui x7, 0x12345` puts 0x12345000 in x7. |

x0 is permanently zero. An instruction targeting x0 still executes, but its
write is discarded. Register numbers identify storage locations; they are not
the values inside those locations.

## Follow one instruction

Suppose x1 = 7, x2 = 5, and PC = 8. PC is the program counter, a byte address.
The memory word at address 8 is `002081B3`, which encodes `add x3, x1, x2`.

| State | Work performed on its rising clock edge |
| --- | --- |
| FETCH | Save the instruction and address when memory is ready; otherwise wait. |
| DECODE | Recognize ADD and capture x1 = 7 and x2 = 5. |
| EXECUTE | Save the ALU result, 12. |
| WRITEBACK | Write 12 to x3, advance PC to 12, and report completion. |

Every instruction occupies four bytes, so PC advances by four. The next
instruction begins after the previous writeback. No pipeline or forwarding logic
is needed. Reset spans a rising edge and returns to PC = 0, FETCH, and zeroed
registers.

```text
memory -> decoder -> register file -> ALU -> result register -> register file
             |                                  ^
             +----------- LUI constant ---------+

controller: FETCH -> DECODE -> EXECUTE -> WRITEBACK -> FETCH
```

The CPU raises `instruction_valid` to request a word. Memory supplies the word
and raises `instruction_ready`. A transfer happens on a rising edge with both
high. The address stays stable until transfer; reset cancels a waiting request.
The small read-only instruction memory (ROM) is in the testbench, outside the CPU.

`retire_valid` means an instruction has finished. The other `retire_*` outputs
show its PC, encoding, destination, calculated result, and whether a register was
written. These debugging outputs are meaningful when `retire_valid` is high.
Tests inspect them on falling edges after the CPU updates have settled.

## Run on Windows

1. Get a standalone Windows build from the
   [official GHDL releases](https://github.com/ghdl/ghdl/releases).
   Extract the whole distribution outside this project, for example to
   `C:\Tools\ghdl`. Keep its accompanying DLLs and libraries.
2. Open PowerShell in the repository root (the folder containing `main`).
3. Run this command with your actual executable path:

```powershell
powershell -ExecutionPolicy Bypass -File .\main\scripts\test.ps1 -Ghdl 'C:\Tools\ghdl\bin\ghdl.exe'
```

Omit `-Ghdl` if it is on PATH, or set the `GHDL` environment variable. The script
works from any directory when given its appropriate path. `Bypass` applies only
to that PowerShell process, not your permanent execution policy.

Add `-Trace` to print each completed instruction. Add `-Waveforms` to save `.ghw`
files for optional viewing in GTKWave. Default output is a simulator work file
and expected-failure log in `main/build/`, both ignored by Git. The
[GHDL command reference](https://ghdl.github.io/ghdl/using/InvokingGHDL.html)
explains `-a` (analyze), `-e` (elaborate), and `-r` (run) in the script.

## What the tests check

| Test | Coverage |
| --- | --- |
| `tb_alu.vhd` | Ten addition/subtraction cases, including negatives and wraparound. |
| `tb_register_file.vhd` | All registers, both read ports, x0, disabled writes, write timing, and reset priority. |
| `tb_decoder.vhd` | Four supported instructions, constant boundaries, and unsupported encodings. |
| `tb_cpu.vhd` | Every completed PC, encoding, destination, result, and write-enable in a 16-instruction program. |

The runner repeats the program with 0, 1, 3, and 7 memory wait cycles, restarts
during a delayed fetch, and checks that an unsupported instruction fails with
the exact expected diagnostic. A timeout catches a stalled CPU.

These checks passed with GHDL 6.0.0 after simplification. They do not prove every
possible program or hardware timing. No physical FPGA measurements are claimed.

## Try it yourself

Find `00700093` in `tb/tb_cpu.vhd`: it means `addi x1, x0, 7`. Follow x1 into
the third instruction, which adds x1 and x2. Predict the result, run with
`-Trace`, and compare. The `expected` array is a list of independently written
answers; changing one answer deliberately should make the test fail.

Once you can explain all four states, useful next features are loads/stores and
branches/jumps. Add one feature and its tests at a time. A complete RV32I CPU is
a larger follow-up, not something this simplified version claims to implement.
