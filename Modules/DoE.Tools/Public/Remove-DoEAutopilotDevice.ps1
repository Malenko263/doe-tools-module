function Remove-DoEAutopilotDevice {
    <#
    .SYNOPSIS
    Removes a device from Windows Autopilot enrollment.

    .DESCRIPTION
    Removes a device from Windows Autopilot using Microsoft Graph API.
    This is typically used when returning devices to leasing companies,
    as devices must be removed from Autopilot before they can be enrolled
    by another organization.

    This function requires an active Microsoft Graph connection with appropriate
    permissions (DeviceManagementServiceConfig.ReadWrite.All).

    .PARAMETER DeviceId
    The Autopilot device ID (GUID) of the device to remove.

    .PARAMETER SerialNumber
    The serial number of the device to search for and remove.

    .PARAMETER Force
    Skip confirmation prompts and allow removal of multiple devices if SerialNumber
    matches more than one device.

    .EXAMPLE
    Remove-DoEAutopilotDevice -DeviceId "12345678-1234-1234-1234-123456789012"

    Removes the Autopilot device with the specified ID.

    .EXAMPLE
    Remove-DoEAutopilotDevice -SerialNumber "ABC123456789"

    Searches for and removes the Autopilot device by serial number (with confirmation).

    .EXAMPLE
    Remove-DoEAutopilotDevice -SerialNumber "ABC123456789" -Force

    Removes the Autopilot device without confirmation.

    .OUTPUTS
    None
    Returns nothing on success.

    .NOTES
    Requires:
    - Microsoft.Graph.DeviceManagement.Enrollment module
    - Active Graph connection (Connect-MgGraph)
    - DeviceManagementServiceConfig.ReadWrite.All permission
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', DefaultParameterSetName = 'ByDeviceId')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'ByDeviceId', ValueFromPipelineByPropertyName)]
        [Alias('Id')]
        [string]$DeviceId,

        [Parameter(Mandatory, ParameterSetName = 'BySerialNumber')]
        [string]$SerialNumber,

        [Parameter()]
        [switch]$Force
    )

    begin {
        # Check for Microsoft Graph module
        if (-not (Get-Module -Name Microsoft.Graph.DeviceManagement.Enrollment -ListAvailable)) {
            throw "Microsoft.Graph.DeviceManagement.Enrollment module is not installed. Install it with: Install-Module Microsoft.Graph.DeviceManagement.Enrollment"
        }

        # Check for active Graph connection
        try {
            $context = Get-MgContext -ErrorAction Stop
            if (-not $context) {
                throw "Not connected to Microsoft Graph. Run Connect-MgGraph first."
            }
        }
        catch {
            throw "Not connected to Microsoft Graph. Run Connect-MgGraph first."
        }

        # Verify permissions
        $requiredScopes = @('DeviceManagementServiceConfig.ReadWrite.All')
        $hasPermission = $false
        foreach ($scope in $requiredScopes) {
            if ($context.Scopes -contains $scope) {
                $hasPermission = $true
                break
            }
        }

        if (-not $hasPermission) {
            Write-Warning "Current Graph connection may not have sufficient permissions."
            Write-Warning "Required scope: DeviceManagementServiceConfig.ReadWrite.All"
        }
    }

    process {
        # Resolve device ID from serial number if needed
        if ($PSCmdlet.ParameterSetName -eq 'BySerialNumber') {
            Write-Verbose "Searching for Autopilot device: $SerialNumber"

            $escapedSerialNumber = $SerialNumber -replace "'", "''"

            try {
                # Query Autopilot devices by serial number
                $devices = Get-MgDeviceManagementWindowsAutopilotDeviceIdentity -Filter "contains(serialNumber,'$escapedSerialNumber')" -ErrorAction Stop
            }
            catch {
                Write-Error "Failed to search for Autopilot device '$SerialNumber': $_"
                return
            }

            if (-not $devices) {
                Write-Error "No Autopilot device found with serial number: $SerialNumber"
                return
            }

            # Filter to exact matches
            $devices = $devices | Where-Object { $_.SerialNumber -eq $SerialNumber }

            if (-not $devices) {
                Write-Error "No Autopilot device found with exact serial number: $SerialNumber"
                return
            }

            if ($devices.Count -gt 1 -and -not $Force) {
                Write-Error "Multiple Autopilot devices found with serial number '$SerialNumber'. Use -Force to remove all matches or specify -DeviceId to target a specific device."
                return
            }

            # Process each found device
            foreach ($device in $devices) {
                $DeviceId = $device.Id

                if ($PSCmdlet.ShouldProcess("$($device.Model) SN:$($device.SerialNumber) (ID: $DeviceId)", "Remove from Autopilot")) {
                    try {
                        Write-Verbose "Removing Autopilot device: SN $($device.SerialNumber) (ID: $DeviceId)"
                        Remove-MgDeviceManagementWindowsAutopilotDeviceIdentity -WindowsAutopilotDeviceIdentityId $DeviceId -ErrorAction Stop
                        Write-Host "Successfully removed device from Autopilot: SN $($device.SerialNumber)" -ForegroundColor Green
                    }
                    catch {
                        Write-Error "Failed to remove Autopilot device SN '$($device.SerialNumber)': $_"
                    }
                }
            }
        }
        else {
            # Remove by ID
            try {
                # Get device info for confirmation message
                $device = Get-MgDeviceManagementWindowsAutopilotDeviceIdentity -WindowsAutopilotDeviceIdentityId $DeviceId -ErrorAction Stop

                if ($PSCmdlet.ShouldProcess("$($device.Model) SN:$($device.SerialNumber) (ID: $DeviceId)", "Remove from Autopilot")) {
                    Write-Verbose "Removing Autopilot device: SN $($device.SerialNumber) (ID: $DeviceId)"
                    Remove-MgDeviceManagementWindowsAutopilotDeviceIdentity -WindowsAutopilotDeviceIdentityId $DeviceId -ErrorAction Stop
                    Write-Host "Successfully removed device from Autopilot: SN $($device.SerialNumber)" -ForegroundColor Green
                }
            }
            catch {
                Write-Error "Failed to remove Autopilot device with ID '$DeviceId': $_"
            }
        }
    }
}
