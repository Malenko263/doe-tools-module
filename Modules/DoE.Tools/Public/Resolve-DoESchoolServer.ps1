function Resolve-DoESchoolServer {
    <#
    .SYNOPSIS
    Discovers and validates the best available DoE school server for a site.

    .DESCRIPTION
    Attempts to find an accessible school server for the specified site code by:
    1. Testing RSAT-capable server numbers from SV010 and above
    2. Optionally testing additional server numbers
    3. Validating connectivity and PowerShell remoting availability

    Returns the first server that passes connectivity tests.

    .PARAMETER SiteCode
    The school site code (format: E####S0#).

    .PARAMETER SiteColour
    The site colour/domain for the school server. When specified, server candidates
    are tested using fully-qualified DNS names in that colour domain.

    .PARAMETER ServerNumbers
    One or more server numbers to test. If not specified, the function tests SV010 by
    default, or SV010 through SV012 when -TestAlternates is used.

    .PARAMETER TestAlternates
    If specified, tests additional RSAT-capable servers if the first server is unavailable.
    Tests servers SV010 through SV012 by default.

    .PARAMETER MaxAlternates
    Maximum number of server numbers to test. Default is 3 (SV010, SV011, SV012).

    .PARAMETER TestSession
    If specified, performs a full PowerShell session test to verify remoting capability.

    .PARAMETER Credential
    Credentials to use for session testing. Only used when -TestSession is specified.

    .PARAMETER UseSSL
    Test HTTPS WinRM on port 5986 and use SSL for session testing.

    .PARAMETER Authentication
    Authentication mechanism to use for session testing.

    .EXAMPLE
    Resolve-DoESchoolServer -SiteCode "E5363S01" -SiteColour "Red"

    Returns the default RSAT-capable server name if accessible: E5363S01SV010.red.schools.internal

    .EXAMPLE
    Resolve-DoESchoolServer -SiteCode "E5363S01" -SiteColour "Red" -TestAlternates

    Tests SV010, SV011 and SV012, returning the first accessible one.

    .EXAMPLE
    $cred = Get-Credential -UserName "Blue\username"
    Resolve-DoESchoolServer -SiteCode "E5363S01" -SiteColour "Red" -ServerNumbers 11,12,13 -TestSession -Credential $cred -Authentication Negotiate

    Finds an accessible Red domain school server using Blue domain credentials.

    .EXAMPLE
    $server = Resolve-DoESchoolServer -SiteCode "E5363S01" -TestSession -TestAlternates
    if ($server.Success) {
        Write-Host "Use server: $($server.ComputerName)"
    }

    Finds the best server with full session testing.

    .OUTPUTS
    PSCustomObject
    Returns an object with the following properties:
    - SiteCode: The site code provided
    - ComputerName: The accessible server name
    - ServerNumber: The server number that succeeded
    - Success: Boolean indicating if a server was found
    - TestResult: The connection test result object
    - Message: Descriptive message about the result

    .NOTES
    Network connectivity is required for this function to work.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [ValidateScript({
            if (Test-DoESiteCode -SiteCode $_) {
                $true
            }
            else {
                throw "Invalid site code format. Expected format: E####S0#"
            }
        })]
        [string]$SiteCode,

        [Parameter()]
        [ValidateScript({
            if (Test-DoESiteColour -SiteColour $_) {
                $true
            }
            else {
                throw "Invalid site colour. Valid colours: Red, Orange, Yellow, Green, Blue, Indigo, Violet"
            }
        })]
        [string]$SiteColour,

        [Parameter()]
        [ValidateRange(10, 999)]
        [int[]]$ServerNumbers,

        [Parameter()]
        [switch]$TestAlternates,

        [Parameter()]
        [ValidateRange(1, 10)]
        [int]$MaxAlternates = 3,

        [Parameter()]
        [switch]$TestSession,

        [Parameter()]
        [pscredential]$Credential,

        [Parameter()]
        [switch]$UseSSL,

        [Parameter()]
        [ValidateSet('Default', 'Basic', 'Negotiate', 'NegotiateWithImplicitCredential', 'Credssp', 'Digest', 'Kerberos')]
        [string]$Authentication = 'Default'
    )

    process {
        Write-Verbose "Resolving school server for site: $SiteCode"

        # Build list of server numbers to test
        if (-not $ServerNumbers) {
            $ServerNumbers = @(10)
        }

        if ($TestAlternates -and -not $PSBoundParameters.ContainsKey('ServerNumbers')) {
            # Add alternate RSAT-capable servers (11, 12, etc.)
            for ($i = 1; $i -lt $MaxAlternates; $i++) {
                $ServerNumbers += (10 + $i)
            }
        }

        $ServerNumbers = @($ServerNumbers | Select-Object -Unique)
        Write-Verbose "Testing $($ServerNumbers.Count) server number(s)"

        # Test each server
        foreach ($serverNum in $ServerNumbers) {
            $serverNameParams = @{
                SiteCode     = $SiteCode
                ServerNumber = $serverNum
            }

            if ($SiteColour) {
                $serverNameParams.SiteColour = $SiteColour
            }

            $serverName = Get-DoeSchoolServerName @serverNameParams
            Write-Verbose "Testing server: $serverName"

            # Build test parameters
            $testParams = @{
                ComputerName = $serverName
                UseSSL       = $UseSSL
            }

            if ($TestSession) {
                $testParams.TestSession = $true
            }

            if ($Credential) {
                $testParams.Credential = $Credential
            }

            if ($Authentication -ne 'Default') {
                $testParams.Authentication = $Authentication
            }

            # Test connectivity
            $testResult = Test-DoESchoolServerConnection @testParams

            if ($testResult.Success) {
                # Server found and accessible
                Write-Verbose "Server found: $serverName"

                $result = [PSCustomObject]@{
                    SiteCode     = $SiteCode
                    SiteColour   = $SiteColour
                    ComputerName = $serverName
                    ServerNumber = $serverNum
                    Success      = $true
                    TestResult   = $testResult
                    Message      = "Server $serverName is accessible"
                }

                return $result
            }
            else {
                Write-Verbose "Server $serverName is not accessible: $($testResult.Message)"
            }
        }

        # No server found
        Write-Warning "No accessible server found for site $SiteCode"

        $result = [PSCustomObject]@{
            SiteCode     = $SiteCode
            SiteColour   = $SiteColour
            ComputerName = $null
            ServerNumber = $null
            Success      = $false
            TestResult   = $null
            Message      = "No accessible server found for site $SiteCode"
        }

        return $result
    }
}
