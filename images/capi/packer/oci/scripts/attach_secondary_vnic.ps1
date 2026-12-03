function Get-Oci-Metadata($path) {
    try {
        return Invoke-RestMethod -Uri "http://169.254.169.254/opc/v2/${path}" -Headers @{ "Authorization" = "Bearer Oracle" } -TimeoutSec 5
    } catch {
        return Invoke-RestMethod -Uri "http://169.254.169.254/opc/v1/${path}" -TimeoutSec 5
    }
}

function Get-Second-Vnic-Ocid() {
    $ocid = ""
    $vnics = @(Get-Oci-Metadata "vnics/")
    if ($vnics.Count -ge 2) {
        $ocid = $vnics[1].vnicId
    } else {
        Write-Host "vnics count less than 2"
    }
    return $ocid
}

$shape = try { Get-Oci-Metadata "instance/shape" } catch { "" }
$isVm = $shape -like "VM.*"
$vnicId = Get-Second-Vnic-Ocid
Write-Host "found vnic id: ${vnicId}"


$retryDelaySeconds = 30
$attempt = 0
# Retry until the secondary VNIC is detected by IMDS (bounded on VMs where a secondary VNIC is optional)
# https://docs.oracle.com/en-us/iaas/Content/Compute/Tasks/gettingmetadata.htm
while($vnicId -eq "") {
    if ($isVm -and $attempt -ge 5) {
        Write-Host "No secondary VNIC attached on VM shape '${shape}'; continuing with primary VNIC."
        Exit 0
    }
    $attempt++
    Write-Host("Getting second vnic failed. Waiting " + $retryDelaySeconds + " seconds before next attempt.")
    Start-Sleep -Seconds $retryDelaySeconds
    $vnicId = Get-Second-Vnic-Ocid
}

if ($vnicId -ne "") {
    if ($isVm) {
        for ($i = 0; $i -lt 12 -and @(Get-NetAdapter).Count -lt 2; $i++) { Start-Sleep -Seconds 5 }
        if (Test-Path "C:\Windows\Setup\Scripts\enable_second_nic.ps1") { powershell C:\Windows\Setup\Scripts\enable_second_nic.ps1 }
    }
    Write-Host "Pulling down the secondary_vnic_windows_configure.ps1"
    Invoke-WebRequest -Uri "https://docs.oracle.com/en-us/iaas/Content/Resources/Assets/secondary_vnic_windows_configure.ps1" -OutFile "C:\Users\opc\secondary_vnic_windows_configure.ps1"

    Write-Host "calling script using ${vnicId}"

    , 'Y', 'A' | powershell "C:\Users\opc\secondary_vnic_windows_configure.ps1 ${vnicId}"
    Write-Error "secondary_vnic_windows_configure.ps1 - done"

    $ipconfig = ipconfig
    Write-Error "${ipconfig}"
}else{
    Write-Error "VNIC OCID is empty. Can't configure."
}