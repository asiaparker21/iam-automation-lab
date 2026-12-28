BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'modules' 'IamLab') -Force
    $roleMap = Get-Content (Join-Path $PSScriptRoot '..' 'config' 'role-map.json') -Raw | ConvertFrom-Json
    $domain  = 'contoso.onmicrosoft.com'
}

Describe 'Get-IamLabUpn' {
    It 'builds first.last in lowercase' {
        Get-IamLabUpn -FirstName 'Maya' -LastName 'Patel' -Domain $domain |
            Should -Be 'this-should-fail@contoso.onmicrosoft.com'
    }
    It 'removes accents and punctuation' {
        Get-IamLabUpn -FirstName 'José' -LastName "O'Brien" -Domain $domain |
            Should -Be 'jose.obrien@contoso.onmicrosoft.com'
    }
    It 'adds a number when the UPN is taken, whatever its case' {
        $taken = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        [void]$taken.Add('Maya.Patel@contoso.onmicrosoft.com')
        Get-IamLabUpn -FirstName 'Maya' -LastName 'Patel' -Domain $domain -ExistingUpns $taken |
            Should -Be 'maya.patel2@contoso.onmicrosoft.com'
    }
}

Describe 'Get-IamLabJmlAction' {
    BeforeAll {
        $enabledSales = [pscustomobject]@{ AccountEnabled = $true;  Department = 'Sales'; JobTitle = 'Rep' }
        $disabled     = [pscustomobject]@{ AccountEnabled = $false; Department = 'Sales'; JobTitle = 'Rep' }
    }
    It 'Joiner: active in HR, no account' {
        $hr = [pscustomobject]@{ EmployeeId = '1'; Status = 'Active'; Department = 'Sales'; JobTitle = 'Rep' }
        Get-IamLabJmlAction -HrRecord $hr | Should -Be 'Joiner'
    }
    It 'Mover: department changed' {
        $hr = [pscustomobject]@{ EmployeeId = '1'; Status = 'Active'; Department = 'Finance'; JobTitle = 'Rep' }
        Get-IamLabJmlAction -HrRecord $hr -EntraUser $enabledSales | Should -Be 'Mover'
    }
    It 'Leaver: terminated in HR, account still enabled' {
        $hr = [pscustomobject]@{ EmployeeId = '1'; Status = 'Terminated' }
        Get-IamLabJmlAction -HrRecord $hr -EntraUser $enabledSales | Should -Be 'Leaver'
    }
    It 'NoChange: terminated and already disabled' {
        $hr = [pscustomobject]@{ EmployeeId = '1'; Status = 'Terminated' }
        Get-IamLabJmlAction -HrRecord $hr -EntraUser $disabled | Should -Be 'NoChange'
    }
    It 'Rehire: active in HR, account disabled' {
        $hr = [pscustomobject]@{ EmployeeId = '1'; Status = 'Active'; Department = 'Sales'; JobTitle = 'Rep' }
        Get-IamLabJmlAction -HrRecord $hr -EntraUser $disabled | Should -Be 'Rehire'
    }
    It 'fails closed on an unknown status' {
        $hr = [pscustomobject]@{ EmployeeId = '1'; Status = 'OnLeave' }
        { Get-IamLabJmlAction -HrRecord $hr } | Should -Throw '*Unknown Status*'
    }
}

Describe 'Get-IamLabEntitlement' {
    It 'gives Finance staff the Finance groups plus the all-employee group' {
        $hr = [pscustomobject]@{ Department = 'Finance'; JobTitle = 'Financial Analyst' }
        (Get-IamLabEntitlement -HrRecord $hr -RoleMap $roleMap) -join ',' |
            Should -Be 'sg-iamlab-all-employees,sg-iamlab-app-expense-users,sg-iamlab-dept-finance'
    }
    It 'adds the managers group when the title contains Manager' {
        $hr = [pscustomobject]@{ Department = 'Finance'; JobTitle = 'Finance Manager' }
        Get-IamLabEntitlement -HrRecord $hr -RoleMap $roleMap | Should -Contain 'sg-iamlab-role-managers'
    }
    It 'gives an unmapped department only the all-employee group' {
        $hr = [pscustomobject]@{ Department = 'Executive'; JobTitle = 'Chief Executive Officer' }
        Get-IamLabEntitlement -HrRecord $hr -RoleMap $roleMap | Should -Be 'sg-iamlab-all-employees'
    }
}

Describe 'New-IamLabTempPassword' {
    It 'is 20 characters and has all four character types' {
        $pw = New-IamLabTempPassword
        $pw.Length | Should -Be 20
        $pw | Should -MatchExactly '[A-Z]'
        $pw | Should -MatchExactly '[a-z]'
        $pw | Should -Match '\d'
        $pw | Should -Match '[^A-Za-z0-9]'
    }
}