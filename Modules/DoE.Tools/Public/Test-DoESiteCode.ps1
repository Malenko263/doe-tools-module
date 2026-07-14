function Test-DoESiteCode {
    <#
    .SYNOPSIS
    Validates a DoE school site code.

    .DESCRIPTION
    Validates that a site code matches the Department of Education school site code format.
    Site codes must match the pattern E####S0# where # represents a digit.

    Valid site code format:
    - Starts with 'E'
    - Followed by 4 digits
    - Followed by 'S0'
    - Ends with 1 digit

    Example: E5363S01

    .PARAMETER SiteCode
    The site code to validate.

    .EXAMPLE
    Test-DoESiteCode -SiteCode "E5363S01"

    Returns $true because E5363S01 is a valid site code format.

    .EXAMPLE
    Test-DoESiteCode -SiteCode "E536301"

    Returns $false because the format is invalid.

    .EXAMPLE
    if (Test-DoESiteCode -SiteCode $code) {
        Write-Host "Valid site code"
    }

    Validates a site code and displays a message if valid.

    .OUTPUTS
    System.Boolean
    Returns $true if the site code is valid, $false otherwise.

    .NOTES
    This function only validates the format of the site code.
    It does not verify that the school actually exists.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [string]$SiteCode
    )

    process {
        if ([string]::IsNullOrWhiteSpace($SiteCode)) {
            Write-Verbose "Site code is null or empty"
            return $false
        }

        # Site code pattern: E####S0#
        # Example: E5363S01
        $pattern = '^E\d{4}S0\d$'

        if ($SiteCode -match $pattern) {
            Write-Verbose "Site code '$SiteCode' is valid"
            return $true
        }
        else {
            Write-Verbose "Site code '$SiteCode' does not match pattern $pattern"
            return $false
        }
    }
}
