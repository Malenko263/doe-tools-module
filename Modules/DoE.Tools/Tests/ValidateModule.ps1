<#
.SYNOPSIS
    Basic module validation script (runs without Pester)

.DESCRIPTION
    Performs basic validation of the DoE.Tools module to verify it loads correctly
    and all functions are accessible. This script can be used when Pester is not
    available or for quick validation during development.
#>

# Import the module
$modulePath = Split-Path -Parent $PSScriptRoot
$manifestPath = Join-Path -Path $modulePath -ChildPath 'DoE.Tools.psd1'

Write-Host "`n=== DoE.Tools Module Validation ===" -ForegroundColor Cyan

# Test 1: Module manifest
Write-Host "`nTest 1: Validating module manifest..." -ForegroundColor Yellow
try {
    $manifest = Test-ModuleManifest -Path $manifestPath -ErrorAction Stop
    Write-Host "  ✓ Module manifest is valid" -ForegroundColor Green
    Write-Host "    Version: $($manifest.Version)" -ForegroundColor Gray
    Write-Host "    GUID: $($manifest.Guid)" -ForegroundColor Gray
}
catch {
    Write-Host "  ✗ Module manifest validation failed: $_" -ForegroundColor Red
    exit 1
}

# Test 2: Module import
Write-Host "`nTest 2: Importing module..." -ForegroundColor Yellow
try {
    Import-Module $manifestPath -Force -ErrorAction Stop
    Write-Host "  ✓ Module imported successfully" -ForegroundColor Green
}
catch {
    Write-Host "  ✗ Module import failed: $_" -ForegroundColor Red
    exit 1
}

# Test 3: Function count
Write-Host "`nTest 3: Verifying exported functions..." -ForegroundColor Yellow
$commands = Get-Command -Module DoE.Tools
if ($commands.Count -eq 15) {
    Write-Host "  ✓ All 15 public functions exported" -ForegroundColor Green
    foreach ($cmd in $commands | Sort-Object Name) {
        Write-Host "    - $($cmd.Name)" -ForegroundColor Gray
    }
}
else {
    Write-Host "  ✗ Expected 15 functions, found $($commands.Count)" -ForegroundColor Red
    exit 1
}

# Test 4: Help content
Write-Host "`nTest 4: Verifying Get-Help content..." -ForegroundColor Yellow
$testFunction = 'Test-DoESiteCode'
$help = Get-Help $testFunction
if ($help.Synopsis -and $help.Description -and $help.Examples) {
    Write-Host "  ✓ Help content is complete for $testFunction" -ForegroundColor Green
}
else {
    Write-Host "  ✗ Help content is incomplete for $testFunction" -ForegroundColor Red
    exit 1
}

# Test 5: Basic function execution
Write-Host "`nTest 5: Testing basic function execution..." -ForegroundColor Yellow

# Test Test-DoESiteCode
$result = Test-DoESiteCode -SiteCode 'E5363S01'
if ($result -eq $true) {
    Write-Host "  ✓ Test-DoESiteCode works correctly" -ForegroundColor Green
}
else {
    Write-Host "  ✗ Test-DoESiteCode failed" -ForegroundColor Red
    exit 1
}

# Test Get-DoeSchoolServerName
$serverName = Get-DoeSchoolServerName -SiteCode 'E5363S01'
if ($serverName -eq 'E5363S01SV010') {
    Write-Host "  ✓ Get-DoeSchoolServerName works correctly" -ForegroundColor Green
}
else {
    Write-Host "  ✗ Get-DoeSchoolServerName failed" -ForegroundColor Red
    exit 1
}

# Test Get-DoeSchoolServerName FQDN formats
$serverFqdn = Get-DoeSchoolServerName -SiteCode 'E5363S01' -ServerNumber 1 -SiteColour 'Red'
if ($serverFqdn -eq 'E5363S01SV001.red.schools.internal') {
    Write-Host "  ✓ Get-DoeSchoolServerName FQDN format works correctly" -ForegroundColor Green
}
else {
    Write-Host "  ✗ Get-DoeSchoolServerName FQDN format validation failed" -ForegroundColor Red
    exit 1
}

# Test Get-DoESchoolSearchBase
$searchBase = Get-DoESchoolSearchBase -SiteCode 'E5363S01' -SiteColour 'Indigo'
if ($searchBase -match '^OU=School Managed.*DC=internal$') {
    Write-Host "  ✓ Get-DoESchoolSearchBase works correctly" -ForegroundColor Green
}
else {
    Write-Host "  ✗ Get-DoESchoolSearchBase failed" -ForegroundColor Red
    exit 1
}

# Test Get-DoEEnvironment
$env = Get-DoEEnvironment
if ($env.OperatingSystem -and $env.PSVersion) {
    Write-Host "  ✓ Get-DoEEnvironment works correctly" -ForegroundColor Green
    Write-Host "    OS: $($env.OperatingSystem), PS: $($env.PSVersion)" -ForegroundColor Gray
}
else {
    Write-Host "  ✗ Get-DoEEnvironment failed" -ForegroundColor Red
    exit 1
}

# Test 6: Parameter validation
Write-Host "`nTest 6: Testing parameter validation..." -ForegroundColor Yellow

# Should reject invalid site code
try {
    Get-DoeSchoolServerName -SiteCode 'INVALID' -ErrorAction Stop
    Write-Host "  ✗ Parameter validation failed - should have rejected invalid site code" -ForegroundColor Red
    exit 1
}
catch {
    Write-Host "  ✓ Parameter validation works - rejected invalid site code" -ForegroundColor Green
}

# Summary
Write-Host "`n=== Validation Complete ===" -ForegroundColor Cyan
Write-Host "✓ All validation tests passed" -ForegroundColor Green
Write-Host "`nThe module is ready to use. Run Pester tests for comprehensive testing:" -ForegroundColor Yellow
Write-Host "  Invoke-Pester -Path ./Modules/DoE.Tools/Tests/DoE.Tools.Tests.ps1" -ForegroundColor Gray
Write-Host ""
