<#
    Guards the ordering between the Defender self-check and the CLI language reset.

    -VerifyDefenderRemoval is a read-only path this fork adds, and it is expected to honour
    -Language like the GUI does. Upstream resets $script:Lang to en-US for every CLI run, so if
    the self-check ever drifts below that reset the report silently turns English while the
    surrounding template still looks localized. Asserting it with the AST keeps the check
    independent of how the surrounding statements are formatted.
#>
BeforeAll {
    $script:mainScriptPath = Join-Path $PSScriptRoot '..\Win11Debloat.ps1'
    $tokens = $null
    $parseErrors = $null
    $script:mainAst = [System.Management.Automation.Language.Parser]::ParseFile(
        (Resolve-Path -LiteralPath $script:mainScriptPath).Path, [ref]$tokens, [ref]$parseErrors)
}

Describe 'Defender self-check language routing' {
    It 'parses the main script without errors' {
        $script:mainAst | Should -Not -BeNullOrEmpty
    }

    It 'runs -VerifyDefenderRemoval before the CLI language is reset to English' {
        $verifyBranch = $script:mainAst.Find({
                param($node)
                $node -is [System.Management.Automation.Language.IfStatementAst] -and
                $node.Extent.Text -match "ContainsKey\('VerifyDefenderRemoval'\)"
            }, $true)

        $englishResets = @($script:mainAst.FindAll({
                    param($node)
                    $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and
                    $node.Left.Extent.Text -eq '$script:Lang' -and
                    $node.Right.Extent.Text -match "'en-US'"
                }, $true))

        $verifyBranch | Should -Not -BeNullOrEmpty -Because 'the self-check branch must exist'
        $englishResets.Count | Should -BeGreaterThan 0 -Because 'CLI runs reset the language to English'

        # The first reset is the CLI one; a later one inside the GUI fallback does not matter.
        $firstReset = ($englishResets | Sort-Object { $_.Extent.StartOffset })[0]
        $verifyBranch.Extent.StartOffset |
            Should -BeLessThan $firstReset.Extent.StartOffset -Because 'the self-check must read -Language, not the forced CLI language'
    }
}
