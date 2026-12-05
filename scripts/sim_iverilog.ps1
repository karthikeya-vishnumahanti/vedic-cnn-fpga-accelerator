<#
.SYNOPSIS
    Run RTL testbenches using Icarus Verilog (iverilog + vvp).
.EXAMPLE
    .\scripts\sim_iverilog.ps1 -Target cnn_axi
    .\scripts\sim_iverilog.ps1 -Target all
#>
param(
    [ValidateSet("all", "vedic_32", "mac8", "conv1", "conv1_pool", "conv2", "conv2_pool", "fc", "argmax", "cnn_top", "cnn_axi")]
    [string]$Target = "cnn_axi"
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$BuildDir = Join-Path $Root "sim_build"
New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

# Stage .mem files into sim_build so Verilog $readmemh resolves cleanly
Get-ChildItem -Path (Join-Path $Root "weights") -Filter "*.mem" -Recurse | ForEach-Object {
    Copy-Item $_.FullName -Destination $BuildDir -Force
}

function Invoke-Sim([string]$Name, [string[]]$Sources) {
    Write-Host "=== Running $Name ===" -ForegroundColor Cyan
    $VvpOut = Join-Path $BuildDir "$Name.vvp"
    & iverilog -g2012 -o $VvpOut @Sources
    if ($LASTEXITCODE -ne 0) { throw "iverilog failed for $Name" }
    Push-Location $BuildDir
    try {
        & vvp $VvpOut
        if ($LASTEXITCODE -ne 0) { throw "vvp failed for $Name" }
    } finally {
        Pop-Location
    }
}

$MacRca = Join-Path $Root "rtl/arithmetic/mac8/mult8x8_rca.v"
$CnnCommon = @(
    $MacRca,
    (Join-Path $Root "rtl/layers/rescale_relu.v"),
    (Join-Path $Root "rtl/layers/conv1_engine_parallel.v"),
    (Join-Path $Root "rtl/layers/conv1_pool_top.v"),
    (Join-Path $Root "rtl/pipelines/conv1_to_fc1_top.v"),
    (Join-Path $Root "rtl/pipelines/cnn_top.v")
)

if ($Target -in @("all", "vedic_32")) {
    Invoke-Sim "vedic_32_rca" @((Join-Path $Root "rtl/arithmetic/vedic_32x32/vedic_32_rca.v"), (Join-Path $Root "rtl/arithmetic/vedic_32x32/vedic_32_rca_mac.v"), (Join-Path $Root "tb/arithmetic/vedic_32_rca_tb.v"))
    Invoke-Sim "vedic_32_cla" @((Join-Path $Root "rtl/arithmetic/vedic_32x32/vedic_32_cla.v"), (Join-Path $Root "tb/arithmetic/vedic_32_cla_tb.v"))
    Invoke-Sim "vedic_32_csa" @((Join-Path $Root "rtl/arithmetic/vedic_32x32/vedic_32_csa.v"), (Join-Path $Root "tb/arithmetic/vedic_32_csa_tb.v"))
}
if ($Target -in @("all", "mac8")) {
    Invoke-Sim "mac8_rca" @($MacRca, (Join-Path $Root "tb/arithmetic/tb_mac8_rca.v"))
    Invoke-Sim "mac8_cla" @((Join-Path $Root "rtl/arithmetic/mac8/mult8x8_cla.v"), (Join-Path $Root "tb/arithmetic/tb_mac8_cla.v"))
    Invoke-Sim "mac8_csa" @((Join-Path $Root "rtl/arithmetic/mac8/mult8x8_csa.v"), (Join-Path $Root "tb/arithmetic/tb_mac8_csa.v"))
}
if ($Target -in @("all", "conv1")) {
    Invoke-Sim "conv1_parallel" @($MacRca, (Join-Path $Root "rtl/layers/conv1_engine_parallel.v"), (Join-Path $Root "tb/layers/tb_conv1_parallel.v"))
}
if ($Target -in @("all", "conv1_pool")) {
    Invoke-Sim "conv1_pool" @($MacRca, (Join-Path $Root "rtl/layers/conv1_engine_parallel.v"), (Join-Path $Root "rtl/layers/conv1_pool_top.v"), (Join-Path $Root "tb/layers/tb_conv1_pool.v"))
}
if ($Target -in @("all", "conv2")) {
    Invoke-Sim "conv2_parallel" @($MacRca, (Join-Path $Root "rtl/layers/conv2_engine_parallel.v"), (Join-Path $Root "tb/layers/tb_conv2_parallel.v"))
}
if ($Target -in @("all", "conv2_pool")) {
    Invoke-Sim "conv2_pool" @($MacRca, (Join-Path $Root "rtl/layers/conv2_engine_parallel.v"), (Join-Path $Root "rtl/layers/conv2_pool_top.v"), (Join-Path $Root "tb/layers/tb_conv2_pool.v"))
}
if ($Target -in @("all", "fc")) {
    Invoke-Sim "fc1" @($MacRca, (Join-Path $Root "rtl/layers/fc_engine.v"), (Join-Path $Root "tb/layers/tb_fc1.v"))
    Invoke-Sim "fc2" @($MacRca, (Join-Path $Root "rtl/layers/fc_engine.v"), (Join-Path $Root "tb/layers/tb_fc2.v"))
    Invoke-Sim "fc3" @($MacRca, (Join-Path $Root "rtl/layers/fc_engine.v"), (Join-Path $Root "tb/layers/tb_fc3.v"))
}
if ($Target -in @("all", "argmax")) {
    Invoke-Sim "argmax" @((Join-Path $Root "rtl/layers/argmax10.v"), (Join-Path $Root "tb/layers/tb_argmax.v"))
}
if ($Target -in @("all", "cnn_top")) {
    Invoke-Sim "cnn_top" ($CnnCommon + @((Join-Path $Root "tb/integration/tb_cnn_top.v")))
    Invoke-Sim "cnn_top_writable" ($CnnCommon + @((Join-Path $Root "tb/integration/tb_cnn_top_writable.v")))
}
if ($Target -in @("all", "cnn_axi")) {
    Invoke-Sim "cnn_axi" ($CnnCommon + @((Join-Path $Root "rtl/axi/cnn_axi_wrapper.v"), (Join-Path $Root "tb/integration/tb_cnn_axi.v")))
}
