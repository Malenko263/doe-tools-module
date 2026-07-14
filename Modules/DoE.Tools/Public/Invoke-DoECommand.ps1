function Invoke-DoECommand {
    <#
    .SYNOPSIS
    Executes a PowerShell command locally or on a remote DoE school server.

    .DESCRIPTION
    Intelligently executes PowerShell commands either locally (if RSAT is available) or
    remotely on a school server via PowerShell remoting. This function automatically:
    - Detects if RSAT modules are available locally
    - Creates remote sessions when needed
    - Executes the command in the appropriate context
    - Handles errors and logging

    This is the primary function for executing Active Directory and other RSAT-dependent
    commands in a cross-platform manner.

    .PARAMETER ScriptBlock
    The script block to execute. This should contain the PowerShell commands to run.

    .PARAMETER ComputerName
    The name or IP address of the school server for remote execution.

    .PARAMETER SiteCode
    The school site code. If specified, the server name will be resolved automatically.

    .PARAMETER SiteColour
    The site colour/domain for the school server. When used with -SiteCode, remote
    execution targets the fully-qualified DNS name in that colour domain.

    .PARAMETER ServerNumber
    The school server number to target when using -SiteCode. Defaults to 10 because
    RSAT-capable school servers are expected to be SV010 or above.

    .PARAMETER Credential
    Credentials to use for remote connection. If not specified, uses current credentials.
    For cross-domain access, enter the username as Domain\UserName or a UPN when
    prompted by Get-Credential. Supplying credentials forces remote execution so the
    credentials are not silently ignored by local RSAT execution.

    .PARAMETER Session
    An existing PowerShell session to reuse. If not provided, a new session will be created.

    .PARAMETER ArgumentList
    Arguments to pass to the script block.

    .PARAMETER ModulesToImport
    Array of module names to import in the remote session before executing the command.
    Default: 'ActiveDirectory'

    .PARAMETER ForceRemote
    Force remote execution even if RSAT is available locally.

    .PARAMETER UseSSL
    Use SSL (HTTPS/port 5986) when creating a remote session.

    .PARAMETER Authentication
    Authentication mechanism to use when creating a remote session.

    .EXAMPLE
    Invoke-DoECommand -SiteCode "E5363S01" -ScriptBlock { Get-ADComputer -Filter * }

    Executes an Active Directory query against the school's domain, automatically choosing
    local or remote execution.

    .EXAMPLE
    $searchBase = "OU=School Managed,OU=Computers,OU=E5363S01,OU=Schools,DC=Red,DC=Schools,DC=internal"
    $cred = Get-Credential -UserName "Blue\username"
    Invoke-DoECommand -SiteCode "E5363S01" -SiteColour "Red" -ServerNumber 11 -Credential $cred -Authentication Negotiate -ScriptBlock {
        param($sb)
        Get-ADComputer -Filter * -SearchBase $sb
    } -ArgumentList $searchBase

    Passes arguments to the script block and uses Blue domain credentials against the Red domain.

    .EXAMPLE
    $session = New-DoERemoteSession -SiteCode "E5363S01"
    Invoke-DoECommand -Session $session -ScriptBlock { Get-ADUser -Filter * }
    Remove-DoERemoteSession -Session $session

    Reuses an existing session for multiple commands.

    .OUTPUTS
    System.Object
    Returns the output from the executed script block.

    .NOTES
    When running remotely, only the script block result is returned (deserialized objects).
    Some object types may lose methods when deserialized from remote sessions.
    #>
    [CmdletBinding(DefaultParameterSetName = 'BySiteCode')]
    param(
        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [Parameter(Mandatory, ParameterSetName = 'ByComputerName')]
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

        [Parameter(ParameterSetName = 'ByComputerName')]
        [Parameter(ParameterSetName = 'BySiteCode')]
        [pscredential]$Credential,

        [Parameter(Mandatory, ParameterSetName = 'BySession')]
        [System.Management.Automation.Runspaces.PSSession]$Session,

        [Parameter()]
        [object[]]$ArgumentList,

        [Parameter()]
        [string[]]$ModulesToImport = @('ActiveDirectory'),

        [Parameter()]
        [switch]$ForceRemote,

        [Parameter()]
        [switch]$UseSSL,

        [Parameter()]
        [ValidateSet('Default', 'Basic', 'Negotiate', 'NegotiateWithImplicitCredential', 'Credssp', 'Digest', 'Kerberos')]
        [string]$Authentication = 'Default'
    )

    # Get environment information
    $environment = Get-DoEEnvironment

    # Determine execution method
    $executeLocally = $false

    if ($PSCmdlet.ParameterSetName -eq 'BySession') {
        # Session provided - always use remote
        $executeLocally = $false
        Write-Verbose "Using provided session for remote execution"
    }
    elseif ($ForceRemote) {
        $executeLocally = $false
        Write-Verbose "ForceRemote specified - using remote execution"
    }
    elseif ($Credential) {
        $executeLocally = $false
        Write-Verbose "Credential supplied - using remote execution"
    }
    elseif ($environment.RSATAvailable) {
        $executeLocally = $true
        Write-Verbose "RSAT available locally - using local execution"
    }
    else {
        $executeLocally = $false
        Write-Verbose "RSAT not available - using remote execution"
    }

    # Execute locally if possible and allowed
    if ($executeLocally) {
        Write-Verbose "Executing command locally"

        try {
            # Import required modules
            foreach ($moduleName in $ModulesToImport) {
                if (-not (Get-Module -Name $moduleName)) {
                    Import-Module -Name $moduleName -ErrorAction Stop
                    Write-Verbose "Imported module: $moduleName"
                }
            }

            # Execute the script block locally
            if ($ArgumentList) {
                $result = & $ScriptBlock @ArgumentList
            }
            else {
                $result = & $ScriptBlock
            }

            return $result
        }
        catch {
            Write-Error "Local command execution failed: $_"
            throw
        }
    }
    else {
        # Execute remotely
        Write-Verbose "Executing command remotely"

        $ownSession = $false

        try {
            # Create session if not provided
            if ($PSCmdlet.ParameterSetName -ne 'BySession') {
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

                # Create new session
                $sessionParams = @{
                    ComputerName = $ComputerName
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

                $Session = New-DoERemoteSession @sessionParams
                $ownSession = $true
            }

            # Build Invoke-Command parameters
            $invokeParams = @{
                Session     = $Session
                ScriptBlock = $ScriptBlock
                ErrorAction = 'Stop'
            }

            if ($ArgumentList) {
                $invokeParams.ArgumentList = $ArgumentList
            }

            # Import modules in remote session if needed
            if ($ModulesToImport) {
                foreach ($moduleName in $ModulesToImport) {
                    Write-Verbose "Importing module in remote session: $moduleName"
                    Invoke-Command -Session $Session -ScriptBlock {
                        param($modName)
                        Import-Module -Name $modName -ErrorAction Stop
                    } -ArgumentList $moduleName -ErrorAction Stop
                }
            }

            # Execute the command
            Write-Verbose "Invoking command on $($Session.ComputerName)"
            $result = Invoke-Command @invokeParams

            return $result
        }
        catch {
            Write-Error "Remote command execution failed: $_"
            throw
        }
        finally {
            # Clean up session if we created it
            if ($ownSession -and $Session) {
                Write-Verbose "Cleaning up remote session"
                Remove-DoERemoteSession -Session $Session
            }
        }
    }
}
