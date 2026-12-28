# Installs the Rocket Team ED pages into every SolidWorks version on this PC that can open them,
# and sets up the Rocket Team ED window, which puts a person's name and contact on each new drawing.
#
# online.ps1 and Install.bat run this. Options, for a command line:
#   .\Install.bat -Name "Asha Rao" -Phone 9876543210 -Email asha@example.com -TeamEmail asha@team.example
#   .\Install.bat -NoQuestions      doesn't open a window at the end
#   .\Install.bat -PagesOnly        installs the pages without the Rocket Team ED window
#   .\Install.bat -SheetFormatFolder "D:\My formats"      if SolidWorks keeps its sheet formats somewhere unusual

param(
    [string]$Name,
    [Alias('Contact')][string]$Phone,
    [string]$Email,
    [string]$TeamEmail,
    [string]$SheetFormatFolder,
    [switch]$NoQuestions,
    [switch]$PagesOnly
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'solidworks.ps1')
. (Join-Path $PSScriptRoot 'app.ps1')

# The template folder has two files for every page: a .slddrt for the sheet size list, and a .DRWDOT,
# which is a ready-made drawing with that page on it. New pages are picked up without any changes here.
$root = Split-Path -Parent $PSScriptRoot
$templateFolder = Join-Path $root 'template'

# Extra sheets in a drawing look for the page here. This path never changes between SolidWorks versions.
$sharedFolder = Join-Path $env:ProgramData 'RocketTeam'

# Every SolidWorks version keeps its own folders under C:\ProgramData\SOLIDWORKS
function Get-InstallTarget {
    $base = Join-Path $env:ProgramData 'SOLIDWORKS'
    if (-not (Test-Path -LiteralPath $base)) { return }
    foreach ($version in (Get-ChildItem -LiteralPath $base -Directory | Sort-Object Name)) {
        $sheets = @(Get-Item -Path (Join-Path $version.FullName 'lang\*\sheetformat') -ErrorAction SilentlyContinue)
        if ($sheets.Count -eq 0) { continue }
        $year = 0
        if ($version.Name -match '20\d\d') { $year = [int]$Matches[0] }
        $templates = Join-Path $version.FullName 'templates'
        if (-not (Test-Path -LiteralPath $templates)) { $templates = $null }
        [pscustomobject]@{
            Label     = $version.Name -replace '^SOLIDWORKS', 'SolidWorks'
            Year      = $year
            Sheets    = @($sheets | ForEach-Object { $_.FullName })
            Templates = $templates
        }
    }
}

function Test-SameFile($First, $Second) {
    if (-not (Test-Path -LiteralPath $Second)) { return $false }
    return (Get-FileHash -LiteralPath $First).Hash -eq (Get-FileHash -LiteralPath $Second).Hash
}

# Copies files, checks each one arrived, and asks Windows for permission only if a folder needs it.
# Returns the copies that didn't work.
function Copy-WithCheck($Copies) {
    foreach ($copy in $Copies) {
        try {
            $folder = Split-Path -Parent $copy.To
            if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder | Out-Null }
            Copy-Item -LiteralPath $copy.From -Destination $copy.To -Force
        }
        catch { Write-Verbose $_.Exception.Message }
    }
    $missing = @($Copies | Where-Object { -not (Test-SameFile $_.From $_.To) })
    if ($missing.Count -gt 0) {
        Write-Host '  Windows needs your permission to copy into the SolidWorks folder. Click Yes when it asks.'
        $commands = foreach ($copy in $missing) {
            $folder = Split-Path -Parent $copy.To
            "(if not exist ""$folder"" mkdir ""$folder"") & copy /y ""$($copy.From)"" ""$($copy.To)"""
        }
        try {
            Start-Process -FilePath "$env:SystemRoot\System32\cmd.exe" -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList "/c ""$($commands -join ' & ')"""
        }
        catch { Write-Verbose $_.Exception.Message }
        $missing = @($Copies | Where-Object { -not (Test-SameFile $_.From $_.To) })
    }
    return $missing
}

$exitCode = 0
try {
    Write-Host ''
    Write-Host '  Rocket Team ED template' -ForegroundColor Cyan
    Write-Host ''

    # 1. Check the download
    $again = 'Download everything again, and extract the ZIP before running Install.bat.'
    $pages = @()
    if (Test-Path -LiteralPath $templateFolder) {
        $pages = @(Get-ChildItem -LiteralPath $templateFolder -File | Where-Object { $_.Name -like 'Rocket_Team_ED*' -and $_.Extension -eq '.slddrt' } |
            Sort-Object Name | ForEach-Object { $_.BaseName })
    }
    if ($pages.Count -eq 0) { throw "The template folder has no Rocket Team pages in it. $again" }
    $madeIn = 2025
    foreach ($page in $pages) {
        foreach ($file in "$page.slddrt", "$page.DRWDOT") {
            $path = Join-Path $templateFolder $file
            if (-not (Test-Path -LiteralPath $path)) { throw "$file is missing from the template folder. $again" }
            if ((Get-Item -LiteralPath $path).Length -lt 10KB) { throw "$file looks damaged. $again" }
            $madeIn = [math]::Max($madeIn, (Get-FileYear $path))
        }
    }

    # 2. Find SolidWorks
    $found   = @(Get-InstallTarget)
    $targets = @($found | Where-Object { $_.Year -eq 0 -or $_.Year -ge $madeIn })
    foreach ($old in ($found | Where-Object { $_.Year -ne 0 -and $_.Year -lt $madeIn })) {
        Write-Host "  Skipping $($old.Label): this template needs SolidWorks $madeIn or newer." -ForegroundColor Yellow
    }
    if ($targets.Count -eq 0 -and -not $SheetFormatFolder) {
        Write-Host "  Could not find SolidWorks $madeIn or newer on this PC." -ForegroundColor Yellow
        Write-Host '  If it is installed, open it once, close it, and run this again.'
        if (-not $NoQuestions) {
            Write-Host ''
            Write-Host '  Still not found? In SolidWorks, go to Tools > Options > File Locations and choose'
            Write-Host '  Sheet Formats. Copy the folder it shows, paste it here, and press Enter.'
            $SheetFormatFolder = (Read-Host '    Folder (or just press Enter to stop)').Trim().Trim('"')
        }
        if (-not $SheetFormatFolder) { throw 'Nothing was installed.' }
    }
    if ($SheetFormatFolder) {
        if (-not (Test-Path -LiteralPath $SheetFormatFolder -PathType Container)) { throw "This folder doesn't exist: $SheetFormatFolder" }
        $targets += [pscustomobject]@{ Label = $SheetFormatFolder; Year = 0; Sheets = @($SheetFormatFolder); Templates = $null }
    }
    Write-Host "  Installing for: $(($targets | ForEach-Object { $_.Label }) -join ', ')"

    # 3. Copy the pages
    $copies = @()
    foreach ($page in $pages) {
        foreach ($target in $targets) {
            foreach ($folder in $target.Sheets) {
                $copies += @{ From = Join-Path $templateFolder "$page.slddrt"; To = [IO.Path]::Combine($folder, "$page.slddrt") }
            }
            if ($target.Templates) {
                $copies += @{ From = Join-Path $templateFolder "$page.DRWDOT"; To = [IO.Path]::Combine($target.Templates, "$page.DRWDOT") }
            }
        }
        $copies += @{ From = Join-Path $templateFolder "$page.slddrt"; To = [IO.Path]::Combine($sharedFolder, "$page.slddrt") }
    }
    $failed = @(Copy-WithCheck $copies)
    if ($failed.Count -gt 0) {
        Write-Host '  These files could not be copied:' -ForegroundColor Yellow
        foreach ($copy in $failed) { Write-Host "    $($copy.To)" }
        throw 'Try again as administrator: right-click PowerShell or Install.bat and choose "Run as administrator". Or see "Install by hand" in README.md.'
    }

    # 4. Set up the Rocket Team ED window. The pages also work without it.
    $window = $false
    if (-not $PagesOnly) {
        try {
            Install-App -Root $root -Copies $copies -Details @{ name = $Name; phone = $Phone; email = $Email; teamemail = $TeamEmail } -Quiet:$NoQuestions
            $window = $true
        }
        catch {
            Write-Host "  The Rocket Team ED window could not be set up ($($_.Exception.Message.Trim().TrimEnd('.')))." -ForegroundColor Yellow
            Write-Host '  The pages work without it: double-click the title block in a drawing and type your name.'
        }
    }

    Write-Host ''
    Write-Host '  Done.' -ForegroundColor Green
    Write-Host ''
    Write-Host '  In SolidWorks, open your part, choose File > Make Drawing from Part, and pick one of these:'
    foreach ($page in $pages) { Write-Host "    $page" }
    Write-Host ''
    if ($window) {
        Write-Host '  The Rocket Team ED window then asks which name and contact to put on the drawing.'
        Write-Host '  You can also open it yourself: look for Rocket Team ED in the Start menu.'
    }
    else {
        Write-Host '  If SolidWorks does not list them, go to Tools > Options > Default Templates and choose'
        Write-Host '  "Prompt user to select document template".'
    }
}
catch {
    Write-Host ''
    Write-Host "  Stopped: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
}
exit $exitCode
