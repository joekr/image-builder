# Copyright 2026 The Kubernetes Authors.
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0
param([switch]$LibraryOnly)

function Get-CloudbaseAction($bundleExists, $pythonExists, $registrations, $probe) {
    $product = '{ED85F19F-057A-4EE6-BC8D-F576DEACE78D}'
    if (@($registrations).Count -gt 1) { throw 'Ambiguous Cloudbase-Init registrations' }
    if (-not $bundleExists -and @($registrations).Count -eq 0) { return 'install' }
    if (-not $pythonExists -or @($registrations).Count -ne 1) {
        throw 'Unrecognized or incomplete Cloudbase-Init installation'
    }
    if ($null -eq $probe -or @($probe.versions).Count -ne 1 -or $probe.versions[0] -notmatch '^\d+\.\d+\.\d+(\.\d+)?$') {
        throw 'Invalid or ambiguous Cloudbase-Init runtime version'
    }
    $version = [version]$probe.versions[0]
    if ($version -lt [version]'1.1.9') {
        if ($registrations[0] -ne $product) { throw 'Unrecognized older Cloudbase-Init product' }
        return 'replace'
    }
    if ($probe.oracle_provider -ne $true) { throw 'Cloudbase-Init OCI provider is unavailable' }
    return 'keep'
}

function Test-CloudbaseServicePath($bundle, $path) {
    $expected = '"{0}\bin\OpenStackService.exe" cloudbase-init "{0}\Python\Scripts\cloudbase-init.exe" --config-file "{0}\conf\cloudbase-init.conf"' -f $bundle
    return $path -eq $expected
}

if ($LibraryOnly) { return }
$ErrorActionPreference = 'Stop'
$bundle = Join-Path $env:ProgramFiles 'Cloudbase Solutions\Cloudbase-Init'
$python = Join-Path $bundle 'Python\python.exe'
$registrations = @()
foreach ($root in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')) {
    if (Test-Path -LiteralPath $root) {
        foreach ($key in Get-ChildItem -LiteralPath $root) {
            $entry = Get-ItemProperty -LiteralPath $key.PSPath
            if ($entry.DisplayName -match '^Cloudbase-Init\b' -or $key.PSChildName -eq '{ED85F19F-057A-4EE6-BC8D-F576DEACE78D}') {
                $registrations += $key.PSChildName
            }
        }
    }
}
$bundleExists = Test-Path -LiteralPath $bundle
$pythonExists = Test-Path -LiteralPath $python -PathType Leaf
$services = @(Get-CimInstance Win32_Service -Filter "Name='cloudbase-init'")
if ($services.Count -gt 1 -or
    ($services.Count -eq 1 -and (-not $bundleExists -or @($registrations).Count -eq 0 -or -not (Test-CloudbaseServicePath $bundle $services[0].PathName))) -or
    ($services.Count -eq 0 -and ($bundleExists -or @($registrations).Count -gt 0))) {
    throw 'Unrecognized or incomplete Cloudbase-Init service'
}
$probe = $null
if ($pythonExists) {
    $code = @'
import importlib.metadata as metadata
import json
versions = [d.version for d in metadata.distributions() if (d.metadata.get('Name') or '').lower().replace('_', '-') == 'cloudbase-init']
try:
    from cloudbaseinit.metadata.services.oraclecloudservice import OracleCloudService
    provider = True
except Exception:
    provider = False
print(json.dumps({'versions': versions, 'oracle_provider': provider}))
'@
    $output = @(& $python -I -c $code)
    if ($LASTEXITCODE -ne 0) { throw "Cloudbase-Init Python inspection failed ($LASTEXITCODE)" }
    try { $probe = ($output -join "`n") | ConvertFrom-Json } catch { throw 'Invalid Cloudbase-Init Python inspection output' }
}
$Ansible.Result = @{ action = Get-CloudbaseAction $bundleExists $pythonExists $registrations $probe }
$Ansible.Changed = $false
