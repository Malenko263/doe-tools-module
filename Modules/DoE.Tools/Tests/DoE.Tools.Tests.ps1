#Requires -Modules Pester

<#
.SYNOPSIS
    Pester tests for the DoE.Tools module

.DESCRIPTION
    Comprehensive test suite covering all public and private functions in the DoE.Tools module.
    Tests include:
    - Module manifest and structure validation
    - Function parameter validation
    - Success and failure scenarios
    - Edge cases and error handling
    - Cross-platform compatibility
#>

BeforeAll {
    # Import the module
    $modulePath = Split-Path -Parent $PSScriptRoot
    $manifestPath = Join-Path -Path $modulePath -ChildPath 'DoE.Tools.psd1'
    
    # Remove module if already loaded
    if (Get-Module -Name DoE.Tools) {
        Remove-Module -Name DoE.Tools -Force
    }
    
    # Import the module
    Import-Module $manifestPath -Force -ErrorAction Stop
}

AfterAll {
    # Clean up
    Remove-Module -Name DoE.Tools -Force -ErrorAction SilentlyContinue
}

Describe 'DoE.Tools Module' {
    Context 'Module Manifest' {
        It 'Should have a valid module manifest' {
            $modulePath = Split-Path -Parent $PSScriptRoot
            $manifestPath = Join-Path -Path $modulePath -ChildPath 'DoE.Tools.psd1'
            
            { Test-ModuleManifest -Path $manifestPath -ErrorAction Stop } | Should -Not -Throw
        }
        
        It 'Should export the correct number of functions' {
            $commands = Get-Command -Module DoE.Tools
            $commands.Count | Should -Be 16
        }
        
        It 'Should have a valid version number' {
            $module = Get-Module -Name DoE.Tools
            $module.Version | Should -Not -BeNullOrEmpty
        }
    }
}

Describe 'Get-DoEIntuneDevice' {
    BeforeAll {
        function global:Get-MgContext {
            [PSCustomObject]@{
                TenantId = '00000000-0000-0000-0000-000000000000'
                Scopes   = @('DeviceManagementManagedDevices.Read.All')
            }
        }

        function global:Get-MgDeviceManagementManagedDevice {
            param(
                [string]$Filter,
                [string[]]$Property,
                [switch]$All
            )

            $script:IntuneDeviceFilter = $Filter
            $script:IntuneDeviceProperty = $Property
            $script:IntuneDeviceAll = $All

            [PSCustomObject]@{
                Id              = 'managed-device-id'
                DeviceName      = 'MSA1B2C3D4E5F6'
                SerialNumber    = 'SERIAL123'
                ComplianceState = 'compliant'
            }
        }
    }

    AfterAll {
        Remove-Item -Path Function:\Get-MgContext -ErrorAction SilentlyContinue
        Remove-Item -Path Function:\Get-MgDeviceManagementManagedDevice -ErrorAction SilentlyContinue
    }

    Context 'Command contract' {
        It 'Should expose expected parameters' {
            $parameters = (Get-Command Get-DoEIntuneDevice).Parameters.Keys

            $parameters | Should -Contain 'ComputerName'
            $parameters | Should -Contain 'Property'
            $parameters | Should -Contain 'AllowMultiple'
        }

        It 'Should include help examples' {
            $help = Get-Help Get-DoEIntuneDevice -Examples
            @($help.Examples.Example).Count | Should -BeGreaterThan 0
        }
    }

    Context 'Intune lookup' {
        It 'Should query Intune by exact deviceName' {
            Get-DoEIntuneDevice -ComputerName 'MSA1B2C3D4E5F6'

            $script:IntuneDeviceFilter | Should -Be "deviceName eq 'MSA1B2C3D4E5F6'"
            $script:IntuneDeviceAll.IsPresent | Should -Be $true
        }

        It 'Should return only selected properties when Property is supplied' {
            $result = Get-DoEIntuneDevice -ComputerName 'MSA1B2C3D4E5F6' -Property SerialNumber

            $script:IntuneDeviceProperty | Should -Contain 'serialNumber'
            $result.SerialNumber | Should -Be 'SERIAL123'
            $result.PSObject.Properties.Name | Should -Contain 'SerialNumber'
            $result.PSObject.Properties.Name | Should -Not -Contain 'DeviceName'
        }

        It 'Should escape apostrophes in OData string filters' {
            Get-DoEIntuneDevice -ComputerName "E5363S01-BOB'S-LAPTOP"

            $script:IntuneDeviceFilter | Should -Be "deviceName eq 'E5363S01-BOB''S-LAPTOP'"
        }
    }
}

Describe 'Test-DoESiteCode' {
    Context 'Valid site codes' {
        It 'Should return true for valid site code <SiteCode>' -TestCases @(
            @{ SiteCode = 'E5363S01' }
            @{ SiteCode = 'E1234S02' }
            @{ SiteCode = 'E0000S00' }
            @{ SiteCode = 'E9999S09' }
        ) {
            param($SiteCode)
            Test-DoESiteCode -SiteCode $SiteCode | Should -Be $true
        }
    }
    
    Context 'Invalid site codes' {
        It 'Should return false for invalid site code <SiteCode>' -TestCases @(
            @{ SiteCode = 'E536301' }      # Missing S0
            @{ SiteCode = '5363S01' }      # Missing E prefix
            @{ SiteCode = 'E53S01' }       # Too few digits
            @{ SiteCode = 'E53633S01' }    # Too many digits
            @{ SiteCode = 'E5363S10' }     # Invalid S1x format
            @{ SiteCode = '' }              # Empty string
            @{ SiteCode = 'INVALID' }      # Completely invalid
        ) {
            param($SiteCode)
            Test-DoESiteCode -SiteCode $SiteCode | Should -Be $false
        }
    }
    
    Context 'Pipeline support' {
        It 'Should accept pipeline input' {
            $result = 'E5363S01' | Test-DoESiteCode
            $result | Should -Be $true
        }
    }
}

Describe 'Get-DoeSchoolServerName' {
    Context 'Default server number' {
        It 'Should generate server name with default number (10)' {
            $result = Get-DoeSchoolServerName -SiteCode 'E5363S01'
            $result | Should -Be 'E5363S01SV010'
        }
    }
    
    Context 'Custom server numbers' {
        It 'Should generate server name with custom number <ServerNumber>' -TestCases @(
            @{ ServerNumber = 10; Expected = 'E5363S01SV010' }
            @{ ServerNumber = 11; Expected = 'E5363S01SV011' }
            @{ ServerNumber = 1;  Expected = 'E5363S01SV001' }
            @{ ServerNumber = 999; Expected = 'E5363S01SV999' }
        ) {
            param($ServerNumber, $Expected)
            $result = Get-DoeSchoolServerName -SiteCode 'E5363S01' -ServerNumber $ServerNumber
            $result | Should -Be $Expected
        }
    }

    Context 'Fully-qualified server names' {
        It 'Should generate the school server FQDN format' {
            $result = Get-DoeSchoolServerName -SiteCode 'E5363S01' -ServerNumber 1 -SiteColour 'Red'
            $result | Should -Be 'E5363S01SV001.red.schools.internal'
        }
    }
    
    Context 'Pipeline support' {
        It 'Should accept pipeline input for multiple site codes' {
            $result = 'E5363S01', 'E1234S02' | Get-DoeSchoolServerName
            $result.Count | Should -Be 2
            $result[0] | Should -Be 'E5363S01SV010'
            $result[1] | Should -Be 'E1234S02SV010'
        }
    }
    
    Context 'Parameter validation' {
        It 'Should reject invalid site code format' {
            { Get-DoeSchoolServerName -SiteCode 'INVALID' -ErrorAction Stop } | Should -Throw
        }
    }
}

Describe 'Get-DoESchoolSearchBase' {
    Context 'School Managed search base' {
        It 'Should construct correct School Managed search base' {
            $result = Get-DoESchoolSearchBase -SiteCode 'E5363S01' -SiteColour 'Blue'
            $expected = 'OU=School Managed,OU=Computers,OU=E5363S01,OU=Schools,DC=Blue,DC=Schools,DC=internal'
            $result | Should -Be $expected
        }
    }
    
    Context 'All Computers search base' {
        It 'Should construct correct Computers search base with switch' {
            $result = Get-DoESchoolSearchBase -SiteCode 'E5363S01' -SiteColour 'Blue' -IncludeAllComputers
            $expected = 'OU=Computers,OU=E5363S01,OU=Schools,DC=Blue,DC=Schools,DC=internal'
            $result | Should -Be $expected
        }
    }
    
    Context 'Different site colours' {
        It 'Should work with site colour <SiteColour>' -TestCases @(
            @{ SiteColour = 'Red' }
            @{ SiteColour = 'Orange' }
            @{ SiteColour = 'Yellow' }
            @{ SiteColour = 'Green' }
            @{ SiteColour = 'Blue' }
            @{ SiteColour = 'Indigo' }
            @{ SiteColour = 'Violet' }
        ) {
            param($SiteColour)
            $result = Get-DoESchoolSearchBase -SiteCode 'E5363S01' -SiteColour $SiteColour
            $result | Should -Match "DC=$SiteColour,DC=Schools,DC=internal$"
        }
    }
    
    Context 'Parameter validation' {
        It 'Should reject invalid site colour' {
            { Get-DoESchoolSearchBase -SiteCode 'E5363S01' -SiteColour 'InvalidColour' -ErrorAction Stop } | Should -Throw
        }
    }
}

Describe 'Get-DoEEnvironment' {
    Context 'Environment detection' {
        It 'Should return an object with required properties' {
            $result = Get-DoEEnvironment
            
            $result.OperatingSystem | Should -Not -BeNullOrEmpty
            $result.PSEdition | Should -Not -BeNullOrEmpty
            $result.PSVersion | Should -Not -BeNullOrEmpty
            $result | Should -HaveCount 8
        }
        
        It 'Should have boolean platform flags' {
            $result = Get-DoEEnvironment
            
            $result.IsWindows | Should -BeOfType [bool]
            $result.IsMacOS | Should -BeOfType [bool]
            $result.IsLinux | Should -BeOfType [bool]
        }
        
        It 'Should set RSAT availability flag' {
            $result = Get-DoEEnvironment
            $result.RSATAvailable | Should -BeOfType [bool]
        }
        
        It 'Should recommend Local or Remote execution method' {
            $result = Get-DoEEnvironment
            $result.RecommendedMethod | Should -BeIn 'Local', 'Remote'
        }
        
        It 'Should detect current operating system correctly' {
            $result = Get-DoEEnvironment
            
            if ($PSVersionTable.PSEdition -eq 'Desktop') {
                $result.IsWindows | Should -Be $true
                $result.OperatingSystem | Should -Be 'Windows'
            }
        }
    }
}

Describe 'Get-DoeModuleConfiguration' {
    Context 'Default configuration' {
        It 'Should return default configuration when no config file exists' {
            # Use a non-existent config path
            $result = Get-DoeModuleConfiguration -ConfigPath '/tmp/nonexistent-config.json'
            
            $result.DefaultServerNumber | Should -Be 10
            $result.EnableLogging | Should -Be $false
            $result.DefaultTimeout | Should -Be 300
        }
        
        It 'Should return object with all required properties' {
            $result = Get-DoeModuleConfiguration
            
            $result.DefaultServerNumber | Should -Not -BeNull
            $result.LogPath | Should -Not -BeNullOrEmpty
            $result.EnableLogging | Should -BeOfType [bool]
            $result.DefaultTimeout | Should -Not -BeNull
            $result.ConfigPath | Should -Not -BeNullOrEmpty
        }
    }
}

Describe 'Set-DoEModuleConfiguration' {
    BeforeEach {
        # Use a temporary config file for testing
        $script:testConfigPath = Join-Path -Path $TestDrive -ChildPath 'test-config.json'
    }
    
    Context 'Setting configuration values' {
        It 'Should update DefaultServerNumber' {
            $result = Set-DoEModuleConfiguration -DefaultServerNumber 11 -ConfigPath $script:testConfigPath
            $result.DefaultServerNumber | Should -Be 11
        }
        
        It 'Should update EnableLogging' {
            $result = Set-DoEModuleConfiguration -EnableLogging $true -ConfigPath $script:testConfigPath
            $result.EnableLogging | Should -Be $true
        }
        
        It 'Should update DefaultTimeout' {
            $result = Set-DoEModuleConfiguration -DefaultTimeout 600 -ConfigPath $script:testConfigPath
            $result.DefaultTimeout | Should -Be 600
        }
        
        It 'Should persist configuration to file' {
            Set-DoEModuleConfiguration -EnableLogging $true -ConfigPath $script:testConfigPath
            Test-Path -Path $script:testConfigPath | Should -Be $true
        }
        
        It 'Should load saved configuration' {
            Set-DoEModuleConfiguration -DefaultServerNumber 15 -ConfigPath $script:testConfigPath
            $result = Get-DoeModuleConfiguration -ConfigPath $script:testConfigPath
            $result.DefaultServerNumber | Should -Be 15
        }
    }
    
    Context 'ShouldProcess support' {
        It 'Should support -WhatIf' {
            { Set-DoEModuleConfiguration -EnableLogging $true -ConfigPath $script:testConfigPath -WhatIf } | Should -Not -Throw
        }
    }
}

Describe 'Private Functions' {
    Context 'Test-DoESiteColour' {
        It 'Should validate correct colours' -TestCases @(
            @{ Colour = 'Red' }
            @{ Colour = 'Orange' }
            @{ Colour = 'Yellow' }
            @{ Colour = 'Green' }
            @{ Colour = 'Blue' }
            @{ Colour = 'Indigo' }
            @{ Colour = 'Violet' }
        ) {
            param($Colour)
            # Access private function via module scope
            & (Get-Module DoE.Tools) { param($c) Test-DoESiteColour -SiteColour $c } $Colour | Should -Be $true
        }
        
        It 'Should reject invalid colours' -TestCases @(
            @{ Colour = 'Brown' }
            @{ Colour = 'Black' }
            @{ Colour = 'Purple' }
            @{ Colour = 'Pink' }
            @{ Colour = 'Teal' }
            @{ Colour = '' }
            @{ Colour = 'InvalidColour' }
        ) {
            param($Colour)
            & (Get-Module DoE.Tools) { param($c) Test-DoESiteColour -SiteColour $c } $Colour | Should -Be $false
        }
    }
    
    Context 'Test-DoEComputerName' {
        It 'Should validate server name format' {
            $result = & (Get-Module DoE.Tools) { Test-DoEComputerName -ComputerName 'E5363S01SV010' -Type Server }
            $result | Should -Be $true
        }

        It 'Should validate compact server FQDN format' {
            $result = & (Get-Module DoE.Tools) { Test-DoEComputerName -ComputerName 'E5363S01SV001.red.schools.internal' -Type Server }
            $result | Should -Be $true
        }

        It 'Should reject split server FQDN format' {
            $result = & (Get-Module DoE.Tools) { Test-DoEComputerName -ComputerName 'e4185s01.sv001.violet.schools.internal' -Type Server }
            $result | Should -Be $false
        }
        
        It 'Should reject invalid server name format' {
            $result = & (Get-Module DoE.Tools) { Test-DoEComputerName -ComputerName 'INVALID' -Type Server }
            $result | Should -Be $false
        }
        
        It 'Should accept any non-empty name with Type Any' {
            $result = & (Get-Module DoE.Tools) { Test-DoEComputerName -ComputerName 'AnyComputerName' -Type Any }
            $result | Should -Be $true
        }
    }
    
    Context 'Test-DoERSATAvailability' {
        It 'Should return a boolean value' {
            $result = & (Get-Module DoE.Tools) { Test-DoERSATAvailability -ModuleName 'ActiveDirectory' }
            $result | Should -BeOfType [bool]
        }
        
        It 'Should return false on non-Windows systems' {
            $env = Get-DoEEnvironment
            if (-not $env.IsWindows) {
                $result = & (Get-Module DoE.Tools) { Test-DoERSATAvailability }
                $result | Should -Be $false
            }
        }
    }
}

Describe 'Integration Tests' {
    Context 'Site code validation and server name generation workflow' {
        It 'Should validate site code and generate server name' {
            $siteCode = 'E5363S01'
            
            # Validate
            $isValid = Test-DoESiteCode -SiteCode $siteCode
            $isValid | Should -Be $true
            
            # Generate server name
            $serverName = Get-DoeSchoolServerName -SiteCode $siteCode
            $serverName | Should -Be 'E5363S01SV010'
        }
    }
    
    Context 'Search base construction workflow' {
        It 'Should construct valid search base from validated inputs' {
            $siteCode = 'E5363S01'
            $siteColour = 'Blue'
            
            # Validate site code
            Test-DoESiteCode -SiteCode $siteCode | Should -Be $true
            
            # Construct search base
            $searchBase = Get-DoESchoolSearchBase -SiteCode $siteCode -SiteColour $siteColour
            $searchBase | Should -Match '^OU='
            $searchBase | Should -Match 'DC=internal$'
        }
    }
}

Describe 'Error Handling' {
    Context 'Parameter validation errors' {
        It 'Should throw on invalid site code in Get-DoeSchoolServerName' {
            { Get-DoeSchoolServerName -SiteCode 'INVALID' -ErrorAction Stop } | Should -Throw
        }
        
        It 'Should throw on invalid site colour in Get-DoESchoolSearchBase' {
            { Get-DoESchoolSearchBase -SiteCode 'E5363S01' -SiteColour 'INVALID' -ErrorAction Stop } | Should -Throw
        }
        
        It 'Should throw on out of range server number' {
            { Get-DoeSchoolServerName -SiteCode 'E5363S01' -ServerNumber 1000 -ErrorAction Stop } | Should -Throw
        }
    }
}

Describe 'Active Directory Integration' {
    Context 'Get-DoEComputer' {
        It 'Should have required parameters' {
            $command = Get-Command Get-DoEComputer
            $command.Parameters.ContainsKey('Name') | Should -Be $true
            $command.Parameters.ContainsKey('SiteCode') | Should -Be $true
            $command.Parameters.ContainsKey('SiteColour') | Should -Be $true
            $command.Parameters.ContainsKey('Properties') | Should -Be $true
        }

        It 'Should support pipeline input for Name' {
            $command = Get-Command Get-DoEComputer
            $command.Parameters['Name'].Attributes.ValueFromPipeline | Should -Be $true
        }

        It 'Should have ComputerName alias for Name parameter' {
            $command = Get-Command Get-DoEComputer
            $command.Parameters['Name'].Aliases | Should -Contain 'ComputerName'
        }

        It 'Should validate site code format' {
            $command = Get-Command Get-DoEComputer
            $command.Parameters['SiteCode'].Attributes.ScriptBlock | Should -Not -BeNullOrEmpty
        }

        It 'Should validate site colour' {
            $command = Get-Command Get-DoEComputer
            $command.Parameters['SiteColour'].Attributes.ScriptBlock | Should -Not -BeNullOrEmpty
        }

        It 'Should have IncludeAllComputers switch' {
            $command = Get-Command Get-DoEComputer
            $command.Parameters.ContainsKey('IncludeAllComputers') | Should -Be $true
            $command.Parameters['IncludeAllComputers'].SwitchParameter | Should -Be $true
        }
    }
}

Describe 'Intune Device Management' {
    Context 'Get-DoEIntuneDevice' {
        BeforeAll {
            # Mock Microsoft Graph cmdlets for testing
            Mock Get-MgContext {
                return @{ Scopes = @('DeviceManagementManagedDevices.Read.All') }
            } -ModuleName DoE.Tools

            Mock Get-MgDeviceManagementManagedDevice {
                return @{
                    Id         = '12345678-1234-1234-1234-123456789012'
                    DeviceName = 'MSA1B2C3D4E5F6'
                }
            } -ModuleName DoE.Tools
        }

        It 'Should have required parameters' {
            $command = Get-Command Get-DoEIntuneDevice
            $command.Parameters.ContainsKey('ComputerName') | Should -Be $true
            $command.Parameters.ContainsKey('Property') | Should -Be $true
            $command.Parameters.ContainsKey('AllowMultiple') | Should -Be $true
        }

        It 'Should support pipeline input' {
            $command = Get-Command Get-DoEIntuneDevice
            $command.Parameters['ComputerName'].Attributes.ValueFromPipeline | Should -Be $true
        }
    }

    Context 'Remove-DoEIntuneDevice' {
        It 'Should have required parameters' {
            $command = Get-Command Remove-DoEIntuneDevice
            $command.Parameters.ContainsKey('DeviceId') | Should -Be $true
            $command.Parameters.ContainsKey('DeviceName') | Should -Be $true
            $command.Parameters.ContainsKey('Force') | Should -Be $true
        }

        It 'Should support ShouldProcess' {
            $command = Get-Command Remove-DoEIntuneDevice
            $command.Parameters.ContainsKey('WhatIf') | Should -Be $true
            $command.Parameters.ContainsKey('Confirm') | Should -Be $true
        }

        It 'Should have High confirm impact' {
            $command = Get-Command Remove-DoEIntuneDevice
            $command.ScriptBlock.Attributes.ConfirmImpact | Should -Be 'High'
        }
    }

    Context 'Remove-DoEAutopilotDevice' {
        It 'Should have required parameters' {
            $command = Get-Command Remove-DoEAutopilotDevice
            $command.Parameters.ContainsKey('DeviceId') | Should -Be $true
            $command.Parameters.ContainsKey('SerialNumber') | Should -Be $true
            $command.Parameters.ContainsKey('Force') | Should -Be $true
        }

        It 'Should support ShouldProcess' {
            $command = Get-Command Remove-DoEAutopilotDevice
            $command.Parameters.ContainsKey('WhatIf') | Should -Be $true
            $command.Parameters.ContainsKey('Confirm') | Should -Be $true
        }

        It 'Should have High confirm impact' {
            $command = Get-Command Remove-DoEAutopilotDevice
            $command.ScriptBlock.Attributes.ConfirmImpact | Should -Be 'High'
        }
    }

    Context 'Remove-DoEDeviceEnrollment' {
        It 'Should have required parameters' {
            $command = Get-Command Remove-DoEDeviceEnrollment
            $command.Parameters.ContainsKey('DeviceName') | Should -Be $true
            $command.Parameters.ContainsKey('IntuneDeviceId') | Should -Be $true
            $command.Parameters.ContainsKey('Force') | Should -Be $true
            $command.Parameters.ContainsKey('SkipIntune') | Should -Be $true
            $command.Parameters.ContainsKey('SkipAutopilot') | Should -Be $true
        }

        It 'Should support ShouldProcess' {
            $command = Get-Command Remove-DoEDeviceEnrollment
            $command.Parameters.ContainsKey('WhatIf') | Should -Be $true
            $command.Parameters.ContainsKey('Confirm') | Should -Be $true
        }

        It 'Should return PSCustomObject' {
            $command = Get-Command Remove-DoEDeviceEnrollment
            $command.OutputType.Name | Should -Contain 'PSCustomObject'
        }
    }
}

Describe 'Cross-Platform Compatibility' {
    Context 'Module loads on current platform' {
        It 'Should load module successfully' {
            Get-Module -Name DoE.Tools | Should -Not -BeNullOrEmpty
        }

        It 'Should detect platform correctly' {
            $env = Get-DoEEnvironment

            # At least one platform flag should be true
            ($env.IsWindows -or $env.IsMacOS -or $env.IsLinux) | Should -Be $true
        }
    }
}
