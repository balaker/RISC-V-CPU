# Run the VHDL simulator; this script is not CPU hardware.
# -Trace prints completed instructions; -Waveforms saves optional wave files.
param([string]$Ghdl = "", [switch]$Trace, [switch]$Waveforms)
# PowerShell errors stop immediately; native commands need exit-code checks too.
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $Ghdl) {
    if ($env:GHDL) { $Ghdl = $env:GHDL }
    elseif (Test-Path (Join-Path $projectRoot 'tools/ghdl/bin/ghdl.exe')) {
        $Ghdl = Join-Path $projectRoot 'tools/ghdl/bin/ghdl.exe'
    } else { $Ghdl = 'ghdl' }
}
if (-not (Get-Command $Ghdl -ErrorAction SilentlyContinue)) {
    throw 'GHDL was not found. Install it or pass -Ghdl with its executable path. See README.md.'
}
$buildDir = Join-Path $projectRoot 'build'
# Resolve the executable before changing folders (also supports relative paths).
$Ghdl = (Get-Command $Ghdl -ErrorAction Stop).Source
# Build output is disposable and ignored by Git.
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
# Shared types first, then hardware modules, then tests that instantiate them.
$sources = @('rtl/cpu_pkg.vhd', 'rtl/alu.vhd', 'rtl/register_file.vhd',
             'rtl/decoder.vhd', 'rtl/controller.vhd', 'rtl/cpu.vhd',
             'tb/tb_alu.vhd', 'tb/tb_register_file.vhd', 'tb/tb_decoder.vhd', 'tb/tb_cpu.vhd')
Push-Location $projectRoot
try {
    # -a analyzes (compiles); --std=08 selects VHDL-2008.
    foreach ($source in $sources) {
        & $Ghdl -a --std=08 "--workdir=$buildDir" $source
        if ($LASTEXITCODE -ne 0) { throw "Compilation failed: $source" }
    }
    foreach ($test in @('tb_alu', 'tb_register_file', 'tb_decoder', 'tb_cpu')) {
        # -e elaborates (connects the design); -r runs the simulation.
        & $Ghdl -e --std=08 "--workdir=$buildDir" $test
        if ($LASTEXITCODE -ne 0) { throw "Elaboration failed: $test" }
        $options = @('--assert-level=error')
        if ($Waveforms) { $options += "--wave=$buildDir/$test.ghw" }
        if ($Trace -and $test -eq 'tb_cpu') { $options = @('-gTRACE_ENABLE=true') + $options }
        & $Ghdl -r --std=08 "--workdir=$buildDir" $test @options
        if ($LASTEXITCODE -ne 0) { throw "Test failed: $test" }
    }
    # Memory delays must change timing, but never the program's answers.
    foreach ($latency in @(1, 3, 7)) {
        & $Ghdl -r --std=08 "--workdir=$buildDir" tb_cpu "-gWAIT_CYCLES=$latency" --assert-level=error
        if ($LASTEXITCODE -ne 0) { throw "CPU delayed-memory test failed: $latency" }
    }
    & $Ghdl -r --std=08 "--workdir=$buildDir" tb_cpu -gWAIT_CYCLES=3 -gRESTART_MID_FETCH=true --assert-level=error
    if ($LASTEXITCODE -ne 0) { throw 'CPU reset-during-fetch test failed' }
    # Expected failure is only a pass if the CPU reports the specific illegal instruction.
    $illegalLog = & $Ghdl -r --std=08 "--workdir=$buildDir" tb_cpu -gILLEGAL_PROGRAM=true --assert-level=error 2>&1
    $illegalExit = $LASTEXITCODE
    $illegalLog | Set-Content (Join-Path $buildDir 'illegal-instruction.log')
    if ($illegalExit -eq 0 -or ($illegalLog -join "`n") -notmatch 'Unsupported instruction 0xFFFFFFFF at PC 0x00000000') {
        throw 'CPU did not reject the unsupported instruction as expected'
    }
    Write-Host 'PASS: CPU rejects unsupported instructions.'
    Write-Host 'All tests passed. Generated files are in main/build/ (ignored by Git).'
} finally { Pop-Location } # Restore the caller's folder even after an error.
