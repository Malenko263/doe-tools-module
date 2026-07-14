function Get-DoEEnvironment {
    <#
    .SYNOPSIS
    Gets information about the current DoE.Tools execution environment.

    .DESCRIPTION
    Detects and returns information about the current execution environment including:
    - Operating system (Windows, macOS, Linux)
    - PowerShell edition (Core or Desktop)
    - PowerShell version
    - RSAT availability
    - Recommended execution method (Local or Remote)

    This function helps determine whether RSAT commands can run locally or need to be
    executed remotely via PowerShell remoting.

    .EXAMPLE
    Get-DoEEnvironment

    Returns an object with environment details.

    .EXAMPLE
    $env = Get-DoEEnvironment
    if ($env.RSATAvailable) {
        Write-Host "RSAT is available - can run commands locally"
    }

    Checks if RSAT is available for local execution.

    .OUTPUTS
    PSCustomObject
    Returns an object with the following properties:
    - OperatingSystem: The operating system name
    - IsWindows: Boolean indicating if running on Windows
    - IsMacOS: Boolean indicating if running on macOS
    - IsLinux: Boolean indicating if running on Linux
    - PSEdition: PowerShell edition (Core or Desktop)
    - PSVersion: PowerShell version number
    - RSATAvailable: Boolean indicating if RSAT modules are available locally
    - RecommendedMethod: Recommended execution method (Local or Remote)

    .NOTES
    This function is cross-platform compatible and works on PowerShell 5.1+ and PowerShell Core.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    # Determine operating system
    # In Windows PowerShell 5.1, $IsWindows, $IsMacOS, and $IsLinux don't exist
    $isWindows = if ($PSVersionTable.PSEdition -eq 'Desktop') {
        $true
    }
    else {
        if (Get-Variable -Name 'IsWindows' -ErrorAction SilentlyContinue) {
            $IsWindows
        }
        else {
            $false
        }
    }

    $isMacOS = if ($PSVersionTable.PSEdition -eq 'Desktop') {
        $false
    }
    else {
        if (Get-Variable -Name 'IsMacOS' -ErrorAction SilentlyContinue) {
            $IsMacOS
        }
        else {
            $false
        }
    }

    $isLinux = if ($PSVersionTable.PSEdition -eq 'Desktop') {
        $false
    }
    else {
        if (Get-Variable -Name 'IsLinux' -ErrorAction SilentlyContinue) {
            $IsLinux
        }
        else {
            $false
        }
    }

    # Determine OS name
    $osName = if ($isWindows) {
        'Windows'
    }
    elseif ($isMacOS) {
        'macOS'
    }
    elseif ($isLinux) {
        'Linux'
    }
    else {
        'Unknown'
    }

    # Check RSAT availability
    $rsatAvailable = Test-DoERSATAvailability -ModuleName 'ActiveDirectory'

    # Determine recommended execution method
    $recommendedMethod = if ($rsatAvailable) {
        'Local'
    }
    else {
        'Remote'
    }

    # Build environment object
    $environment = [PSCustomObject]@{
        OperatingSystem    = $osName
        IsWindows          = $isWindows
        IsMacOS            = $isMacOS
        IsLinux            = $isLinux
        PSEdition          = $PSVersionTable.PSEdition
        PSVersion          = $PSVersionTable.PSVersion
        RSATAvailable      = $rsatAvailable
        RecommendedMethod  = $recommendedMethod
    }

    Write-Verbose "Environment: OS=$osName, PS=$($PSVersionTable.PSVersion), RSAT=$rsatAvailable"

    return $environment
}
