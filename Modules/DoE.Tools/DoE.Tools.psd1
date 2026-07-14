@{
    # Script module or binary module file associated with this manifest
    RootModule = 'DoE.Tools.psm1'

    # Version number of this module
    ModuleVersion = '0.1.0'

    # Supported PSEditions
    CompatiblePSEditions = @('Core', 'Desktop')

    # ID used to uniquely identify this module
    GUID = 'a7f3e8d1-4c2b-4f9a-8e3d-1a5c7b9e2f4d'

    # Author of this module
    Author = 'DoE IT Administration'

    # Company or vendor of this module
    CompanyName = 'Department of Education'

    # Copyright statement for this module
    Copyright = '(c) 2026. All rights reserved.'

    # Description of the functionality provided by this module
    Description = 'A cross-platform PowerShell module for performing common Department of Education school IT administration tasks including device management, Active Directory administration, reporting, and troubleshooting.'

    # Minimum version of the PowerShell engine required by this module
    PowerShellVersion = '5.1'

    # Functions to export from this module, for best performance, do not use wildcards and do not delete the entry
    # Use an empty array if there are no functions to export
    FunctionsToExport = @(
        'Get-DoEComputer',
        'Get-DoEEnvironment',
        'Get-DoEIntuneDevice',
        'Get-DoeModuleConfiguration',
        'Get-DoESchoolSearchBase',
        'Get-DoeSchoolServerName',
        'Invoke-DoECommand',
        'New-DoERemoteSession',
        'Remove-DoEAutopilotDevice',
        'Remove-DoEDeviceEnrollment',
        'Remove-DoEIntuneDevice',
        'Remove-DoERemoteSession',
        'Resolve-DoESchoolServer',
        'Set-DoEModuleConfiguration',
        'Test-DoESchoolServerConnection',
        'Test-DoESiteCode'
    )

    # Cmdlets to export from this module, for best performance, do not use wildcards and do not delete the entry
    CmdletsToExport = @()

    # Variables to export from this module
    VariablesToExport = @()

    # Aliases to export from this module, for best performance, do not use wildcards and do not delete the entry
    AliasesToExport = @()

    # Private data to pass to the module specified in RootModule/ModuleToProcess
    PrivateData = @{
        PSData = @{
            # Tags applied to this module for discovery in online galleries
            Tags = @('DoE', 'Education', 'ActiveDirectory', 'Administration', 'RSAT', 'Intune', 'MicrosoftGraph', 'CrossPlatform', 'macOS', 'Windows')

            # A URL to the license for this module
            # LicenseUri = ''

            # A URL to the main website for this project
            # ProjectUri = ''

            # ReleaseNotes of this module
            ReleaseNotes = @'
## 0.1.0 - Initial Development

- Module infrastructure established
- Function framework defined
- Support for PowerShell 7 and Windows PowerShell 5.1
- Cross-platform design (macOS and Windows)
- Remote session management for RSAT operations
- Intune managed device lookup via Microsoft Graph
- Intune device retirement workflow (remove from Intune and Autopilot)
- Default server number set to SV010 (first RSAT-capable server)
'@
        }
    }
}
