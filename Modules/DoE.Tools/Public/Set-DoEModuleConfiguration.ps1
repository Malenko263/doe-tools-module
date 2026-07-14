function Set-DoEModuleConfiguration {
    <#
    .SYNOPSIS
    Sets DoE.Tools module configuration values.

    .DESCRIPTION
    Updates the module configuration settings and saves them to the user's profile.
    Configuration persists across PowerShell sessions.

    If the configuration file doesn't exist, it will be created.

    .PARAMETER DefaultServerNumber
    The default RSAT-capable server number to use when resolving school servers (10-999).

    .PARAMETER LogPath
    Path where log files should be written.

    .PARAMETER EnableLogging
    Enable or disable logging of administrative actions.

    .PARAMETER DefaultTimeout
    Default timeout in seconds for remote operations.

    .PARAMETER ConfigPath
    Optional path to a custom configuration file. If not specified, uses the default
    location in the user's profile directory.

    .EXAMPLE
    Set-DoEModuleConfiguration -EnableLogging $true

    Enables logging with default log path.

    .EXAMPLE
    Set-DoEModuleConfiguration -DefaultServerNumber 10 -EnableLogging $true -LogPath "C:\Logs\DoE.log"

    Sets multiple configuration values at once.

    .EXAMPLE
    Set-DoEModuleConfiguration -DefaultTimeout 600

    Sets the default timeout to 10 minutes.

    .OUTPUTS
    PSCustomObject
    Returns the updated configuration object.

    .NOTES
    Configuration is stored as JSON in the user's profile directory.
    Default location: $HOME/.DoETools/config.json
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([PSCustomObject])]
    param(
        [Parameter()]
        [ValidateRange(10, 999)]
        [int]$DefaultServerNumber,

        [Parameter()]
        [string]$LogPath,

        [Parameter()]
        [bool]$EnableLogging,

        [Parameter()]
        [ValidateRange(1, 3600)]
        [int]$DefaultTimeout,

        [Parameter()]
        [string]$ConfigPath
    )

    # Get current configuration
    $config = if ($ConfigPath) {
        Get-DoeModuleConfiguration -ConfigPath $ConfigPath
    }
    else {
        Get-DoeModuleConfiguration
    }

    # Update specified values
    $changed = $false

    if ($PSBoundParameters.ContainsKey('DefaultServerNumber')) {
        $config.DefaultServerNumber = $DefaultServerNumber
        $changed = $true
        Write-Verbose "Set DefaultServerNumber = $DefaultServerNumber"
    }

    if ($PSBoundParameters.ContainsKey('LogPath')) {
        $config.LogPath = $LogPath
        $changed = $true
        Write-Verbose "Set LogPath = $LogPath"
    }

    if ($PSBoundParameters.ContainsKey('EnableLogging')) {
        $config.EnableLogging = $EnableLogging
        $changed = $true
        Write-Verbose "Set EnableLogging = $EnableLogging"
    }

    if ($PSBoundParameters.ContainsKey('DefaultTimeout')) {
        $config.DefaultTimeout = $DefaultTimeout
        $changed = $true
        Write-Verbose "Set DefaultTimeout = $DefaultTimeout"
    }

    if (-not $changed) {
        Write-Warning "No configuration values were changed"
        return $config
    }

    # Save configuration
    $configFilePath = $config.ConfigPath

    if ($PSCmdlet.ShouldProcess($configFilePath, "Save module configuration")) {
        try {
            # Ensure directory exists
            $configDir = Split-Path -Path $configFilePath -Parent
            if (-not (Test-Path -Path $configDir)) {
                New-Item -Path $configDir -ItemType Directory -Force | Out-Null
                Write-Verbose "Created configuration directory: $configDir"
            }

            # Create configuration object without ConfigPath property
            $configToSave = [PSCustomObject]@{
                DefaultServerNumber = $config.DefaultServerNumber
                LogPath            = $config.LogPath
                EnableLogging      = $config.EnableLogging
                DefaultTimeout     = $config.DefaultTimeout
            }

            # Convert to JSON and save
            $configJson = $configToSave | ConvertTo-Json -Depth 10
            $configJson | Set-Content -Path $configFilePath -Force -ErrorAction Stop

            Write-Verbose "Configuration saved to: $configFilePath"
            Write-Host "Module configuration updated successfully" -ForegroundColor Green
        }
        catch {
            Write-Error "Failed to save configuration: $_"
            throw
        }
    }

    return $config
}
