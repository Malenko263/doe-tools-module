function Get-DoEIntuneDevice {
    <#
    .SYNOPSIS
    Gets Intune managed device details for a computer.

    .DESCRIPTION
    Queries Microsoft Intune managed devices through Microsoft Graph using the
    Microsoft.Graph.DeviceManagement PowerShell module.

    The function performs an exact Intune deviceName lookup by computer name. When
    -Property is omitted, it returns the managed device object returned by Microsoft
    Graph. When -Property is supplied, it returns only those selected properties.

    Before using this function, install the Microsoft Graph DeviceManagement module
    and connect to Microsoft Graph with Intune managed device read permissions:

    Install-Module Microsoft.Graph.DeviceManagement
    Connect-MgGraph -Scopes DeviceManagementManagedDevices.Read.All

    .PARAMETER ComputerName
    The Intune managed device name to search for. This matches the Intune deviceName
    property.

    .PARAMETER Property
    Optional Intune managed device properties to return, such as serialNumber,
    deviceName, operatingSystem, osVersion, model, manufacturer, complianceState,
    lastSyncDateTime, userPrincipalName, azureADDeviceId, or id.

    .PARAMETER AllowMultiple
    Return all matching Intune devices if more than one managed device has the same
    deviceName. By default, the function returns an error when multiple matches are
    found so scripts do not silently use an ambiguous device.

    .EXAMPLE
    Get-DoEIntuneDevice -ComputerName "E5363S01-ABC123"

    Returns all managed device information available from Intune for the computer.

    .EXAMPLE
    Get-DoEIntuneDevice -ComputerName "E5363S01-ABC123" -Property serialNumber

    Returns only the serialNumber property for the matching Intune device.

    .EXAMPLE
    "E5363S01-ABC123", "E5363S01-XYZ789" | Get-DoEIntuneDevice -Property deviceName, serialNumber, complianceState

    Looks up multiple computers from the pipeline and returns selected Intune properties.

    .OUTPUTS
    System.Object
    Returns Microsoft Graph managedDevice objects, or PSCustomObject values containing
    only the requested properties.

    .NOTES
    This function requires Microsoft Graph permission DeviceManagementManagedDevices.Read.All.
    It does not prompt for Microsoft Graph authentication; run Connect-MgGraph first.
    #>
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName, Position = 0)]
        [Alias('DeviceName', 'Name')]
        [ValidateNotNullOrEmpty()]
        [string]$ComputerName,

        [Parameter()]
        [Alias('Select')]
        [ValidateNotNullOrEmpty()]
        [string[]]$Property,

        [Parameter()]
        [switch]$AllowMultiple
    )

    begin {
        $requiredGraphModule = 'Microsoft.Graph.DeviceManagement'
        $requiredGraphCommand = 'Get-MgDeviceManagementManagedDevice'
        $requiredScope = 'DeviceManagementManagedDevices.Read.All'
        $graphPropertyMap = @{
            Id                    = 'id'
            DeviceName            = 'deviceName'
            ManagedDeviceName     = 'managedDeviceName'
            SerialNumber          = 'serialNumber'
            OperatingSystem       = 'operatingSystem'
            OsVersion             = 'osVersion'
            Model                 = 'model'
            Manufacturer          = 'manufacturer'
            ComplianceState       = 'complianceState'
            LastSyncDateTime      = 'lastSyncDateTime'
            UserPrincipalName     = 'userPrincipalName'
            UserDisplayName       = 'userDisplayName'
            AzureADDeviceId       = 'azureADDeviceId'
            EnrolledDateTime      = 'enrolledDateTime'
            ManagementAgent       = 'managementAgent'
            ManagementState       = 'managementState'
            EthernetMacAddress    = 'ethernetMacAddress'
            WiFiMacAddress        = 'wiFiMacAddress'
            TotalStorageSpaceInBytes = 'totalStorageSpaceInBytes'
            FreeStorageSpaceInBytes  = 'freeStorageSpaceInBytes'
        }

        if (-not (Get-Command -Name $requiredGraphCommand -ErrorAction SilentlyContinue)) {
            try {
                Import-Module -Name $requiredGraphModule -ErrorAction Stop
            }
            catch {
                throw "Microsoft Graph DeviceManagement cmdlets are not available. Install them with: Install-Module $requiredGraphModule"
            }
        }

        if (-not (Get-Command -Name $requiredGraphCommand -ErrorAction SilentlyContinue)) {
            throw "Required Microsoft Graph cmdlet '$requiredGraphCommand' was not found after importing $requiredGraphModule."
        }

        if (Get-Command -Name Get-MgContext -ErrorAction SilentlyContinue) {
            $graphContext = Get-MgContext -ErrorAction SilentlyContinue
            if (-not $graphContext) {
                throw "Microsoft Graph is not connected. Run: Connect-MgGraph -Scopes $requiredScope"
            }
        }
        else {
            Write-Verbose "Get-MgContext is unavailable; skipping Microsoft Graph connection check."
        }
    }

    process {
        $escapedComputerName = $ComputerName.Replace("'", "''")
        $filter = "deviceName eq '$escapedComputerName'"

        $queryParams = @{
            Filter      = $filter
            All         = $true
            ErrorAction = 'Stop'
        }

        if ($Property) {
            $queryParams.Property = @(
                foreach ($propertyName in $Property) {
                    if ($graphPropertyMap.ContainsKey($propertyName)) {
                        $graphPropertyMap[$propertyName]
                    }
                    else {
                        $propertyName
                    }
                }
            )
        }

        Write-Verbose "Querying Intune managed devices with filter: $filter"

        try {
            $devices = @(Get-MgDeviceManagementManagedDevice @queryParams)
        }
        catch {
            throw "Failed to query Intune managed devices for '$ComputerName': $_"
        }

        if ($devices.Count -eq 0) {
            Write-Error "No Intune managed device found with deviceName '$ComputerName'."
            return
        }

        if ($devices.Count -gt 1 -and -not $AllowMultiple) {
            Write-Error "Multiple Intune managed devices found with deviceName '$ComputerName'. Re-run with -AllowMultiple to return all matches."
            return
        }

        foreach ($device in $devices) {
            if (-not $Property) {
                $device
                continue
            }

            $selectedProperties = [ordered]@{}

            foreach ($propertyName in $Property) {
                $matchingProperty = $device.PSObject.Properties | Where-Object { $_.Name -ieq $propertyName } | Select-Object -First 1

                if ($matchingProperty) {
                    $selectedProperties[$propertyName] = $matchingProperty.Value
                }
                elseif (
                    $device.PSObject.Properties.Name -contains 'AdditionalProperties' -and
                    $null -ne $device.AdditionalProperties -and
                    $device.AdditionalProperties.ContainsKey($propertyName)
                ) {
                    $selectedProperties[$propertyName] = $device.AdditionalProperties[$propertyName]
                }
                else {
                    $selectedProperties[$propertyName] = $null
                }
            }

            [PSCustomObject]$selectedProperties
        }
    }
}
