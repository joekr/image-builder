# Copyright 2026 The Kubernetes Authors.
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../files/inspect-oci-cloudbase.ps1" -LibraryOnly
$product = '{ED85F19F-057A-4EE6-BC8D-F576DEACE78D}'
function Check($bundle, $python, $products, $versions, $provider, $expected) {
    $probe = @{ versions = $versions; oracle_provider = $provider }
    try { $actual = Get-CloudbaseAction $bundle $python $products $probe }
    catch { $actual = 'error' }
    if ($actual -ne $expected) { throw "Expected $expected, got $actual for $($probe | ConvertTo-Json -Compress)" }
}
Check $false $false @() @() $false 'install'
Check $true $true @($product) @('1.1.6') $false 'replace'
Check $true $true @($product) @('1.1.9') $true 'keep'
Check $true $true @($product) @('1.2.0') $true 'keep'
Check $true $true @('{00000000-0000-0000-0000-000000000000}') @('1.1.9') $true 'error'
Check $true $true @('{00000000-0000-0000-0000-000000000000}') @('1.2.0') $true 'error'
Check $true $true @($product) @('1.1.9') $false 'error'
Check $true $true @($product) @('1.1.6', '1.1.9') $true 'error'
Check $true $true @($product) @() $false 'error'
Check $true $true @($product) @('1.1.9rc1') $true 'error'
Check $true $false @($product) @() $false 'error'
Check $true $true @() @('1.1.6') $false 'error'
Check $true $true @('{00000000-0000-0000-0000-000000000000}') @('1.1.6') $false 'error'
Check $true $true @($product, $product) @('1.1.6') $false 'error'
Check $false $false @($product) @() $false 'error'
'Cloudbase-init preflight cases passed'

# Exercise the script entry point with mocked registry and native Python boundaries.
$env:ProgramFiles = Join-Path $env:OCI_CLOUDBASE_TEST_TMP 'programfiles'
$bundle = Join-Path $env:ProgramFiles 'Cloudbase Solutions/Cloudbase-Init'
$python = Join-Path $bundle 'Python/python.exe'
New-Item -ItemType Directory -Force (Split-Path $python) | Out-Null
Set-Content -LiteralPath $python -Value '#!/bin/sh
[ "$1" = -I ] && [ "$2" = -c ] || exit 2
python3 -I -c "import sys; compile(sys.argv[1], chr(60) + chr(115) + chr(62), chr(101) + chr(120) + chr(101) + chr(99))" "$3" || exit 3
printf "%s\n" "$OCI_CLOUDBASE_PROBE"
exit "${OCI_CLOUDBASE_EXIT:-0}"' -NoNewline
& chmod +x $python
function Get-CimInstance { [pscustomobject]@{ PathName = ('"{0}\bin\OpenStackService.exe" cloudbase-init "{0}\Python\Scripts\cloudbase-init.exe" --config-file "{0}\conf\cloudbase-init.conf"' -f $bundle) } }
$global:products = @()
function Get-ChildItem { param($LiteralPath) if ($LiteralPath -like '*WOW6432Node*') { return }; foreach ($id in $global:products) { [pscustomobject]@{ PSPath = $id; PSChildName = $id } } }
function Get-ItemProperty { param($LiteralPath) [pscustomobject]@{ DisplayName = 'Cloudbase-Init 1.1.9' } }
function Test-Path { param($LiteralPath, $PathType) if ($LiteralPath -like 'HKLM:*') { return $true }; Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath }
$Ansible = @{ Result = $null; Changed = $true }
$global:products = @($product)
$env:OCI_CLOUDBASE_PROBE = '{"versions":["1.1.6"],"oracle_provider":false}'
& "$PSScriptRoot/../files/inspect-oci-cloudbase.ps1"
if ($Ansible.Result.action -ne 'replace') { throw 'Did not use the actual Python version when registry displays 1.1.9' }
$env:OCI_CLOUDBASE_PROBE = '{"versions":["1.1.9"],"oracle_provider":true}'
& "$PSScriptRoot/../files/inspect-oci-cloudbase.ps1"
if ($Ansible.Result.action -ne 'keep') { throw 'Compatible runtime was not retained' }
$env:OCI_CLOUDBASE_EXIT = '1'
try { & "$PSScriptRoot/../files/inspect-oci-cloudbase.ps1"; throw 'Failed Python was accepted' } catch { if ($_ -match 'Failed Python was accepted') { throw } }
$env:OCI_CLOUDBASE_EXIT = '0'
$env:OCI_CLOUDBASE_PROBE = 'invalid json'
try { & "$PSScriptRoot/../files/inspect-oci-cloudbase.ps1"; throw 'Invalid Python output was accepted' } catch { if ($_ -match 'Invalid Python output was accepted') { throw } }
'Cloudbase-init entry point cases passed'
