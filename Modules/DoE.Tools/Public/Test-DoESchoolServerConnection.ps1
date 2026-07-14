function Test-DoESchoolServerConnection {
    <#
    .SYNOPSIS
    Tests connectivity to a DoE school server.

    .DESCRIPTION
    Tests network connectivity and PowerShell remoting availability to a specified
    school server. This function helps verify that remote operations can be performed
    before attempting to create a session or execute commands.

    The function performs the following tests:
    - Network ping (ICMP) test
    - WinRM/PowerShell remoting port connectivity (TCP 5985/5986)
    - Optional PowerShell session test

    .PARAMETER ComputerName
    The name or IP address of the school server to test.

    .PARAMETER SiteCode
    The school site code. If specified, the server name will be resolved automatically.

    .PARAMETER SiteColour
    The site colour/domain for the school server. When used with -SiteCode, the
    server is tested using its fully-qualified DNS name.

    .PARAMETER ServerNumber
    The school server number to test when using -SiteCode. Defaults to 10 because
    RSAT-capable school servers are expected to be SV010 or above.

    .PARAMETER TestSession
    If specified, attempts to create a test PowerShell session to verify full remoting capability.

    .PARAMETER Credential
    Credentials to use for the session test. Only used when -TestSession is specified.

    .PARAMETER UseSSL
    Test HTTPS WinRM on port 5986 and use SSL for session creation.

    .PARAMETER Authentication
    Authentication mechanism to use for the session test. This is useful for cross-domain
    remoting where Default authentication is not appropriate.

    .EXAMPLE
    Test-DoESchoolServerConnection -ComputerName "E5363S01SV010"

    Tests basic connectivity to the specified server.

    .EXAMPLE
    Test-DoESchoolServerConnection -SiteCode "E5363S01" -TestSession

    Resolves the server name from the site code and performs a full session test.

    .EXAMPLE
    $cred = Get-Credential -UserName "Blue\username"
    Test-DoESchoolServerConnection -SiteCode "E5363S01" -SiteColour "Red" -ServerNumber 11 -TestSession -Credential $cred -Authentication Negotiate

    Tests remoting to the Red domain school server using Blue domain credentials.

    .EXAMPLE
    $result = Test-DoESchoolServerConnection -ComputerName "E5363S01SV010"
    if ($result.Success) {
        Write-Host "Server is accessible"
    }

    Tests connectivity and checks the result.

    .OUTPUTS
    PSCustomObject
    Returns an object with the following properties:
    - ComputerName: The server name tested
    - PingSuccess: Boolean indicating if ping succeeded
    - PortOpen: Boolean indicating if WinRM port is accessible
    - SessionTest: Boolean indicating if session test succeeded (null if not tested)
    - Success: Overall success status
    - Message: Descriptive message about the test result

    .NOTES
    Network connectivity is required for this function to work.
    PowerShell remoting must be enabled on the target server.
    #>
    [CmdletBinding(DefaultParameterSetName = 'ByComputerName')]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory, ParameterSetName = 'ByComputerName', Position = 0)]
        [string]$ComputerName,

        [Parameter(Mandatory, ParameterSetName = 'BySiteCode')]
        [ValidateScript({
            if (Test-DoESiteCode -SiteCode $_) {
                $true
            }
            else {
                throw "Invalid site code format. Expected format: E####S0#"
            }
        })]
        [string]$SiteCode,

        [Parameter(ParameterSetName = 'BySiteCode')]
        [ValidateScript({
            if (Test-DoESiteColour -SiteColour $_) {
                $true
            }
            else {
                throw "Invalid site colour. Valid colours: Red, Orange, Yellow, Green, Blue, Indigo, Violet"
            }
        })]
        [string]$SiteColour,

        [Parameter(ParameterSetName = 'BySiteCode')]
        [ValidateRange(1, 999)]
        [int]$ServerNumber = 10,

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

    # Resolve computer name from site code if needed
    if ($PSCmdlet.ParameterSetName -eq 'BySiteCode') {
        $serverNameParams = @{
            SiteCode     = $SiteCode
            ServerNumber = $ServerNumber
        }

        if ($SiteColour) {
            $serverNameParams.SiteColour = $SiteColour
        }

        $ComputerName = Get-DoeSchoolServerName @serverNameParams
        Write-Verbose "Resolved server name: $ComputerName"
    }

    $winRmPort = if ($UseSSL) { 5986 } else { 5985 }

    $result = [PSCustomObject]@{
        ComputerName = $ComputerName
        PingSuccess  = $false
        PortOpen     = $false
        Port         = $winRmPort
        UseSSL       = [bool]$UseSSL
        SessionTest  = $null
        Success      = $false
        Message      = ''
    }

    # Test 1: Ping
    Write-Verbose "Testing ping to $ComputerName"
    try {
        $ping = Test-Connection -ComputerName $ComputerName -Count 1 -Quiet -ErrorAction Stop
        $result.PingSuccess = $ping

        if ($ping) {
            Write-Verbose "Ping successful"
        }
        else {
            Write-Verbose "Ping failed"
            $result.Message = "Server is not responding to ping"
            return $result
        }
    }
    catch {
        Write-Verbose "Ping test error: $_"
        $result.Message = "Ping test failed: $_"
        return $result
    }

    # Test 2: WinRM port (5985 for HTTP, 5986 for HTTPS)
    Write-Verbose "Testing WinRM port $winRmPort connectivity"
    try {
        $tcpClient = New-Object System.Net.Sockets.TcpClient
        $connect = $tcpClient.BeginConnect($ComputerName, $winRmPort, $null, $null)
        $wait = $connect.AsyncWaitHandle.WaitOne(3000, $false)

        if ($wait) {
            $tcpClient.EndConnect($connect)
            $result.PortOpen = $true
            Write-Verbose "WinRM port $winRmPort is open"
        }
        else {
            Write-Verbose "WinRM port $winRmPort is not accessible"
            $result.Message = "WinRM port $winRmPort is not accessible"
        }

        $tcpClient.Close()
    }
    catch {
        Write-Verbose "Port test error: $_"
        $result.PortOpen = $false
        $result.Message = "Failed to test WinRM port: $_"
    }

    # Test 3: Session test (optional)
    if ($TestSession -and $result.PortOpen) {
        Write-Verbose "Testing PowerShell session creation"
        try {
            $sessionParams = @{
                ComputerName = $ComputerName
                ErrorAction  = 'Stop'
            }

            if ($Credential) {
                $sessionParams.Credential = $Credential
            }

            if ($UseSSL) {
                $sessionParams.UseSSL = $true
            }

            if ($Authentication -ne 'Default') {
                $sessionParams.Authentication = $Authentication
            }

            $testSession = New-PSSession @sessionParams

            if ($testSession) {
                $result.SessionTest = $true
                Write-Verbose "Session test successful"
                Remove-PSSession -Session $testSession -ErrorAction SilentlyContinue
            }
        }
        catch {
            Write-Verbose "Session test failed: $_"
            $result.SessionTest = $false
            $result.Message = "Session test failed: $_"
        }
    }

    # Determine overall success
    if ($TestSession) {
        $result.Success = $result.PingSuccess -and $result.PortOpen -and $result.SessionTest
    }
    else {
        $result.Success = $result.PingSuccess -and $result.PortOpen
    }

    if ($result.Success -and [string]::IsNullOrEmpty($result.Message)) {
        $result.Message = "Server is accessible and ready for remote operations"
    }

    return $result
}
