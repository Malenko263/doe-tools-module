

# DoE.Tools

A cross-platform PowerShell module for performing common Department of Education school IT administration tasks.

The module is intended to provide reusable functions for device management, Active Directory administration, reporting, troubleshooting and other school support workflows. Device retirement will be one feature of the module rather than its sole purpose.

## Project goals

- Provide consistent PowerShell functions for common school administration tasks.
- Support technicians working from macOS or Windows.
- Support PowerShell 7 as the primary development environment.
- Maintain compatibility with Windows PowerShell 5.1 where practical.
- Allow Active Directory and RSAT operations to run remotely on a Windows school server.
- Allow the same functions to run locally when executed on a Windows computer with RSAT installed.
- Reduce repeated scripts by placing shared logic into a reusable module.
- Include validation, clear errors, logging and safe confirmation controls.

## Supported environments

| Environment | PowerShell | RSAT execution method |
|---|---:|---|
| macOS | PowerShell 7 | Remote Windows PowerShell session |
| Windows | PowerShell 7 | Local RSAT or remote Windows PowerShell session |
| Windows | Windows PowerShell 5.1 | Local RSAT or remote Windows PowerShell session |

macOS cannot install or run the Windows RSAT modules directly. When the module is used from macOS, Active Directory commands must be executed through a remote PowerShell session connected to a Windows server with the required RSAT tools installed.

## Requirements

### Client computer

- PowerShell 7 recommended.
- Windows PowerShell 5.1 supported where practical.
- Network access to the target school server.
- PowerShell remoting access to the target server.
- An account with permission to perform the requested administrative operation.
- Microsoft Graph PowerShell access for Intune queries.

### Remote or local Windows system

- A supported Windows operating system.
- PowerShell remoting enabled when accessed remotely.
- Required RSAT components installed.
- Active Directory PowerShell module available.
- Network access to the relevant Department of Education services and domains.

Example RSAT capability:

```powershell
Get-Module -ListAvailable ActiveDirectory
```

## Module behaviour

Functions that require Windows-only modules should automatically determine whether they can run locally.

When the required RSAT module is unavailable locally, the function should create or use a remote PowerShell session to an appropriate Windows school server and execute the command there.

The intended execution flow is:

```text
macOS or Windows client
        |
        | PowerShell Remoting
        v
Windows school server with RSAT
        |
        v
Active Directory and Department services
```

## School environment conventions

Site codes use the following format:

```text
E####S0#
```

Example:

```text
E5363S01
```

School server names use the site code followed by the server number:

```text
<SiteCode>SV###
```

Example:

```text
E5363S01SV010
```

Fully-qualified server names use the site code, site number, server number and domain:

```text
<SiteCode>SV###.<SiteColour>.schools.internal
```

Example:

```text
E5363S01SV001.red.schools.internal
```

RSAT should only be expected on school servers numbered `SV010` or higher.

Active Directory school computer searches use the following structure:

```text
OU=School Managed,OU=Computers,OU=<SiteCode>,OU=Schools,DC=<SiteColour>,DC=Schools,DC=internal
```

Functions should accept the site code and site colour as parameters and construct the distinguished name internally.

## Validation

Site codes should be validated using:

```regex
^E\d{4}S0\d$
```

Site colours must be restricted to valid Department of Education colour domains: Red, Orange, Yellow, Green, Blue, Indigo and Violet.

Input validation should occur before remote sessions or administrative changes are attempted.

## Planned functionality

The module may include functions for:

- Device retirement.
- Active Directory computer searches.
- Active Directory computer removal or movement.
- Device information and status reporting.
- Intune and Autopilot administration.
- School OU reporting.
- Remote school server discovery.
- RSAT and connectivity testing.
- Bulk device processing.
- Exporting results to CSV or Excel.
- Administrative logging and audit records.
- Cisco and network administration helpers.
- General school IT support tasks.

## Repository structure

```text
PowerShell/
├── Archive/
├── Modules/
│   └── DoE.Tools/
│       ├── DoE.Tools.psd1
│       ├── DoE.Tools.psm1
│       ├── Public/
│       ├── Private/
│       └── Tests/
├── Scripts/
├── Testing/
└── README.md
```

### Modules

Contains reusable PowerShell modules and their functions.

### Scripts

Contains standalone scripts that use the module or perform tasks that do not belong inside the module.

### Testing

Contains temporary test scripts, sample input files and development output.

### Archive

Contains retired scripts and previous implementations retained for reference.

## Function design

Public functions should use approved PowerShell verb naming:

```powershell
Get-DoEComputer
Remove-DoEComputer
Test-DoEServerConnection
Start-DoEDeviceRetirement
```

Functions should:

- Use advanced function syntax.
- Include comment-based help.
- Validate parameter values.
- Support `-Verbose`.
- Use `-ErrorAction Stop` where errors need to be handled.
- Return PowerShell objects rather than formatted text.
- Support pipeline input where useful.
- Support `-WhatIf` and `-Confirm` for destructive operations.
- Avoid storing passwords in scripts or configuration files.

## Compatibility

PowerShell 7 is the primary development target.

Compatibility with Windows PowerShell 5.1 should be maintained by avoiding PowerShell 7-only syntax unless required. Where behaviour differs between editions, functions should detect the current environment using:

```powershell
$PSVersionTable.PSEdition
$PSVersionTable.PSVersion
$IsWindows
$IsMacOS
```

The `$IsWindows` and `$IsMacOS` automatic variables are not available in Windows PowerShell 5.1, so compatibility checks must account for this.

## Security

- Do not commit usernames, passwords, access tokens or private keys.
- Use `Get-Credential`, secure credential storage or the current authenticated session.
- Use least-privilege administrative accounts.
- Destructive functions must support `-WhatIf`.
- Log important administrative actions where appropriate.
- Validate target objects before modifying or deleting them.
- Do not bypass certificate or remoting security checks without documenting the reason.

## Development

Open the project in Visual Studio Code:

```bash
cd ~/Dev/PowerShell && code .
```

Import the module during development:

```powershell
Import-Module ./Modules/DoE.Tools/DoE.Tools.psd1 -Force
```

List exported commands:

```powershell
Get-Command -Module DoE.Tools
```

Remove and reload the module:

```powershell
Remove-Module DoE.Tools -ErrorAction SilentlyContinue
Import-Module ./Modules/DoE.Tools/DoE.Tools.psd1 -Force
```

## Testing

### Automated Testing with Pester

The Pester test suite is located at:
```
Modules/DoE.Tools/Tests/DoE.Tools.Tests.ps1
```

#### Test Coverage

The current suite covers:
- Module manifest validation
- Function export verification
- Parameter validation tests
- Site code and site colour validation
- Server name and fully-qualified domain name generation
- Active Directory search base construction
- Environment detection across platforms
- Configuration management
- Integration workflows that do not require live remoting
- Error handling and edge cases

#### Installing Pester

If Pester is not installed, install it with:

```powershell
# PowerShell 7+
Install-Module -Name Pester -Force -SkipPublisherCheck

# Or on Windows PowerShell 5.1
Install-Module -Name Pester -Force
```

#### Running Tests

Run all tests:

```powershell
Invoke-Pester -Path ./Modules/DoE.Tools/Tests/DoE.Tools.Tests.ps1
```

Run with detailed output:

```powershell
Invoke-Pester -Path ./Modules/DoE.Tools/Tests/DoE.Tools.Tests.ps1 -Output Detailed
```

Run specific test group:

```powershell
Invoke-Pester -Path ./Modules/DoE.Tools/Tests/DoE.Tools.Tests.ps1 -TagFilter 'Unit'
```

#### Manual Testing Scenarios

Manual testing should additionally cover:

- PowerShell 7 on macOS
- PowerShell 7 on Windows
- Windows PowerShell 5.1
- Local execution with RSAT installed
- Remote execution through a school server
- Failed remote connections with real servers
- Missing RSAT modules
- Insufficient permissions scenarios
- `-WhatIf` behaviour for destructive functions

## Usage Examples

### Getting Started

Import the module:

```powershell
Import-Module ./Modules/DoE.Tools/DoE.Tools.psd1 -Force
```

Check your environment:

```powershell
Get-DoEEnvironment
```

### Basic Operations

Validate a site code:

```powershell
Test-DoESiteCode -SiteCode "E5363S01"  # Returns $true
```

Generate a server name:

```powershell
Get-DoeSchoolServerName -SiteCode "E5363S01"
# Returns: E5363S01SV010

Get-DoeSchoolServerName -SiteCode "E5363S01" -ServerNumber 1 -SiteColour "Red"
# Returns: E5363S01SV001.red.schools.internal
```

Construct an Active Directory search base:

```powershell
Get-DoESchoolSearchBase -SiteCode "E5363S01" -SiteColour "Indigo"
# Returns: OU=School Managed,OU=Computers,OU=E5363S01,OU=Schools,DC=Indigo,DC=Schools,DC=internal
```

### Querying Active Directory

**Simple AD Query:**

```powershell
# Query a computer from AD
Get-DoEComputer -Name "MSA1B2C3D4E5F6" -SiteColour "Red"
```

**Pipeline Workflows:**

```powershell
# Find computer in AD, then query Intune
Get-DoEComputer -Name "MSA1B2C3D4E5F6" -SiteColour "Red" | Get-DoEIntuneDevice

# Find computer and remove from Intune
Get-DoEComputer -Name "MSA1B2C3D4E5F6" -SiteColour "Red" | Remove-DoEIntuneDevice

# Find all MS-prefixed devices in a site and retire them
Get-DoEComputer -Name "MS*" -SiteColour "Red" | Remove-DoEDeviceEnrollment -Force
```

**Wildcard Searches:**

```powershell
# All MS-prefixed devices in a site
Get-DoEComputer -Name "MSA1B2C3*" -SiteColour "Red"

# All devices in a site
Get-DoEComputer -Name "E5363S01-*" -SiteColour "Red"

# Get additional properties
Get-DoEComputer -Name "E5363S01-*" -SiteColour "Red" -Properties LastLogonDate, OperatingSystem
```

**Cross-Domain Queries:**

```powershell
# Query Red domain using Blue domain credentials
$cred = Get-Credential -UserName "Blue\username"
Get-DoEComputer -Name "E5363S01-*" -SiteColour "Red" -Credential $cred
```

### Remote Session Management

Create a remote session:

```powershell
$session = New-DoERemoteSession -SiteCode "E5363S01"
```

Create a cross-domain remote session using credentials from another colour/domain:

```powershell
$credential = Get-Credential -UserName "Blue\username"
$session = New-DoERemoteSession -SiteCode "E5363S01" -SiteColour "Red" -ServerNumber 11 -Credential $credential -Authentication Negotiate
```

Use the session for multiple operations:

```powershell
Invoke-Command -Session $session -ScriptBlock {
    Get-ADComputer -Filter "Name -like '*-NB-*'" | Select-Object Name, DistinguishedName
}
```

Clean up when done:

```powershell
Remove-DoERemoteSession -Session $session
```

### Executing RSAT Commands

The easiest way to run Active Directory commands that work both locally (with RSAT) and remotely (without RSAT):

```powershell
# Automatically executes locally or remotely based on environment
Invoke-DoECommand -SiteCode "E5363S01" -ScriptBlock {
    Get-ADComputer -Filter * -Properties * | Select-Object Name, OperatingSystem
}
```

With search base and parameters:

```powershell
$credential = Get-Credential -UserName "Blue\username"
$searchBase = Get-DoESchoolSearchBase -SiteCode "E5363S01" -SiteColour "Red"

Invoke-DoECommand -SiteCode "E5363S01" -SiteColour "Red" -ServerNumber 11 -Credential $credential -Authentication Negotiate -ScriptBlock {
    param($sb)
    Get-ADComputer -Filter "Enabled -eq `$true" -SearchBase $sb
} -ArgumentList $searchBase
```

### Querying Intune

Install and connect Microsoft Graph before querying Intune:

```powershell
Install-Module Microsoft.Graph.DeviceManagement
Connect-MgGraph -Scopes DeviceManagementManagedDevices.Read.All
```

Get all Intune managed device details for a computer:

```powershell
Get-DoEIntuneDevice -ComputerName "MSA1B2C3D4E5F6"
```

Get only selected Intune properties, such as the serial number:

```powershell
Get-DoEIntuneDevice -ComputerName "MSA1B2C3D4E5F6" -Property serialNumber
```

Get selected details for multiple computers:

```powershell
"MSA1B2C3D4E5F6", "MS7F8E9D0C1B2A" |
    Get-DoEIntuneDevice -Property deviceName, serialNumber, complianceState
```

### Testing Connectivity

Test basic connectivity:

```powershell
Test-DoESchoolServerConnection -SiteCode "E5363S01"
```

Test with full session validation:

```powershell
$credential = Get-Credential -UserName "Blue\username"
Test-DoESchoolServerConnection -SiteCode "E5363S01" -SiteColour "Red" -ServerNumber 11 -TestSession -Credential $credential -Authentication Negotiate
```

Find the best available server for a site:

```powershell
$server = Resolve-DoESchoolServer -SiteCode "E5363S01" -SiteColour "Red" -ServerNumbers 11,12,13
if ($server.Success) {
    Write-Host "Use server: $($server.ComputerName)"
}
```

For cross-domain testing, enter credentials as `Blue\username` or a UPN when prompted. The site colour should match the target school server domain, for example `Red` for `red.schools.internal`.

### Configuration

Enable logging:

```powershell
Set-DoEModuleConfiguration -EnableLogging $true -LogPath "$HOME/DoETools.log"
```

View current configuration:

```powershell
Get-DoeModuleConfiguration
```

### Device Retirement Workflow

When returning devices to leasing companies, they must be removed from both Intune and Autopilot:

**Quick Method - Remove by device name:**

```powershell
# Connect to Microsoft Graph first
Connect-MgGraph -Scopes "DeviceManagementManagedDevices.ReadWrite.All", "DeviceManagementServiceConfig.ReadWrite.All"

# Remove from both Intune and Autopilot
Remove-DoEDeviceEnrollment -DeviceName "MSA1B2C3D4E5F6"
```

**Detailed Method - Get device info first:**

```powershell
# Get device information including serial number
$device = Get-DoEIntuneDevice -ComputerName "MSA1B2C3D4E5F6" -Property id, serialNumber, deviceName

# Remove from both enrollments
Remove-DoEDeviceEnrollment -IntuneDeviceId $device.id -SerialNumber $device.serialNumber -Force
```

**Individual Removal:**

```powershell
# Remove from Intune only
Remove-DoEIntuneDevice -DeviceName "MSA1B2C3D4E5F6"

# Remove from Autopilot only
Remove-DoEAutopilotDevice -SerialNumber "ABC123456789"
```

**Bulk Device Retirement:**

```powershell
# Import device list
$devices = Import-Csv "devices_to_return.csv"

# Remove each device
foreach ($device in $devices) {
    Remove-DoEDeviceEnrollment -DeviceName $device.ComputerName -Force
}
```

### Complete Example Workflow

```powershell
# Import the module
Import-Module ./Modules/DoE.Tools/DoE.Tools.psd1 -Force

# Validate site code
$siteCode = "E5363S01"
if (-not (Test-DoESiteCode -SiteCode $siteCode)) {
    throw "Invalid site code"
}

# Find the best server
$siteColour = "Red"
$credential = Get-Credential -UserName "Blue\username"
$server = Resolve-DoESchoolServer -SiteCode $siteCode -SiteColour $siteColour -ServerNumbers 11,12,13 -TestSession -Credential $credential -Authentication Negotiate
if (-not $server.Success) {
    throw "No accessible server found for $siteCode"
}

# Get the AD search base
$searchBase = Get-DoESchoolSearchBase -SiteCode $siteCode -SiteColour $siteColour

# Execute AD query
$computers = Invoke-DoECommand -SiteCode $siteCode -SiteColour $siteColour -ServerNumber $server.ServerNumber -Credential $credential -Authentication Negotiate -ScriptBlock {
    param($sb)
    Get-ADComputer -Filter * -SearchBase $sb -Properties Name, OperatingSystem, LastLogonDate |
        Select-Object Name, OperatingSystem, LastLogonDate
} -ArgumentList $searchBase

# Display results
$computers | Format-Table -AutoSize
```

## Status

**Current Version:** 0.1.0
**Status:** Core functionality implemented

The module framework has been established with 20 working functions:

### Public Functions (16)
- ✅ `Get-DoEComputer` - Query Active Directory computers with automated search base construction
- ✅ `Get-DoEEnvironment` - Environment detection and RSAT availability checking
- ✅ `Get-DoEIntuneDevice` - Query Intune managed device details through Microsoft Graph
- ✅ `Get-DoeModuleConfiguration` - Retrieve module configuration settings
- ✅ `Get-DoESchoolSearchBase` - Construct Active Directory search base DNs
- ✅ `Get-DoeSchoolServerName` - Generate school server names from site codes
- ✅ `Invoke-DoECommand` - Execute commands locally or remotely with automatic detection
- ✅ `New-DoERemoteSession` - Create PowerShell remoting sessions to school servers
- ✅ `Remove-DoEAutopilotDevice` - Remove devices from Windows Autopilot enrollment
- ✅ `Remove-DoEDeviceEnrollment` - Remove devices from both Intune and Autopilot (complete workflow)
- ✅ `Remove-DoEIntuneDevice` - Remove devices from Intune managed device enrollment
- ✅ `Remove-DoERemoteSession` - Clean up remote PowerShell sessions
- ✅ `Resolve-DoESchoolServer` - Discover and validate accessible school servers
- ✅ `Set-DoEModuleConfiguration` - Configure module settings
- ✅ `Test-DoESchoolServerConnection` - Test connectivity to school servers
- ✅ `Test-DoESiteCode` - Validate site code format

### Private Functions (4)
- ✅ `Write-DoELog` - Internal logging for administrative actions
- ✅ `Test-DoEComputerName` - Validate computer name formats
- ✅ `Test-DoESiteColour` - Validate site colour domains
- ✅ `Test-DoERSATAvailability` - Check for local RSAT module availability

### Testing
- ✅ Pester test suite covers module manifest, function exports and core helpers
- ✅ Module manifest can be validated with `Test-ModuleManifest`
- ✅ Function parameter validation tests are included
- ✅ Non-network integration workflow tests are included
- ⏳ Live remoting, RSAT, AD and Intune tests must still be run inside the DoE network

All functions include comprehensive comment-based help accessible via `Get-Help`.

## Disclaimer

This is an independently developed administration module. It is not an official Department of Education product.

Administrative functions should be tested in a safe environment before being used against production systems.
