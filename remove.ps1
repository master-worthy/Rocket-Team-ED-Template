# Removes everything the IITBRT ED template put on this PC. Drawings stay as they are.
# To run it, use "Remove from this PC" in the IITBRT ED window, or paste this line into PowerShell:
#   irm https://raw.githubusercontent.com/master-worthy/Rocket-Team-ED-Template/HEAD/remove.ps1 | iex

param([switch]$Yes)

& {
    param([bool]$Sure)
    $ErrorActionPreference = 'Stop'

    # The IITBRT ED window, if it is running. Leaves out the ones of other people who are signed in to the same PC.
    function Get-App {
        $session = (Get-Process -Id $PID).SessionId
        Get-Process -Name 'RocketTeamED' -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }
    }

    # Deletes files, and asks Windows for permission only if a folder needs it. Returns what is left.
    function Remove-WithCheck($Paths) {
        $there = @($Paths | Where-Object { $_ -and (Test-Path -LiteralPath $_) })
        foreach ($path in $there) { try { Remove-Item -LiteralPath $path -Force } catch { Write-Verbose $_.Exception.Message } }
        $left = @($there | Where-Object { Test-Path -LiteralPath $_ })
        if ($left.Count -gt 0) {
            Write-Host '  Windows needs your permission to delete from the SolidWorks folder. Click Yes when it asks.'
            $commands = ($left | ForEach-Object { "del /f /q ""$_""" }) -join ' & '
            try { Start-Process -FilePath "$env:SystemRoot\System32\cmd.exe" -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList "/c ""$commands""" }
            catch { Write-Verbose $_.Exception.Message }
        }
        return @($left | Where-Object { Test-Path -LiteralPath $_ })
    }

    try {
        Write-Host ''
        Write-Host '  IITBRT ED template: remove' -ForegroundColor Cyan
        Write-Host ''
        if (-not $Sure) {
            Write-Host '  This removes the IITBRT ED pages, the IITBRT ED window and your details from this PC.'
            Write-Host '  Drawings you have already made stay as they are.'
            if ((Read-Host '  Go ahead? (y/n)').Trim() -notmatch '^y') { Write-Host '  Nothing was removed.'; return }
            Write-Host ''
        }

        # 1. Close the window. This script can't stand in the folder that it is going to delete.
        Set-Location -Path "$env:SystemDrive\"
        [Environment]::CurrentDirectory = "$env:SystemDrive\"
        $app = Join-Path $env:LOCALAPPDATA 'RocketTeamED'
        if (Get-App) {
            if (Test-Path -LiteralPath $app) { Set-Content -LiteralPath (Join-Path $app 'wish.txt') -Value 'quit' }
            foreach ($try in 1..20) {
                Start-Sleep -Milliseconds 250
                if (-not (Get-App)) { break }
            }
            Get-App | Stop-Process -Force
        }

        # 2. The pages: the ones the installer wrote down, and any others with the same kind of name
        $base = Join-Path $env:ProgramData 'SOLIDWORKS'
        $shared = Join-Path $env:ProgramData 'RocketTeam'
        $pages = @()
        $list = Join-Path $app 'installed.txt'
        if (Test-Path -LiteralPath $list) { $pages += @(Get-Content -LiteralPath $list | Where-Object { (Split-Path -Leaf $_) -like 'Rocket_Team_ED_*' }) }
        foreach ($pattern in (Join-Path $base '*\lang\*\sheetformat\Rocket_Team_ED_A?_*.slddrt'), (Join-Path $base '*\templates\Rocket_Team_ED_A?_*.DRWDOT'), (Join-Path $shared 'Rocket_Team_ED_*.slddrt')) {
            $pages += @(Get-ChildItem -Path $pattern -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        }

        # Older pages that didn't come from this installer. Only the owner knows if those can go.
        $older = @((Join-Path $base '*\lang\*\sheetformat\Rocket_Team_ED_*.slddrt'), (Join-Path $base '*\templates\Rocket_Team_ED_*.DRWDOT') |
            ForEach-Object { Get-ChildItem -Path $_ -ErrorAction SilentlyContinue } | ForEach-Object { $_.FullName } | Where-Object { $pages -notcontains $_ })
        foreach ($page in $older) {
            Write-Host "  There is also an older page: $page"
            if ((Read-Host '  Delete it too? (y/n)').Trim() -match '^y') { $pages += $page }
        }
        $left = @(Remove-WithCheck ($pages | Sort-Object -Unique))

        # 3. The window, its shortcuts and the details
        foreach ($place in 'Programs', 'Startup') {
            foreach ($name in 'IITBRT ED.lnk', 'Rocket Team ED.lnk') {      # the new and the old name
                $shortcut = Join-Path ([Environment]::GetFolderPath($place)) $name
                if (Test-Path -LiteralPath $shortcut) { Remove-Item -LiteralPath $shortcut -Force }
            }
        }
        foreach ($try in 1..10) {       # Windows can hold on to a program for a moment after it closes
            if (-not (Test-Path -LiteralPath $app)) { break }
            try { Remove-Item -LiteralPath $app -Recurse -Force }
            catch { if ($try -eq 10) { throw }; Start-Sleep -Milliseconds 500 }
        }
        if ((Test-Path -LiteralPath $shared) -and @(Get-ChildItem -LiteralPath $shared -Force).Count -eq 0) { Remove-Item -LiteralPath $shared -Force }

        if ($left.Count -gt 0) {
            Write-Host '  These files could not be deleted. Close SolidWorks and run this again:' -ForegroundColor Yellow
            foreach ($page in $left) { Write-Host "    $page" }
        }
        else {
            Write-Host '  Done. Everything is gone.' -ForegroundColor Green
            Write-Host ''
            Write-Host '  If SolidWorks still asks which template to use and you don''t want that, go to Tools > Options >'
            Write-Host '  Default Templates and choose "Always use these default document templates".'
        }
    }
    catch {
        Write-Host ''
        Write-Host "  Stopped: $($_.Exception.Message)" -ForegroundColor Red
    }
    if ($Sure) { Write-Host ''; Read-Host '  Press Enter to close this window' | Out-Null }
} ([bool]$Yes)
