#Requires -Version 5.1

<#
.SYNOPSIS
    DoE.Tools module loader
.DESCRIPTION
    Dot sources all public and private functions for the DoE.Tools module.
    This script is automatically executed when the module is imported.
#>

# Get the module root path
$ModuleRoot = $PSScriptRoot

# Import public functions
$PublicPath = Join-Path -Path $ModuleRoot -ChildPath 'Public'
if (Test-Path -Path $PublicPath) {
    $Public = @(Get-ChildItem -Path "$PublicPath\*.ps1" -ErrorAction SilentlyContinue)

    foreach ($import in $Public) {
        try {
            . $import.FullName
            Write-Verbose "Imported public function: $($import.BaseName)"
        }
        catch {
            Write-Error "Failed to import function $($import.FullName): $_"
        }
    }
}

# Import private functions
$PrivatePath = Join-Path -Path $ModuleRoot -ChildPath 'Private'
if (Test-Path -Path $PrivatePath) {
    $Private = @(Get-ChildItem -Path "$PrivatePath\*.ps1" -ErrorAction SilentlyContinue)

    foreach ($import in $Private) {
        try {
            . $import.FullName
            Write-Verbose "Imported private function: $($import.BaseName)"
        }
        catch {
            Write-Error "Failed to import function $($import.FullName): $_"
        }
    }
}

# Export only public functions
if ($Public) {
    Export-ModuleMember -Function $Public.BaseName
}
else {
    Write-Warning "No public functions found in $PublicPath"
}
