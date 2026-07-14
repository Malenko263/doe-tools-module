function Test-DoESiteColour {
    <#
    .SYNOPSIS
    Validates a DoE site colour value.

    .DESCRIPTION
    Internal validation function that checks if a site colour matches one of the valid
    Department of Education colour domains used in Active Directory structure.

    .PARAMETER SiteColour
    The site colour to validate.

    .EXAMPLE
    Test-DoESiteColour -SiteColour "Indigo"

    Returns $true if "Indigo" is a valid DoE site colour.

    .OUTPUTS
    System.Boolean
    Returns $true if the site colour is valid, $false otherwise.

    .NOTES
    This is an internal function and should not be called directly by users.
    Valid site colours are based on the Department of Education's Active Directory structure.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string]$SiteColour
    )

    # Define valid DoE site colours
    # These correspond to the colour-based AD domains
    $validColours = @(
        'Red',
        'Orange',
        'Yellow',
        'Green',
        'Blue',
        'Indigo',
        'Violet'
    )

    if ([string]::IsNullOrWhiteSpace($SiteColour)) {
        return $false
    }

    # Case-insensitive comparison
    return ($validColours -contains $SiteColour)
}
