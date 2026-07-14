function Get-DoESchoolSearchBase {
    <#
    .SYNOPSIS
    Constructs an Active Directory search base for a DoE school.

    .DESCRIPTION
    Builds the distinguished name (DN) search base path for locating school-managed
    computers in Active Directory. The search base follows the DoE AD structure:

    OU=School Managed,OU=Computers,OU=<SiteCode>,OU=Schools,DC=<SiteColour>,DC=Schools,DC=internal

    .PARAMETER SiteCode
    The school site code (format: E####S0#).

    .PARAMETER SiteColour
    The site colour domain (Red, Orange, Yellow, Green, Blue, Indigo, or Violet).

    .PARAMETER IncludeAllComputers
    If specified, returns the broader Computers OU instead of just School Managed.
    Default search base: OU=School Managed,OU=Computers,...
    With this switch: OU=Computers,...

    .EXAMPLE
    Get-DoESchoolSearchBase -SiteCode "E5363S01" -SiteColour "Blue"

    Returns: OU=School Managed,OU=Computers,OU=E5363S01,OU=Schools,DC=Blue,DC=Schools,DC=internal

    .EXAMPLE
    Get-DoESchoolSearchBase -SiteCode "E5363S01" -SiteColour "Blue" -IncludeAllComputers

    Returns: OU=Computers,OU=E5363S01,OU=Schools,DC=Blue,DC=Schools,DC=internal

    .EXAMPLE
    $searchBase = Get-DoESchoolSearchBase -SiteCode "E5363S01" -SiteColour "Blue"
    Get-ADComputer -Filter * -SearchBase $searchBase

    Constructs the search base and uses it to query Active Directory.

    .OUTPUTS
    System.String
    Returns the Active Directory distinguished name search base.

    .NOTES
    This function only constructs the search base string.
    It does not verify that the OU exists in Active Directory.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)]
        [ValidateScript({
            if (Test-DoESiteCode -SiteCode $_) {
                $true
            }
            else {
                throw "Invalid site code format. Expected format: E####S0#"
            }
        })]
        [string]$SiteCode,

        [Parameter(Mandatory, ValueFromPipelineByPropertyName)]
        [ValidateScript({
            if (Test-DoESiteColour -SiteColour $_) {
                $true
            }
            else {
                throw "Invalid site colour. Valid colours: Red, Orange, Yellow, Green, Blue, Indigo, Violet"
            }
        })]
        [string]$SiteColour,

        [Parameter()]
        [switch]$IncludeAllComputers
    )

    process {
        # Build the search base DN
        if ($IncludeAllComputers) {
            $searchBase = "OU=Computers,OU=$SiteCode,OU=Schools,DC=$SiteColour,DC=Schools,DC=internal"
        }
        else {
            $searchBase = "OU=School Managed,OU=Computers,OU=$SiteCode,OU=Schools,DC=$SiteColour,DC=Schools,DC=internal"
        }

        Write-Verbose "Constructed search base: $searchBase"

        return $searchBase
    }
}
