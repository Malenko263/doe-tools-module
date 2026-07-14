function Remove-DoEDeviceEnrollment {
    <#
    .SYNOPSIS
    Removes a device from both Intune and Autopilot enrollment.

    .DESCRIPTION
    Combined function that removes a device from both Microsoft Intune managed devices
    and Windows Autopilot enrollment. This is the complete workflow for returning
    devices to leasing companies or decommissioning devices.

    The function performs removals in the correct order:
    1. Remove from Intune (managed device)
    2. Remove from Autopilot

    This function requires an active Microsoft Graph connection with appropriate
    permissions:
    - DeviceManagementManagedDevices.ReadWrite.All
    - DeviceManagementServiceConfig.ReadWrite.All

    .PARAMETER DeviceName
    The device name to search for and remove from both Intune and Autopilot.

    .PARAMETER IntuneDeviceId
    The Intune device ID (GUID) to remove. If specified, you must also provide
    either SerialNumber or AutopilotDeviceId for Autopilot removal.

    .PARAMETER AutopilotDeviceId
    The Autopilot device ID (GUID) to remove.

    .PARAMETER SerialNumber
    The device serial number for Autopilot lookup.

    .PARAMETER Force
    Skip confirmation prompts.

    .PARAMETER SkipIntune
    Skip Intune removal (only remove from Autopilot).

    .PARAMETER SkipAutopilot
    Skip Autopilot removal (only remove from Intune).

    .EXAMPLE
    Remove-DoEDeviceEnrollment -DeviceName "E5363S01-NB-001"

    Searches for the device by name and removes it from both Intune and Autopilot.

    .EXAMPLE
    $device = Get-DoEIntuneDevice -ComputerName "E5363S01-NB-001" -Property id, serialNumber, deviceName
    Remove-DoEDeviceEnrollment -IntuneDeviceId $device.id -SerialNumber $device.serialNumber -Force

    Retrieves device info and removes it from both services without confirmation.

    .EXAMPLE
    Remove-DoEDeviceEnrollment -DeviceName "E5363S01-NB-001" -SkipAutopilot

    Removes device from Intune only, skipping Autopilot removal.

    .OUTPUTS
    PSCustomObject
    Returns an object with the following properties:
    - DeviceName: The device name processed
    - IntuneRemoved: Boolean indicating if Intune removal succeeded
    - AutopilotRemoved: Boolean indicating if Autopilot removal succeeded
    - Success: Overall success status
    - Errors: Array of any errors encountered

    .NOTES
    Requires:
    - Microsoft.Graph.DeviceManagement module
    - Microsoft.Graph.DeviceManagement.Enrollment module
    - Active Graph connection (Connect-MgGraph)
    - Appropriate Graph API permissions
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', DefaultParameterSetName = 'ByDeviceName')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory, ParameterSetName = 'ByDeviceName')]
        [Alias('ComputerName', 'Name')]
        [string]$DeviceName,

        [Parameter(Mandatory, ParameterSetName = 'ByIds')]
        [string]$IntuneDeviceId,

        [Parameter(ParameterSetName = 'ByIds')]
        [string]$AutopilotDeviceId,

        [Parameter(ParameterSetName = 'ByIds')]
        [string]$SerialNumber,

        [Parameter()]
        [switch]$Force,

        [Parameter()]
        [switch]$SkipIntune,

        [Parameter()]
        [switch]$SkipAutopilot
    )

    # Initialize result object
    $result = [PSCustomObject]@{
        DeviceName       = $DeviceName
        IntuneRemoved    = $false
        AutopilotRemoved = $false
        Success          = $false
        Errors           = @()
    }

    # Validate parameters
    if ($SkipIntune -and $SkipAutopilot) {
        Write-Error "Cannot skip both Intune and Autopilot removal. Remove at least one enrollment type."
        return $result
    }

    if ($PSCmdlet.ParameterSetName -eq 'ByIds' -and -not $SkipAutopilot) {
        if (-not $AutopilotDeviceId -and -not $SerialNumber) {
            Write-Error "When using -IntuneDeviceId, you must also specify either -AutopilotDeviceId or -SerialNumber for Autopilot removal."
            return $result
        }
    }

    try {
        # Step 1: Get device information if using DeviceName
        if ($PSCmdlet.ParameterSetName -eq 'ByDeviceName') {
            Write-Verbose "Retrieving device information for: $DeviceName"

            if (-not $SkipIntune) {
                try {
                    $intuneDevice = Get-DoEIntuneDevice -ComputerName $DeviceName -Property id, deviceName, serialNumber -ErrorAction Stop

                    if (-not $intuneDevice) {
                        $msg = "Device '$DeviceName' not found in Intune"
                        $result.Errors += $msg
                        Write-Warning $msg
                    }
                    else {
                        $IntuneDeviceId = $intuneDevice.id
                        $SerialNumber = $intuneDevice.serialNumber
                        $result.DeviceName = $intuneDevice.deviceName
                    }
                }
                catch {
                    $msg = "Failed to retrieve Intune device info: $_"
                    $result.Errors += $msg
                    Write-Error $msg
                }
            }
        }

        # Confirm action
        $confirmMessage = "Remove device '$($result.DeviceName)' from"
        if (-not $SkipIntune -and -not $SkipAutopilot) {
            $confirmMessage += " Intune and Autopilot"
        }
        elseif (-not $SkipIntune) {
            $confirmMessage += " Intune"
        }
        else {
            $confirmMessage += " Autopilot"
        }

        if (-not $Force -and -not $PSCmdlet.ShouldProcess($result.DeviceName, $confirmMessage)) {
            Write-Verbose "Operation cancelled by user"
            return $result
        }

        # Step 2: Remove from Intune
        if (-not $SkipIntune -and $IntuneDeviceId) {
            Write-Verbose "Removing device from Intune: $IntuneDeviceId"

            try {
                Remove-DoEIntuneDevice -DeviceId $IntuneDeviceId -Force -ErrorAction Stop -Confirm:$false
                $result.IntuneRemoved = $true
                Write-Verbose "Successfully removed from Intune"
            }
            catch {
                $msg = "Failed to remove device from Intune: $_"
                $result.Errors += $msg
                Write-Error $msg
            }
        }

        # Step 3: Remove from Autopilot
        if (-not $SkipAutopilot) {
            if ($AutopilotDeviceId) {
                Write-Verbose "Removing device from Autopilot by ID: $AutopilotDeviceId"

                try {
                    Remove-DoEAutopilotDevice -DeviceId $AutopilotDeviceId -Force -ErrorAction Stop -Confirm:$false
                    $result.AutopilotRemoved = $true
                    Write-Verbose "Successfully removed from Autopilot"
                }
                catch {
                    $msg = "Failed to remove device from Autopilot: $_"
                    $result.Errors += $msg
                    Write-Error $msg
                }
            }
            elseif ($SerialNumber) {
                Write-Verbose "Removing device from Autopilot by serial number: $SerialNumber"

                try {
                    Remove-DoEAutopilotDevice -SerialNumber $SerialNumber -Force -ErrorAction Stop -Confirm:$false
                    $result.AutopilotRemoved = $true
                    Write-Verbose "Successfully removed from Autopilot"
                }
                catch {
                    $msg = "Failed to remove device from Autopilot: $_"
                    $result.Errors += $msg
                    Write-Error $msg
                }
            }
            else {
                $msg = "No Autopilot device ID or serial number available for removal"
                $result.Errors += $msg
                Write-Warning $msg
            }
        }

        # Determine overall success
        $result.Success = (($SkipIntune -or $result.IntuneRemoved) -and ($SkipAutopilot -or $result.AutopilotRemoved))

        if ($result.Success) {
            Write-Host "Successfully removed device: $($result.DeviceName)" -ForegroundColor Green
        }
        else {
            Write-Warning "Device removal completed with errors. Check result for details."
        }

        return $result
    }
    catch {
        $msg = "Unexpected error during device enrollment removal: $_"
        $result.Errors += $msg
        Write-Error $msg
        return $result
    }
}
