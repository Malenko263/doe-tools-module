function Remove-DoERemoteSession {
    <#
    .SYNOPSIS
    Removes a PowerShell remoting session to a DoE school server.

    .DESCRIPTION
    Cleanly closes and removes PowerShell remoting sessions created by New-DoERemoteSession.
    Can remove sessions by session object, session name, computer name, or all DoE sessions.

    .PARAMETER Session
    The PowerShell session object to remove.

    .PARAMETER SessionName
    The name of the session to remove.

    .PARAMETER ComputerName
    Remove all sessions to the specified computer.

    .PARAMETER All
    Remove all active DoE remote sessions.

    .EXAMPLE
    Remove-DoERemoteSession -Session $session

    Removes a specific session object.

    .EXAMPLE
    Remove-DoERemoteSession -SessionName "DoE-E5363S01SV010"

    Removes a session by name.

    .EXAMPLE
    Remove-DoERemoteSession -ComputerName "E5363S01SV010"

    Removes all sessions to the specified server.

    .EXAMPLE
    Remove-DoERemoteSession -All

    Removes all DoE remote sessions.

    .OUTPUTS
    None

    .NOTES
    Sessions should be removed when no longer needed to free up resources.
    #>
    [CmdletBinding(DefaultParameterSetName = 'BySession', SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, ParameterSetName = 'BySession', ValueFromPipeline, Position = 0)]
        [System.Management.Automation.Runspaces.PSSession]$Session,

        [Parameter(Mandatory, ParameterSetName = 'ByName')]
        [string]$SessionName,

        [Parameter(Mandatory, ParameterSetName = 'ByComputerName')]
        [string]$ComputerName,

        [Parameter(Mandatory, ParameterSetName = 'All')]
        [switch]$All
    )

    process {
        $sessionsToRemove = @()

        switch ($PSCmdlet.ParameterSetName) {
            'BySession' {
                $sessionsToRemove = @($Session)
            }

            'ByName' {
                $sessionsToRemove = @(Get-PSSession -Name $SessionName -ErrorAction SilentlyContinue)
                if ($sessionsToRemove.Count -eq 0) {
                    Write-Warning "No session found with name: $SessionName"
                    return
                }
            }

            'ByComputerName' {
                $sessionsToRemove = @(Get-PSSession -ComputerName $ComputerName -ErrorAction SilentlyContinue)
                if ($sessionsToRemove.Count -eq 0) {
                    Write-Warning "No sessions found for computer: $ComputerName"
                    return
                }
            }

            'All' {
                # Get all sessions with DoE naming pattern or all sessions
                $allSessions = Get-PSSession -ErrorAction SilentlyContinue
                $sessionsToRemove = @($allSessions | Where-Object { $_.Name -like 'DoE-*' -or $_.ConfigurationName -eq 'DoE.Tools' })

                if ($sessionsToRemove.Count -eq 0) {
                    Write-Warning "No DoE remote sessions found"
                    return
                }
            }
        }

        # Remove each session
        foreach ($sessionToRemove in $sessionsToRemove) {
            if ($PSCmdlet.ShouldProcess($sessionToRemove.ComputerName, "Remove PowerShell session '$($sessionToRemove.Name)'")) {
                try {
                    Write-Verbose "Removing session: $($sessionToRemove.Name) to $($sessionToRemove.ComputerName)"

                    Remove-PSSession -Session $sessionToRemove -ErrorAction Stop

                    Write-Host "Removed session: $($sessionToRemove.Name)" -ForegroundColor Green

                    # Log the session removal
                    $config = Get-DoeModuleConfiguration
                    if ($config.EnableLogging) {
                        $logMessage = "Remote session removed: $($sessionToRemove.ComputerName) (Session: $($sessionToRemove.Name))"
                        Write-DoELog -Message $logMessage -Level Info -Category 'RemoteSession' -LogPath $config.LogPath
                    }
                }
                catch {
                    Write-Error "Failed to remove session $($sessionToRemove.Name): $_"

                    # Log the failure
                    $config = Get-DoeModuleConfiguration
                    if ($config.EnableLogging) {
                        $logMessage = "Failed to remove session: $($sessionToRemove.Name) - $_"
                        Write-DoELog -Message $logMessage -Level Error -Category 'RemoteSession' -LogPath $config.LogPath
                    }
                }
            }
        }
    }
}
