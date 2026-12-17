# Copyright 2020 The Kubernetes Authors.

# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at

# http://www.apache.org/licenses/LICENSE-2.0

# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

param([switch]$PrepareCloudbaseInit)

if ($PrepareCloudbaseInit) {
  $ErrorActionPreference = 'Stop'
  $taskName = 'Start OCI Cloudbase-Init'
  $task = Get-ScheduledTask -TaskName $taskName
  if ($task.State -ne 'Disabled') { throw 'Cloudbase-Init boot task was enabled during the build' }
  if ((Get-Service cloudbase-init).Status -ne 'Stopped') { throw 'Cloudbase-Init is running before sysprep' }

  $logs = Join-Path $env:ProgramFiles 'Cloudbase Solutions\Cloudbase-Init\log'
  Get-ChildItem -LiteralPath $logs -File | Remove-Item -Force
  $state = 'HKLM:\SOFTWARE\Cloudbase Solutions\Cloudbase-Init'
  if (Test-Path -LiteralPath $state) {
    Get-ChildItem -LiteralPath $state | Where-Object PSChildName -Like 'ocid1.instance.*' | Remove-Item -Recurse -Force
  }

  $task | Enable-ScheduledTask | Out-Null
  if ((Get-ScheduledTask -TaskName $taskName).State -ne 'Ready') { throw 'Cloudbase-Init boot task is not ready' }
  Write-Output 'Verified Cloudbase-Init was stopped and enabled its boot task for the captured image'
}

if( Test-Path $Env:SystemRoot\system32\Sysprep\unattend.xml ) {
  Remove-Item $Env:SystemRoot\system32\Sysprep\unattend.xml -Force
}

$unattendedXml = "$ENV:ProgramFiles\Cloudbase Solutions\Cloudbase-Init\conf\Unattend.xml"
$sysprepArgs = '/oobe /generalize /mode:vm /quit /quiet'
if (Test-Path -LiteralPath $unattendedXml) {
  Write-Output "Using cloudbase-init unattend file during sysprep"
  $sysprepArgs += ' /unattend:"' + $unattendedXml + '"'
}

$process = [System.Diagnostics.Process]::Start("$env:SystemRoot\System32\Sysprep\Sysprep.exe", $sysprepArgs)
if (-not $process.WaitForExit(900000)) { throw 'Sysprep did not exit within 15 minutes' }
if ($process.ExitCode -ne 0) { throw "Sysprep exited with code $($process.ExitCode)" }

$deadline = [DateTime]::UtcNow.AddMinutes(5)
do {
  $imageState = (Get-ItemProperty HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Setup\State -ErrorAction Stop).ImageState
  if ($imageState -eq 'IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE') { break }
  if ([DateTime]::UtcNow -ge $deadline) { throw "Timed out waiting for Sysprep. Last image state was $imageState" }
  Start-Sleep -Seconds 5
} while ($true)

Write-Output '>>> Sysprep complete ...'
