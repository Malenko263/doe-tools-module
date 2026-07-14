function Write-DoELog {
    <#
    .SYNOPSIS
    Writes a log entry for DoE administrative actions.

    .DESCRIPTION
    Internal logging function for recording administrative actions, errors, and audit events.
    Logs can be written to a file, event log, or both depending on configuration.

    .PARAMETER Message
    The log message to write.

    .PARAMETER Level
    The severity level of the log entry. Valid values are: Info, Warning, Error, Verbose.

    .PARAMETER Category
    The category of the log entry (e.g., 'RemoteSession', 'ADOperation', 'Configuration').

    .PARAMETER LogPath
    Optional path to a log file. If not specified, uses the module's default log location.

    .EXAMPLE
    Write-DoELog -Message "Remote session created to E5363S01SV010" -Level Info -Category RemoteSession

    Writes an informational log entry about a remote session.

    .NOTES
    This is an internal function and should not be called directly by users.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [Parameter()]
        [ValidateSet('Info', 'Warning', 'Error', 'Verbose')]
        [string]$Level = 'Info',

        [Parameter()]
        [string]$Category = 'General',

        [Parameter()]
        [string]$LogPath
    )

    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $logEntry = "[$timestamp] [$Level] [$Category] $Message"

    # Write to verbose stream if verbose logging is enabled
    if ($Level -eq 'Verbose') {
        Write-Verbose $Message
    }

    # Write to warning stream for warnings
    if ($Level -eq 'Warning') {
        Write-Warning $Message
    }

    # Write to error stream for errors (but don't throw)
    if ($Level -eq 'Error') {
        Write-Error $Message -ErrorAction Continue
    }

    # Write to log file if path is specified
    if ($LogPath) {
        try {
            # Ensure log directory exists
            $logDir = Split-Path -Path $LogPath -Parent
            if ($logDir -and -not (Test-Path -Path $logDir)) {
                New-Item -Path $logDir -ItemType Directory -Force | Out-Null
            }

            # Append to log file
            Add-Content -Path $LogPath -Value $logEntry -ErrorAction Stop
        }
        catch {
            Write-Warning "Failed to write to log file: $_"
        }
    }
}
