# Installs the Rocket Team ED template into every SolidWorks version on this PC that can open it.
# Install.bat runs this. From a command line you can skip the questions:
#   .\Install.bat -Name "Asha Rao" -Contact 9876543210
#   .\Install.bat -NoQuestions
# If SolidWorks keeps its sheet formats somewhere unusual, name the folder:
#   .\Install.bat -SheetFormatFolder "D:\My formats"

param(
    [string]$Name,
    [string]$Contact,
    [string]$SheetFormatFolder,
    [switch]$NoQuestions
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'solidworks.ps1')

# The template folder has two files for every page: a .slddrt for the sheet size list, and a .DRWDOT,
# which is a ready-made drawing with that page on it. New pages are picked up without any changes here.
$templateFolder = Join-Path (Split-Path -Parent $PSScriptRoot) 'template'

# The two title block texts that get swapped for a person's details
$nameText    = 'Your Name'
$contactText = 'Phone No.'

# Extra sheets in a drawing look for the page here. This path never changes between SolidWorks versions.
$sharedFolder = Join-Path $env:ProgramData 'RocketTeam'

# Fills in the title block by driving SolidWorks
$fillTitleBlock = @'
using System;
using SolidWorks.Interop.sldworks;
using SolidWorks.Interop.swconst;

namespace RocketTeam
{
    public static class TitleBlockFiller
    {
        // Opens SolidWorks, and makes it list the templates when someone chooses Make Drawing from Part
        public static void ShowTemplates(int version) { Start(version); }

        static SldWorks Start(int version)
        {
            SldWorks sw = (SldWorks)Activator.CreateInstance(Type.GetTypeFromProgID("SldWorks.Application." + version, true));
            string answered = sw.RevisionNumber();
            if (!answered.StartsWith(version + ".")) throw new Exception("a different SolidWorks version is running");
            sw.Visible = true;
            sw.UserControl = true;    // leaves SolidWorks open afterwards
            sw.SetUserPreferenceToggle((int)swUserPreferenceToggle_e.swAlwaysUseDefaultTemplates, false);
            return sw;
        }

        public static void Fill(int version, string[] drawings, string[] sheetFormats, string[] find, string[] replace, int[] oldSize, int[] newSize)
        {
            SldWorks sw = Start(version);
            for (int i = 0; i < drawings.Length; i++) FillPage(sw, drawings[i], sheetFormats[i], find, replace, oldSize, newSize);
        }

        static void FillPage(SldWorks sw, string drawing, string sheetFormat, string[] find, string[] replace, int[] oldSize, int[] newSize)
        {
            int errors = 0, warnings = 0;
            ModelDoc2 model = (ModelDoc2)sw.OpenDoc6(drawing, (int)swDocumentTypes_e.swDocDRAWING, (int)swOpenDocOptions_e.swOpenDocOptions_Silent, "", ref errors, ref warnings);
            if (model == null) throw new Exception("SolidWorks could not open the template, error " + errors);
            try
            {
                DrawingDoc draw = (DrawingDoc)model;
                draw.EditTemplate();
                object[] notes = ((View)draw.GetFirstView()).GetNotes() as object[];
                for (int i = 0; i < find.Length; i++)
                {
                    Note note = null;
                    if (notes != null)
                        foreach (object candidate in notes)
                            if (String.Equals((((Note)candidate).GetText() ?? "").Trim(), find[i], StringComparison.OrdinalIgnoreCase)) { note = (Note)candidate; break; }
                    if (note == null) throw new Exception("the title block has no box that says '" + find[i] + "'");

                    note.PropertyLinkedText = replace[i];
                    if (!(note.PropertyLinkedText ?? "").Contains(replace[i])) throw new Exception("SolidWorks did not accept '" + replace[i] + "'");
                    if (newSize[i] != oldSize[i]) Shrink(note, oldSize[i], newSize[i]);
                }
                model.ClearSelection2(true);
                draw.EditSheet();

                if (!((Sheet)draw.GetCurrentSheet()).SaveFormat(sheetFormat)) throw new Exception("SolidWorks could not save the page");
                if (!model.Save3((int)swSaveAsOptions_e.swSaveAsOptions_Silent, ref errors, ref warnings)) throw new Exception("SolidWorks could not save the template, error " + errors);
            }
            finally { sw.CloseDoc(model.GetTitle()); }
        }

        // Makes long text smaller and keeps it vertically centred in its box
        static void Shrink(Note note, int oldSize, int newSize)
        {
            Annotation annotation = (Annotation)note.GetAnnotation();
            TextFormat format = (TextFormat)annotation.GetTextFormat(0);
            format.CharHeightInPts = newSize;
            annotation.SetTextFormat(0, false, format);
            double[] at = annotation.GetPosition() as double[];
            if (at != null) annotation.SetPosition2(at[0], at[1] - (oldSize - newSize) * 0.0254 / 72 / 2, at[2]);
        }
    }
}
'@

# Century Gothic letter widths for the characters 32 to 126, in thousandths of the text size
$letterWidths = 277, 295, 309, 554, 554, 775, 757, 351, 369, 369, 425, 606, 277, 332, 277, 437,
    554, 554, 554, 554, 554, 554, 554, 554, 554, 554, 277, 277, 606, 606, 606, 591,
    867, 740, 574, 813, 744, 536, 485, 872, 683, 226, 482, 591, 462, 919, 740, 869,
    592, 871, 607, 498, 426, 655, 702, 960, 609, 592, 480, 351, 605, 351, 606, 500,
    351, 683, 682, 647, 685, 650, 314, 673, 610, 200, 203, 502, 200, 938, 610, 655,
    682, 682, 301, 388, 339, 608, 554, 831, 480, 536, 425, 351, 672, 351, 606

# How big the text in a title block box is, and how many mm of room it has. Read from the layout,
# so it stays right when the layout changes.
function Get-Box([string]$Text, $Size, $Room) {
    try {
        $layout = Import-PowerShellDataFile -LiteralPath (Join-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'change-the-template') 'layout.psd1')
        $box = @($layout.Boxes | Where-Object { $_.Text -eq $Text })[0]
        $right = $layout.BlockWidth
        foreach ($line in $layout.Lines) {
            $x1, $y1, $x2, $y2 = $line -split ',' | ForEach-Object { [double]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) }
            $nextToText = [math]::Min($y1, $y2) -lt $box.Y -and [math]::Max($y1, $y2) -ge $box.Y
            if ($x1 -eq $x2 -and $nextToText -and $x1 -gt $box.X -and $x1 -lt $right) { $right = $x1 }
        }
        if ($box.Size -ge 1 -and $right - $box.X -gt 5) { $Size = $box.Size; $Room = $right - $box.X - 0.6 }
    }
    catch { Write-Verbose $_.Exception.Message }    # the sizes passed in still work for the original layout
    return @{ Text = $Text; Size = [int]$Size; Room = $Room }
}

# The largest whole text size that still fits the box
function Get-FittingSize([string]$Text, $Box) {
    $width = 0
    foreach ($letter in $Text.ToCharArray()) {
        $index = [int]$letter - 32
        if ($index -ge 0 -and $index -lt $letterWidths.Count) { $width += $letterWidths[$index] } else { $width += 750 }
    }
    $size = $Box.Size
    while ($size -gt 6 -and $width / 1000 * $size * 25.4 / 72 -gt $Box.Room) { $size-- }
    return $size
}

# Tidies typed text and drops characters that mean something special in SolidWorks notes
function Get-CleanText([string]$Text) {
    return (($Text -replace '[<>"$\x00-\x1F]', '') -replace '\s+', ' ').Trim()
}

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

$work = $null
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

    # 3. Work on copies, so the download itself never changes
    $work = Join-Path ([IO.Path]::GetTempPath()) ('RocketTeamED_' + [guid]::NewGuid().ToString('N'))
    $standard = Join-Path $work 'standard'
    $personal = Join-Path $work 'personal'
    foreach ($folder in $standard, $personal) {
        New-Item -ItemType Directory -Path $folder | Out-Null
        foreach ($page in $pages) {
            foreach ($file in "$page.slddrt", "$page.DRWDOT") {
                $copy = Join-Path $folder $file
                Copy-Item -LiteralPath (Join-Path $templateFolder $file) -Destination $copy
                (Get-Item -LiteralPath $copy).IsReadOnly = $false
            }
        }
    }

    # 4. Fill in this person's details, using the oldest SolidWorks here that can open the template
    $solidWorks = Get-SolidWorks | Where-Object { $_.Year -ge $madeIn } | Select-Object -First 1
    if ($solidWorks -and -not $NoQuestions -and -not $Name -and -not $Contact) {
        Write-Host ''
        Write-Host '  Your name and number can be filled in on every new drawing.'
        Write-Host '  Press Enter to leave either one out.'
        $Name    = Read-Host '    Name'
        $Contact = Read-Host '    Phone number or email'
        Write-Host ''
    }
    $Name    = Get-CleanText $Name
    $Contact = Get-CleanText $Contact

    $personalYear = 0
    $listed = $false    # whether SolidWorks now lists the templates for Make Drawing from Part
    if ($Name -or $Contact) {
        $find = @(); $replace = @(); $oldSize = @(); $newSize = @()
        $nameBox    = Get-Box -Text $nameText -Size 16 -Room 41
        $contactBox = Get-Box -Text $contactText -Size 14 -Room 27.7
        foreach ($item in @(@{ Box = $nameBox; Value = $Name }, @{ Box = $contactBox; Value = $Contact })) {
            if (-not $item.Value) { continue }
            $find    += $item.Box.Text
            $replace += $item.Value
            $oldSize += $item.Box.Size
            $newSize += Get-FittingSize $item.Value $item.Box
        }
        try {
            if (-not $solidWorks) { throw 'SolidWorks could not be started from here' }
            Write-Host "  Filling in your details. SolidWorks $($solidWorks.Year) will open, which can take a minute or two."
            Write-Host '  Please leave it alone until this window says Done.'
            Add-Type -Path $solidWorks.Library
            Add-Type -TypeDefinition $fillTitleBlock -ReferencedAssemblies $solidWorks.Library -IgnoreWarnings
            $drawings     = [string[]]@($pages | ForEach-Object { Join-Path $personal "$_.DRWDOT" })
            $sheetFormats = [string[]]@($pages | ForEach-Object { Join-Path $personal "$_.slddrt" })
            [RocketTeam.TitleBlockFiller]::Fill($solidWorks.Number, $drawings, $sheetFormats,
                [string[]]$find, [string[]]$replace, [int[]]$oldSize, [int[]]$newSize)
            $personalYear = $solidWorks.Year
            $listed = $true
        }
        catch {
            $reason = $_.Exception
            while ($reason.InnerException) { $reason = $reason.InnerException }
            Write-Host "  Could not fill in your details ($($reason.Message.Trim().TrimEnd('.')))." -ForegroundColor Yellow
            Write-Host '  Installing the standard version instead. You can type your name in each drawing,'
            Write-Host '  or close SolidWorks and run this again.'
        }
    }
    elseif ($solidWorks -and -not $NoQuestions) {
        try {
            Write-Host "  SolidWorks $($solidWorks.Year) will open to change one setting, which can take a minute."
            Add-Type -Path $solidWorks.Library
            Add-Type -TypeDefinition $fillTitleBlock -ReferencedAssemblies $solidWorks.Library -IgnoreWarnings
            [RocketTeam.TitleBlockFiller]::ShowTemplates($solidWorks.Number)
            $listed = $true
        }
        catch { Write-Verbose $_.Exception.Message }    # the closing message says how to do it by hand
    }

    # 5. Copy everything into place
    $copies = @()
    $sharedSource = $personal
    foreach ($target in $targets) {
        # Pages with a person's details can only go into the version that filled them in, or a newer one
        $source = $personal
        if ($personalYear -eq 0 -or ($target.Year -ne 0 -and $target.Year -lt $personalYear)) { $source = $standard; $sharedSource = $standard }
        foreach ($page in $pages) {
            foreach ($folder in $target.Sheets) {
                $copies += @{ From = Join-Path $source "$page.slddrt"; To = [IO.Path]::Combine($folder, "$page.slddrt") }
            }
            if ($target.Templates) {
                $copies += @{ From = Join-Path $source "$page.DRWDOT"; To = [IO.Path]::Combine($target.Templates, "$page.DRWDOT") }
            }
        }
    }
    foreach ($page in $pages) {
        $copies += @{ From = Join-Path $sharedSource "$page.slddrt"; To = [IO.Path]::Combine($sharedFolder, "$page.slddrt") }
    }

    $failed = @(Copy-WithCheck $copies)
    if ($failed.Count -gt 0) {
        Write-Host '  These files could not be copied:' -ForegroundColor Yellow
        foreach ($copy in $failed) { Write-Host "    $($copy.To)" }
        throw 'Try again as administrator: right-click PowerShell or Install.bat and choose "Run as administrator". Or see "Install by hand" in README.md.'
    }

    Write-Host ''
    Write-Host '  Done.' -ForegroundColor Green
    Write-Host ''
    Write-Host '  To start a drawing in SolidWorks:'
    if ($listed) {
        Write-Host '    open your part, then File > Make Drawing from Part'
        Write-Host '  or without a part:'
    }
    if (@($targets | Where-Object { $_.Templates }).Count -gt 0) {
        Write-Host '    File > New > Advanced'
        Write-Host '  or, if you like the sheet size list:'
    }
    Write-Host '    File > New > Drawing, then untick "Only show standard formats"'
    Write-Host ''
    Write-Host '  Then pick one of these:'
    foreach ($page in $pages) { Write-Host "    $page" }
    if (-not $listed) {
        Write-Host ''
        Write-Host '  To see them under File > Make Drawing from Part too, go to Tools > Options > Default Templates'
        Write-Host '  and choose "Prompt user to select document template".'
    }
}
catch {
    Write-Host ''
    Write-Host "  Stopped: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
}
finally {
    if ($work -and (Test-Path -LiteralPath $work)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
exit $exitCode
