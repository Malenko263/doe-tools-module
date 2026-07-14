function Get-DoeModuleConfiguration {
    <#
    .SYNOPSIS
    Retrieves the current DoE.Tools module configuration.

    .DESCRIPTION
    Gets the module configuration settings stored in the user's profile.
    Configuration includes default settings like preferred server numbers, log paths,
    default site colours, and other user preferences.

    If no configuration file exists, returns default values.

    .PARAMETER ConfigPath
    Optional path to a custom configuration file. If not specified, uses the default
    location in the user's profile directory.

    .EXAMPLE
    Get-DoeModuleConfiguration

    Returns the current module configuration with default values if not configured.

    .EXAMPLE
    $config = Get-DoeModuleConfiguration
    $config.DefaultServerNumber

    Retrieves the configuration and accesses the default server number.

    .OUTPUTS
    PSCustomObject
    Returns an object with the following properties:
    - DefaultServerNumber: Default server number to use for RSAT-capable targets (default: 10)
    - LogPath: Path to the log file
    - EnableLogging: Whether logging is enabled
    - DefaultTimeout: Default timeout for remote operations in seconds
    - ConfigPath: Path to the configuration file

    .NOTES
    Configuration is stored as JSON in the user's profile directory.
    Default location: $HOME/.DoETools/config.json
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter()]
        [string]$ConfigPath
    )

    # Default configuration location
    if (-not $ConfigPath) {
        $configDir = Join-Path -Path $HOME -ChildPath '.DoETools'
        $ConfigPath = Join-Path -Path $configDir -ChildPath 'config.json'
    }

    # Default configuration values
    $defaultConfig = @{
        DefaultServerNumber = 10
        LogPath            = Join-Path -Path $HOME -ChildPath '.DoETools/DoETools.log'
        EnableLogging      = $false
        DefaultTimeout     = 300
    }

    # Try to load configuration from file
    if (Test-Path -Path $ConfigPath) {
        try {
            Write-Verbose "Loading configuration from: $ConfigPath"
            $configJson = Get-Content -Path $ConfigPath -Raw -ErrorAction Stop
            $savedConfig = $configJson | ConvertFrom-Json -ErrorAction Stop

            # Merge with defaults (in case new settings were added)
            foreach ($key in $defaultConfig.Keys) {
                if ($null -eq $savedConfig.$key) {
                    $savedConfig | Add-Member -NotePropertyName $key -NotePropertyValue $defaultConfig[$key] -Force
                }
            }

            # Add config path
            $savedConfig | Add-Member -NotePropertyName 'ConfigPath' -NotePropertyValue $ConfigPath -Force

            Write-Verbose "Configuration loaded successfully"
            return $savedConfig
        }
        catch {
            Write-Warning "Failed to load configuration from $ConfigPath : $_"
            Write-Warning "Using default configuration"
        }
    }
    else {
        Write-Verbose "No configuration file found at: $ConfigPath"
        Write-Verbose "Using default configuration"
    }

    # Return default configuration
    $config = [PSCustomObject]$defaultConfig
    $config | Add-Member -NotePropertyName 'ConfigPath' -NotePropertyValue $ConfigPath

    return $config
}
