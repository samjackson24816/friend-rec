# Gets Windows ready to run agents all day. Run in a normal PowerShell window. Safe to run again.
$ErrorActionPreference = "Stop"

Write-Host "== This computer"
$system = Get-CimInstance Win32_ComputerSystem
$ram = [math]::Round($system.TotalPhysicalMemory / 1GB)
$threads = [int]$system.NumberOfLogicalProcessors
$free = [math]::Round((Get-PSDrive C).Free / 1GB)
Write-Host "$($system.Manufacturer) $($system.Model): $ram GB memory, $threads threads, $free GB free"
if (Get-CimInstance Win32_Battery) { Write-Host "It has a battery, so keep it plugged in." }
Get-CimInstance Win32_VideoController | ForEach-Object { Write-Host "Graphics: $($_.Name)" }

Write-Host "== Stay awake while plugged in"
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /change monitor-timeout-ac 10

Write-Host "== Ubuntu limits"
$config = Join-Path $env:USERPROFILE ".wslconfig"
if (Test-Path $config) {
  Write-Host "Left your existing $config alone."
} else {
  # Half the memory, and four threads kept back for Windows and games.
  $memory = [math]::Max(4, [math]::Floor($ram / 2))
  $processors = [math]::Max(2, $threads - 4)
  @"
[wsl2]
memory=${memory}GB
processors=$processors

[general]
# Keeps Ubuntu running when no window is open.
instanceIdleTimeout=-1
"@ | Set-Content -Path $config -Encoding ascii
  Write-Host "Ubuntu can use up to $memory GB and $processors threads."
}

Write-Host "== Start agents when you sign in"
$startup = Join-Path ([Environment]::GetFolderPath("Startup")) "agents.cmd"
'@start "Agents" /min wsl.exe -d Ubuntu -- bash -lc "~/.local/bin/agents start"' | Set-Content -Path $startup -Encoding ascii

Write-Host ""
Write-Host "Done. Run 'wsl --shutdown' when nothing is running in Ubuntu, then open Ubuntu again."
