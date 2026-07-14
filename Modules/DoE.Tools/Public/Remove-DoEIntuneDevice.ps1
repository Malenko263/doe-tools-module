function Remove-DoEIntuneDevice {
    <#
    .SYNOPSIS
    Removes a device from Microsoft Intune enrollment.

    .DESCRIPTION
    Removes a managed device from Microsoft Intune using Microsoft Graph API.
    This is typically used when returning devices to leasing companies or
    decommissioning devices that are no longer needed in the organization.

    This function requires an active Microsoft Graph connection with appropriate
    permissions (DeviceManagementManagedDevices.ReadWrite.All).

    .PARAMETER DeviceId
    The Intune device ID (GUID) of the device to remove.

    .PARAMETER DeviceName
    The device name to search for and remove. If multiple devices match,
    the function will error unless -Force is specified.

    .PARAMETER Force
    Skip confirmation prompts and allow removal of multiple devices if DeviceName
    matches more than one device.

    .EXAMPLE
    Remove-DoEIntuneDevice -DeviceId "12345678-1234-1234-1234-123456789012"

    Removes the Intune device with the specified ID.

    .EXAMPLE
    Remove-DoEIntuneDevice -DeviceName "E5363S01-NB-001"

    Searches for and removes the device by name (with confirmation).

    .EXAMPLE
    Get-DoEIntuneDevice -ComputerName "E5363S01-NB-001" | Remove-DoEIntuneDevice -Force

    Retrieves a device and removes it without confirmation.

    .OUTPUTS
    None
    Returns nothing on success.

    .NOTES
    Requires:
    - Microsoft.Graph.DeviceManagement module
    - Active Graph connection (Connect-MgGraph)
    - DeviceManagementManagedDevices.ReadWrite.All permission
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', DefaultParameterSetName = 'ByDeviceId')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'ByDeviceId', ValueFromPipelineByPropertyName)]
        [Alias('Id')]
        [string]$DeviceId,

        [Parameter(Mandatory, ParameterSetName = 'ByDeviceName')]
        [Alias('ComputerName', 'Name')]
        [string]$DeviceName,

        [Parameter()]
        [switch]$Force
    )

    begin {
        # Check for Microsoft Graph module
        if (-not (Get-Module -Name Microsoft.Graph.DeviceManagement -ListAvailable)) {
            throw "Microsoft.Graph.DeviceManagement module is not installed. Install it with: Install-Module Microsoft.Graph.DeviceManagement"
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
        $requiredScopes = @('DeviceManagementManagedDevices.ReadWrite.All')
        $hasPermission = $false
        foreach ($scope in $requiredScopes) {
            if ($context.Scopes -contains $scope) {
                $hasPermission = $true
                break
            }
        }

        if (-not $hasPermission) {
            Write-Warning "Current Graph connection may not have sufficient permissions."
            Write-Warning "Required scope: DeviceManagementManagedDevices.ReadWrite.All"
        }
    }

    process {
        # Resolve device ID from name if needed
        if ($PSCmdlet.ParameterSetName -eq 'ByDeviceName') {
            Write-Verbose "Searching for device: $DeviceName"

            # Escape apostrophes in the device name for OData filter
            $escapedName = $DeviceName -replace "'", "''"

            try {
                $devices = Get-MgDeviceManagementManagedDevice -Filter "deviceName eq '$escapedName'" -ErrorAction Stop
            }
            catch {
                Write-Error "Failed to search for device '$DeviceName': $_"
                return
            }

            if (-not $devices) {
                Write-Error "No Intune device found with name: $DeviceName"
                return
            }

            if ($devices.Count -gt 1 -and -not $Force) {
                Write-Error "Multiple devices found with name '$DeviceName'. Use -Force to remove all matches or specify -DeviceId to target a specific device."
                return
            }

            # Process each found device
            foreach ($device in $devices) {
                $DeviceId = $device.Id

                if ($PSCmdlet.ShouldProcess("$($device.DeviceName) (ID: $DeviceId)", "Remove from Intune")) {
                    try {
                        Write-Verbose "Removing Intune device: $($device.DeviceName) (ID: $DeviceId)"
                        Remove-MgDeviceManagementManagedDevice -ManagedDeviceId $DeviceId -ErrorAction Stop
                        Write-Host "Successfully removed device from Intune: $($device.DeviceName)" -ForegroundColor Green
                    }
                    catch {
                        Write-Error "Failed to remove device '$($device.DeviceName)' from Intune: $_"
                    }
                }
            }
        }
        else {
            # Remove by ID
            try {
                # Get device info for confirmation message
                $device = Get-MgDeviceManagementManagedDevice -ManagedDeviceId $DeviceId -ErrorAction Stop

                if ($PSCmdlet.ShouldProcess("$($device.DeviceName) (ID: $DeviceId)", "Remove from Intune")) {
                    Write-Verbose "Removing Intune device: $($device.DeviceName) (ID: $DeviceId)"
                    Remove-MgDeviceManagementManagedDevice -ManagedDeviceId $DeviceId -ErrorAction Stop
                    Write-Host "Successfully removed device from Intune: $($device.DeviceName)" -ForegroundColor Green
                }
            }
            catch {
                Write-Error "Failed to remove device with ID '$DeviceId' from Intune: $_"
            }
        }
    }
}
