# Used by install.ps1. Sets up the IITBRT ED window (app\RocketTeamED.cs) for the person who is signed in.

$appFolder  = Join-Path $env:LOCALAPPDATA 'RocketTeamED'
$appProgram = Join-Path $appFolder 'RocketTeamED.exe'

# The window, if it is running. Leaves out the ones of other people who are signed in to the same PC.
function Get-App {
    $session = (Get-Process -Id $PID).SessionId
    Get-Process -Name 'RocketTeamED' -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }
}

# Asks the window to close, and closes it if it doesn't
function Stop-App {
    if (-not (Get-App)) { return }
    $wish = Join-Path $appFolder 'wish.txt'
    Set-Content -LiteralPath $wish -Value 'quit'
    foreach ($try in 1..20) {
        Start-Sleep -Milliseconds 250
        if (-not (Get-App)) { return }
    }
    Get-App | Stop-Process -Force
    Start-Sleep -Milliseconds 500
    if (Test-Path -LiteralPath $wish) { Remove-Item -LiteralPath $wish -Force }
}

# Turns the source into a program, with the compiler that is part of Windows
function Build-App($Source, $Icon) {
    $compiler = 'Framework64', 'Framework' | ForEach-Object { Join-Path $env:SystemRoot "Microsoft.NET\$_\v4.0.30319\csc.exe" } |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $compiler) { throw 'the compiler that belongs to Windows is missing' }
    $result = & $compiler /nologo /target:winexe /optimize+ "/out:$appProgram" "/win32icon:$Icon" `
        /reference:System.Core.dll /reference:System.Drawing.dll /reference:System.Windows.Forms.dll /reference:Microsoft.CSharp.dll $Source
    if ($LASTEXITCODE -ne 0) { throw "it could not be built: $($result | Select-Object -Last 1)" }
}

# Works out how much room every box in the title block has, in the form the window reads
function Get-AppLayout([string]$Root) {
    $culture = [Globalization.CultureInfo]::InvariantCulture
    $layout  = Import-PowerShellDataFile -LiteralPath (Join-Path $Root 'change-the-template\layout.psd1')
    $lines   = foreach ($line in $layout.Lines) { , @($line -split ',' | ForEach-Object { [double]::Parse($_, $culture) }) }

    # The box around a point: the nearest lines to the left, right, top and bottom
    function Get-Room($X, $Y) {
        $left = 0; $right = $layout.BlockWidth; $bottom = 0; $top = $layout.BlockHeight
        foreach ($line in $lines) {
            $x1, $y1, $x2, $y2 = $line
            if ($x1 -eq $x2 -and [math]::Min($y1, $y2) -lt $Y -and [math]::Max($y1, $y2) -ge $Y) {
                if ($x1 -gt $X) { $right = [math]::Min($right, $x1) } else { $left = [math]::Max($left, $x1) }
            }
            if ($y1 -eq $y2 -and [math]::Min($x1, $x2) -le $X -and [math]::Max($x1, $x2) -ge $X) {
                if ($y1 -ge $Y) { $top = [math]::Min($top, $y1) } else { $bottom = [math]::Max($bottom, $y1) }
            }
        }
        return @{ Left = $left; Right = $right; Height = $top - $bottom; Middle = ($top + $bottom) / 2 }
    }

    "teamemail=$($layout.TeamEmail)"
    "margin=$($layout.Margin.ToString($culture))"
    "blockwidth=$($layout.BlockWidth.ToString($culture))"
    $number = 0
    foreach ($box in $layout.Boxes) {
        $number++
        $room = Get-Room $box.X $box.Y
        [string]::Format($culture, 'box{0:00}={1}|{2}|{3}|{4:0.##}|{5}|{6}|{7}', $number, $box.X, $box.Y, $box.Size, ($room.Right - $box.X - 0.6), $room.Height, $room.Middle, $box.Text)
    }
    foreach ($box in $layout.Automatic) {
        if ($box.Text -notlike '*SW-File Name*') { continue }
        $room = Get-Room $box.X $box.Y      # this text is centred, so it can use the box on both sides
        [string]::Format($culture, 'partname={0}|{1}|{2}|{3:0.##}|{4}|{5}|part name', $box.X, $box.Y, $box.Size, (2 * [math]::Min($room.Right - $box.X, $box.X - $room.Left) - 2), $room.Height, $room.Middle)
    }
}

# The number SolidWorks uses for "Always use these default document templates"
function Get-TemplateSetting {
    try {
        $solidWorks = Get-SolidWorks | Select-Object -First 1
        $names = [Reflection.Assembly]::LoadFrom($solidWorks.Library[1]).GetType('SolidWorks.Interop.swconst.swUserPreferenceToggle_e')
        return [int][Enum]::Parse($names, 'swAlwaysUseDefaultTemplates')
    }
    catch { return 0 }
}

function New-Shortcut($Path, $Arguments) {
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($Path)
    $shortcut.TargetPath = $appProgram
    $shortcut.Arguments = $Arguments
    $shortcut.WorkingDirectory = $appFolder
    $shortcut.Description = 'Name and contact for Rocket Team drawings'
    $shortcut.Save()
}

function Install-App([string]$Root, $Copies, $Details, [switch]$Quiet) {
    if (-not (Test-Path -LiteralPath $appFolder)) { New-Item -ItemType Directory -Path $appFolder | Out-Null }
    Stop-App
    $icon = Join-Path $appFolder 'app.ico'
    Copy-Item -LiteralPath (Join-Path $Root 'app\app.ico') -Destination $icon -Force
    foreach ($script in 'remove.ps1', 'online.ps1') { Copy-Item -LiteralPath (Join-Path $Root $script) -Destination $appFolder -Force }
    Build-App -Source (Join-Path $Root 'app\RocketTeamED.cs') -Icon $icon

    # What the window needs to know: the layout, where updates come from, and which version this is.
    # GitHub puts the version in the name of the folder inside its ZIP.
    $online = Get-Content -LiteralPath (Join-Path $Root 'online.ps1') -Raw
    $facts = @("repository=$([regex]::Match($online, "repository = '([^']+)'").Groups[1].Value)", "askfortemplate=$(Get-TemplateSetting)") + @(Get-AppLayout $Root)
    Set-Content -LiteralPath (Join-Path $appFolder 'layout.txt') -Value $facts -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $appFolder 'version.txt') -Value ([regex]::Match((Split-Path -Leaf $Root), '[0-9a-f]{40}$').Value)

    # What remove.ps1 has to delete. Keeps what earlier versions installed.
    $list = Join-Path $appFolder 'installed.txt'
    $files = @($Copies | ForEach-Object { $_.To })
    if (Test-Path -LiteralPath $list) { $files += @(Get-Content -LiteralPath $list) }
    Set-Content -LiteralPath $list -Value ($files | Where-Object { $_ } | Sort-Object -Unique) -Encoding UTF8

    # Details given on the command line. Anything filled in earlier stays.
    $saved = Join-Path $appFolder 'details.txt'
    $known = @()
    if (Test-Path -LiteralPath $saved) { $known = @(Get-Content -LiteralPath $saved -Encoding UTF8) }
    foreach ($key in 'name', 'firstname', 'initials', 'phone', 'email') {
        $value = (([string]$Details[$key]) -replace '[<>$|\x00-\x1F]', '' -replace '\s+', ' ').Trim()
        if ($value) { $known = @($known | Where-Object { $_ -notlike "$key=*" }) + "$key=$value" }
    }
    if ($known.Count -gt 0) { Set-Content -LiteralPath $saved -Value $known -Encoding UTF8 }

    foreach ($place in 'Programs', 'Startup') {      # the name it had at first
        $old = Join-Path ([Environment]::GetFolderPath($place)) 'Rocket Team ED.lnk'
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Force }
    }
    New-Shortcut -Path (Join-Path ([Environment]::GetFolderPath('Programs')) 'IITBRT ED.lnk') -Arguments ''
    New-Shortcut -Path (Join-Path ([Environment]::GetFolderPath('Startup')) 'IITBRT ED.lnk') -Arguments '/background'

    # Starts in its own folder, so that it doesn't keep the downloaded one in use
    $hasName = @($known | Where-Object { $_ -match '^name=.' }).Count -gt 0
    $how = if ($hasName -or $Quiet) { '/background' } else { '/details' }

    # In an administrator window this would start as administrator too, and then Windows keeps it away from SolidWorks.
    # Explorer starts it the normal way.
    $me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if ($me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        $place = if ($how -eq '/background') { 'Startup' } else { 'Programs' }
        $link = Join-Path ([Environment]::GetFolderPath($place)) 'IITBRT ED.lnk'
        try { Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList """$link""" } catch { Write-Verbose $_.Exception.Message }
        foreach ($try in 1..20) {
            Start-Sleep -Milliseconds 250
            if (Get-App) { return }
        }
    }
    Start-Process -FilePath $appProgram -ArgumentList $how -WorkingDirectory $appFolder
}
