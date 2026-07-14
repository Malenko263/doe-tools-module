function Get-DoEComputer {
    <#
    .SYNOPSIS
    Retrieves Active Directory computer objects from DoE school infrastructure.

    .DESCRIPTION
    A wrapper around Get-ADComputer that automates search base construction for DoE schools.
    This function intelligently determines the site code from computer names and executes
    the query locally (if RSAT available) or remotely via PowerShell remoting.

    Perfect for pipeline workflows:
    - Get-DoEComputer -Name "MSA1B2C3D4E5F6" -SiteColour Red | Remove-DoEIntuneDevice
    - Get-DoEComputer -Name "MS*" -SiteColour Red | Get-DoEIntuneDevice

    .PARAMETER Name
    The computer name to search for. Supports wildcards (*).
    Site code is auto-detected from names matching pattern E####S0#-*

    Examples:
    - "MSA1B2C3D4E5F6" (exact match)
    - "MSA1B2C3*" (wildcard by prefix)
    - "MS*" (all MS-prefixed devices in site)

    .PARAMETER SiteCode
    Override auto-detection and specify site code explicitly.

    .PARAMETER SiteColour
    The site colour/domain to search in. Required.
    Valid: Red, Orange, Yellow, Green, Blue, Indigo, Violet

    .PARAMETER Properties
    Additional AD properties to retrieve (e.g., LastLogonDate, OperatingSystem).

    .PARAMETER IncludeAllComputers
    Search broader OU=Computers instead of just OU=School Managed.

    .PARAMETER Credential
    Credentials for cross-domain access.

    .PARAMETER Authentication
    Authentication method for remote connections (default: Negotiate).

    .EXAMPLE
    Get-DoEComputer -Name "MSA1B2C3D4E5F6" -SiteColour Red

    Retrieves the computer from Red domain. Site code auto-detected from name.

    .EXAMPLE
    Get-DoEComputer -Name "MSA1B2C3*" -SiteColour Red | Remove-DoEIntuneDevice

    Find all computers matching the prefix and pipe to Remove-DoEIntuneDevice.

    .EXAMPLE
    Get-DoEComputer -Name "MS*" -SiteColour Red -Properties LastLogonDate

    Get all MS computers in site with additional properties.

    .EXAMPLE
    $cred = Get-Credential -UserName "Blue\username"
    Get-DoEComputer -Name "E5363S01-*" -SiteColour Red -Credential $cred -Authentication Negotiate

    Cross-domain search using Blue credentials to query Red domain.

    .OUTPUTS
    Microsoft.ActiveDirectory.Management.ADComputer
    Returns AD computer objects that can pipe into other DoE.Tools functions.

    .NOTES
    Requires Active Directory PowerShell module (locally or on remote server).
    Uses Invoke-DoECommand for intelligent local/remote execution.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('ComputerName', 'Computer', 'DeviceName')]
        [string]$Name,

        [Parameter()]
        [ValidateScript({
            if (Test-DoESiteCode -SiteCode $_) { $true }
            else { throw "Invalid site code format. Expected: E####S0#" }
        })]
        [string]$SiteCode,

        [Parameter(Mandatory)]
        [ValidateScript({
            if (Test-DoESiteColour -SiteColour $_) { $true }
            else { throw "Invalid site colour. Valid: Red, Orange, Yellow, Green, Blue, Indigo, Violet" }
        })]
        [string]$SiteColour,

        [Parameter()]
        [string[]]$Properties,

        [Parameter()]
        [switch]$IncludeAllComputers,

        [Parameter()]
        [pscredential]$Credential,

        [Parameter()]
        [ValidateSet('Default', 'Basic', 'Negotiate', 'NegotiateWithImplicitCredential', 'Credssp', 'Digest', 'Kerberos')]
        [string]$Authentication = 'Negotiate'
    )

    process {
        # Auto-detect site code from computer name
        if (-not $SiteCode -and $Name -match '^(E\d{4}S0\d)') {
            $SiteCode = $Matches[1]
            Write-Verbose "Auto-detected site code: $SiteCode"
        }

        if (-not $SiteCode) {
            throw "Cannot determine site code. Computer name must match pattern E####S0#-* or use -SiteCode parameter"
        }

        # Construct AD search base
        $searchBaseParams = @{
            SiteCode = $SiteCode
            SiteColour = $SiteColour
        }
        if ($IncludeAllComputers) {
            $searchBaseParams.IncludeAllComputers = $true
        }

        $searchBase = Get-DoESchoolSearchBase @searchBaseParams
        Write-Verbose "Search base: $searchBase"

        # Build filter for AD query
        $filter = "Name -like '$Name'"
        Write-Verbose "Filter: $filter"

        # Script block to execute Get-ADComputer
        $scriptBlock = {
            param($FilterArg, $SearchBaseArg, $PropertiesArg)

            $adParams = @{
                Filter = $FilterArg
                SearchBase = $SearchBaseArg
            }

            if ($PropertiesArg) {
                $adParams.Properties = $PropertiesArg
            }

            Get-ADComputer @adParams
        }

        # Build Invoke-DoECommand parameters
        $invokeParams = @{
            SiteCode = $SiteCode
            SiteColour = $SiteColour
            ScriptBlock = $scriptBlock
            ArgumentList = @($filter, $searchBase, $Properties)
            ModulesToImport = @('ActiveDirectory')
            Authentication = $Authentication
        }

        if ($Credential) {
            $invokeParams.Credential = $Credential
        }

        # Execute the query
        try {
            Write-Verbose "Querying Active Directory for computer(s)"
            $computers = Invoke-DoECommand @invokeParams

            if ($computers) {
                Write-Verbose "Found $(@($computers).Count) computer(s)"
                # Return computers (will flow through pipeline)
                $computers
            }
            else {
                Write-Verbose "No computers found matching '$Name' in $SiteCode"
            }
        }
        catch {
            Write-Error "Failed to retrieve AD computer: $_"
            throw
        }
    }
}
