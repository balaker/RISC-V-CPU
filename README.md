# RISC-V CPU

An educational CPU project by Blake Newell and Diego Garcia.

**Start with [the learning guide](main/README.md).** It explains every source
file, basic VHDL syntax, how an instruction runs, and how to run the tests.

This small, simulation-only CPU supports **ADD, SUB, ADDI, and LUI**. It uses
32-bit registers and takes four clock cycles per instruction, plus memory waits.
It is a working arithmetic teaching subset, **not a complete RV32I processor**.
Loads, stores, branches, jumps, operating systems, and FPGA setup are not included.

```text
main/
  rtl/       6 VHDL files describing CPU hardware
  tb/        4 VHDL files that simulate and check it
  scripts/   1 PowerShell script to run the checks
  README.md  The learning guide
```

The simplified project has 14 source/documentation files. Simulator libraries
are external tools, not source you need to learn or upload. Generated results
go in `main/build/`, which Git ignores.

With GHDL installed and on PATH, run from this folder:

```powershell
powershell -ExecutionPolicy Bypass -File .\main\scripts\test.ps1
```

Add `-Trace` to see each instruction execute, or `-Ghdl 'C:\path\to\ghdl.exe'`
to select an installation. Waveform files are only generated with `-Waveforms`.

Verified with GHDL 6.0.0: component tests, the 16-instruction program with 0/1/3/7
memory wait cycles, restart during a stalled fetch, and unsupported-instruction
rejection. See the learning guide for what these checks cover and their limits.
