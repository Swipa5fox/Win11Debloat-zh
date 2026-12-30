# Shows the CLI app removal menu and prompts the user to select which apps to remove.
function Show-CliAppRemoval {
    Write-CliHeader (Get-ConsoleText "App Removal")

    Write-Output (Get-ConsoleText "> Opening app selection form...")

    $result = Show-AppSelectionWindow

    if ($result -eq $true) {
        $appCount = @(Get-UniqueAppIds $script:SelectedApps).Count
        $targetUserName = Get-FriendlyTargetUserName
        if ($appCount -eq 1) {
            Write-Output (Get-ConsoleText "You have selected 1 app for removal for {0}" -FormatArgs @($targetUserName))
        }
        else {
            Write-Output (Get-ConsoleText "You have selected {0} apps for removal for {1}" -FormatArgs @($appCount, $targetUserName))
        }
        Add-Parameter 'RemoveApps'
        Add-Parameter 'Apps' ($script:SelectedApps -join ',')

        # Suppress prompt if Silent parameter was passed
        if (-not $Silent) {
            Write-Output ""
            Write-Output ""
            Write-Output (Get-ConsoleText "Press enter to remove the selected apps or press CTRL+C to quit...")
            Read-Host | Out-Null
            Write-CliHeader (Get-ConsoleText "App Removal")
        }

        # Save after the confirmation, so that cancelling keeps the previous settings
        Save-Settings
    }
    else {
        Write-Host (Get-ConsoleText "Selection was cancelled, no apps have been removed") -ForegroundColor Red
        Wait-ForKeyPress -ExitCode 3
    }
}