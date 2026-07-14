function Test-DoEComputerName {
    <#
    .SYNOPSIS
    Validates a DoE computer name format.

    .DESCRIPTION
    Internal validation function that checks if a computer name matches the expected
    Department of Education naming conventions. This includes server names and device names.

    .PARAMETER ComputerName
    The computer name to validate.

    .PARAMETER Type
    The type of computer name to validate. Valid values are: Server, Any.
    Server validates against the short and DNS server naming patterns
    (e.g., E5363S01SV010, E5363S01SV001.red.schools.internal).

    .EXAMPLE
    Test-DoEComputerName -ComputerName "E5363S01SV001.red.schools.internal" -Type Server

    Returns $true if the computer name matches the server naming pattern.

    .OUTPUTS
    System.Boolean
    Returns $true if the computer name is valid, $false otherwise.

    .NOTES
    This is an internal function and should not be called directly by users.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string]$ComputerName,

        [Parameter()]
        [ValidateSet('Server', 'Any')]
        [string]$Type = 'Any'
    )

    if ([string]::IsNullOrWhiteSpace($ComputerName)) {
        return $false
    }

    switch ($Type) {
        'Server' {
            $colourDomainPattern = '(red|orange|yellow|green|blue|indigo|violet)'
            $shortServerPattern = '^E\d{4}S0\dSV\d{3}$'
            $compactFqdnPattern = "^E\d{4}S0\dSV\d{3}\.$colourDomainPattern\.schools\.internal$"

            if (
                $ComputerName -match $shortServerPattern -or
                $ComputerName -match $compactFqdnPattern
            ) {
                return $true
            }
            else {
                return $false
            }
        }
        'Any' {
            # Allow any non-empty computer name
            return $true
        }
    }

    return $false
}
