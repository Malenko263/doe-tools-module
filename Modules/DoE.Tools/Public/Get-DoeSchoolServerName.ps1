function Get-DoeSchoolServerName {
    <#
    .SYNOPSIS
    Generates a DoE school server name from a site code.

    .DESCRIPTION
    Constructs the server name for a DoE school server using the site code and server number.
    Server names follow the format: <SiteCode>SV###.

    When a site colour is supplied, the function returns a fully-qualified DNS name:
    <SiteCode>SV###.<SiteColour>.schools.internal

    By default, generates the primary server name (SV010).
    You can specify a different server number using the -ServerNumber parameter.

    .PARAMETER SiteCode
    The school site code (format: E####S0#).

    .PARAMETER ServerNumber
    The server number (1-999). Defaults to 10 (primary server SV010).

    .PARAMETER SiteColour
    Optional site colour/domain. When specified, returns a fully-qualified DNS name
    for the school server in that colour domain.

    .EXAMPLE
    Get-DoeSchoolServerName -SiteCode "E5363S01"

    Returns: E5363S01SV010

    .EXAMPLE
    Get-DoeSchoolServerName -SiteCode "E5363S01" -ServerNumber 11

    Returns: E5363S01SV011

    .EXAMPLE
    Get-DoeSchoolServerName -SiteCode "E5363S01" -ServerNumber 1 -SiteColour "Red"

    Returns: E5363S01SV001.red.schools.internal

    .EXAMPLE
    "E5363S01", "E1234S02" | Get-DoeSchoolServerName

    Returns the primary server names for multiple site codes via pipeline.

    .OUTPUTS
    System.String
    Returns the constructed server name.

    .NOTES
    This function only constructs the server name.
    It does not verify that the server actually exists on the network.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [ValidateScript({
            if (Test-DoESiteCode -SiteCode $_) {
                $true
            }
            else {
                throw "Invalid site code format. Expected format: E####S0#"
            }
        })]
        [string]$SiteCode,

        [Parameter()]
        [ValidateRange(1, 999)]
        [int]$ServerNumber = 10,

        [Parameter()]
        [ValidateScript({
            if (Test-DoESiteColour -SiteColour $_) {
                $true
            }
            else {
                throw "Invalid site colour. Valid colours: Red, Orange, Yellow, Green, Blue, Indigo, Violet"
            }
        })]
        [string]$SiteColour
    )

    process {
        # Format server number with leading zeros (3 digits)
        $serverSuffix = "SV{0:D3}" -f $ServerNumber

        $serverName = "{0}{1}" -f $SiteCode, $serverSuffix

        if ($SiteColour) {
            $domainName = "{0}.schools.internal" -f $SiteColour.ToLowerInvariant()
            $serverName = "{0}{1}.{2}" -f $SiteCode, $serverSuffix, $domainName
        }

        Write-Verbose "Generated server name: $serverName"

        return $serverName
    }
}
