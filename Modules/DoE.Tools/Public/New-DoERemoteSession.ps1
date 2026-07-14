function New-DoERemoteSession {
    <#
    .SYNOPSIS
    Creates a PowerShell remoting session to a DoE school server.

    .DESCRIPTION
    Establishes a PowerShell remoting session to a school server for executing RSAT
    commands and administrative tasks remotely. The session can be reused for multiple
    operations to improve performance.

    The function automatically resolves the server name from a site code if provided,
    tests connectivity before attempting to create the session, and stores the session
    for later reuse.

    .PARAMETER ComputerName
    The name or IP address of the school server.

    .PARAMETER SiteCode
    The school site code. If specified, the server name will be resolved automatically.

    .PARAMETER SiteColour
    The site colour/domain for the school server. When used with -SiteCode, the
    session targets the fully-qualified DNS name in that colour domain.

    .PARAMETER ServerNumber
    The school server number to connect to when using -SiteCode. Defaults to 10 because
    RSAT-capable school servers are expected to be SV010 or above.

    .PARAMETER Credential
    Credentials to use for the remote connection. If not specified, uses the current
    user's credentials. For cross-domain access, enter the username as Domain\UserName
    or a UPN when prompted by Get-Credential.

    .PARAMETER UseSSL
    Use SSL (HTTPS/port 5986) for the connection instead of HTTP (port 5985).

    .PARAMETER Authentication
    Authentication mechanism to use for PowerShell remoting.

    .PARAMETER SessionName
    Optional name for the session. If not specified, a default name will be generated.

    .PARAMETER Force
    Skip connectivity tests and attempt to create the session immediately.

    .EXAMPLE
    New-DoERemoteSession -ComputerName "E5363S01SV010"

    Creates a session to the specified server using current credentials.

    .EXAMPLE
    $cred = Get-Credential
    New-DoERemoteSession -SiteCode "E5363S01" -Credential $cred

    Creates a session to the default RSAT-capable school server using provided credentials.

    .EXAMPLE
    $cred = Get-Credential -UserName "Blue\username"
    New-DoERemoteSession -SiteCode "E5363S01" -SiteColour "Red" -ServerNumber 11 -Credential $cred -Authentication Negotiate

    Creates a cross-domain session to the Red domain school server using Blue domain credentials.

    .EXAMPLE
    $session = New-DoERemoteSession -SiteCode "E5363S01" -SessionName "School01"
    Invoke-Command -Session $session -ScriptBlock { Get-ADComputer -Filter * }

    Creates a named session and uses it to run an Active Directory query.

    .OUTPUTS
    System.Management.Automation.Runspaces.PSSession
    Returns the created PowerShell session object.

    .NOTES
    PowerShell remoting must be enabled on the target server.
    The session should be removed when no longer needed using Remove-DoERemoteSession.
    #>
    [CmdletBinding(DefaultParameterSetName = 'ByComputerName', SupportsShouldProcess)]
    [OutputType([System.Management.Automation.Runspaces.PSSession])]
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
        [ValidateRange(10, 999)]
        [int]$ServerNumber = 10,

        [Parameter()]
        [pscredential]$Credential,

        [Parameter()]
        [switch]$UseSSL,

        [Parameter()]
        [ValidateSet('Default', 'Basic', 'Negotiate', 'NegotiateWithImplicitCredential', 'Credssp', 'Digest', 'Kerberos')]
        [string]$Authentication = 'Default',

        [Parameter()]
        [string]$SessionName,

        [Parameter()]
        [switch]$Force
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

    # Generate session name if not provided
    if (-not $SessionName) {
        $SessionName = "DoE-$ComputerName-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    }

    # Test connectivity unless -Force is specified
    if (-not $Force) {
        Write-Verbose "Testing connectivity to $ComputerName"
        $testParams = @{
            ComputerName = $ComputerName
            TestSession  = $false
            UseSSL       = $UseSSL
        }

        $connectionTest = Test-DoESchoolServerConnection @testParams

        if (-not $connectionTest.Success) {
            $errorMsg = "Cannot connect to $ComputerName : $($connectionTest.Message)"
            Write-Error $errorMsg
            throw $errorMsg
        }

        Write-Verbose "Connectivity test passed"
    }

    # Build session parameters
    $sessionParams = @{
        ComputerName = $ComputerName
        Name         = $SessionName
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

    # Create the session
    if ($PSCmdlet.ShouldProcess($ComputerName, "Create PowerShell remoting session")) {
        try {
            Write-Verbose "Creating remote session to $ComputerName"

            $session = New-PSSession @sessionParams

            if ($session) {
                Write-Verbose "Session created successfully: $($session.Name) (ID: $($session.Id))"
                Write-Host "Remote session established to $ComputerName" -ForegroundColor Green

                # Log the session creation
                $config = Get-DoeModuleConfiguration
                if ($config.EnableLogging) {
                    $logMessage = "Remote session created: $ComputerName (Session: $SessionName)"
                    Write-DoELog -Message $logMessage -Level Info -Category 'RemoteSession' -LogPath $config.LogPath
                }

                return $session
            }
        }
        catch {
            $errorMsg = "Failed to create remote session to $ComputerName : $_"
            Write-Error $errorMsg

            # Log the failure
            $config = Get-DoeModuleConfiguration
            if ($config.EnableLogging) {
                Write-DoELog -Message $errorMsg -Level Error -Category 'RemoteSession' -LogPath $config.LogPath
            }

            throw
        }
    }
}
