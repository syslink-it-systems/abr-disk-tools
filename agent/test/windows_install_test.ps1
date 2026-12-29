# SPDX-License-Identifier: Apache-2.0
# Copyright © 2026 Norvitex OÜ (AltaStor.com)
#
# Installs and removes abr-agent.msi on Windows itself: configured.msi with the settings written in, as a double click
# does, and plain.msi with them on the command line. No server answers at the address, so the settings stay in the
# registry for the check.
param([Parameter(Mandatory)][string]$Folder)
$ErrorActionPreference = "Stop"

function Invoke-Installer([string]$Arguments, [string]$Log) {
    $process = Start-Process msiexec -ArgumentList "$Arguments /qn /l*v `"$Log`"" -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        Get-Content $Log -Tail 40 | Write-Host
        throw "msiexec $Arguments ended with $($process.ExitCode)"
    }
}

foreach ($case in @(@("configured.msi", ""), @("plain.msi", "SERVER=https://127.0.0.1:9 TOKEN=abrt_test THUMBPRINT=AABBCC"))) {
    $name, $settings = $case
    $msi = (Resolve-Path (Join-Path $Folder $name)).Path
    $log = Join-Path $env:RUNNER_TEMP "$name.log"
    Invoke-Installer "/i `"$msi`" $settings" $log

    $service = Get-Service AltaStorAgent
    if ($service.Status -ne "Running") { throw "${name}: the service is $($service.Status)" }
    $written = Get-ItemProperty HKLM:\SOFTWARE\AltaStor\Agent
    if ($written.Server -ne "https://127.0.0.1:9" -or $written.Token -ne "abrt_test" -or $written.Thumbprint -ne "AABBCC") {
        throw "${name}: the settings are not in the registry: $written"
    }

    Invoke-Installer "/x `"$msi`"" $log
    if (Get-Service AltaStorAgent -ErrorAction SilentlyContinue) { throw "${name}: the service is still there" }
    Write-Host "${name}: installed, running with its settings, and removed"
}
