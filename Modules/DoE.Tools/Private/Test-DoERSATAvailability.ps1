function Test-DoERSATAvailability {
    <#
    .SYNOPSIS
    Tests whether RSAT modules are available on the local system.

    .DESCRIPTION
    Internal function that checks if the required Remote Server Administration Tools (RSAT)
    modules are installed and available on the current system. This is used to determine
    whether operations can run locally or need to be executed remotely.

    .PARAMETER ModuleName
    The name of the RSAT module to check for. Defaults to 'ActiveDirectory'.

    .EXAMPLE
    Test-DoERSATAvailability -ModuleName 'ActiveDirectory'

    Returns $true if the ActiveDirectory module is available on the local system.

    .OUTPUTS
    System.Boolean
    Returns $true if the RSAT module is available, $false otherwise.

    .NOTES
    This is an internal function and should not be called directly by users.
    RSAT modules are only available on Windows systems. macOS and Linux systems will always return $false.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter()]
        [string]$ModuleName = 'ActiveDirectory'
    )

    try {
        # Check if we're on Windows
        # $IsWindows is only available in PowerShell Core 6+
        # In Windows PowerShell 5.1, the variable doesn't exist, so we assume Windows
        $isWindowsOS = if ($PSVersionTable.PSEdition -eq 'Desktop') {
            $true
        }
        else {
            # PowerShell Core - use $IsWindows variable
            if (Get-Variable -Name 'IsWindows' -ErrorAction SilentlyContinue) {
                $IsWindows
            }
            else {
                $false
            }
        }

        if (-not $isWindowsOS) {
            Write-Verbose "RSAT modules are not available on non-Windows systems"
            return $false
        }

        # Check if the module is available
        $module = Get-Module -Name $ModuleName -ListAvailable -ErrorAction SilentlyContinue

        if ($module) {
            Write-Verbose "RSAT module '$ModuleName' is available locally"
            return $true
        }
        else {
            Write-Verbose "RSAT module '$ModuleName' is not available locally"
            return $false
        }
    }
    catch {
        Write-Verbose "Error checking RSAT availability: $_"
        return $false
    }
}
