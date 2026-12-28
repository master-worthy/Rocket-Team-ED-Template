# Rebuilds every page of the Rocket Team ED template from layout.psd1 and logo.png.
# Rebuild_Template.bat runs this. README.md in this folder explains how to use it.
#
# It uses the oldest SolidWorks on this PC (2025 or newer), so the result works for as many people as possible.
# To pick another version:   .\Rebuild_Template.bat -Year 2027

param([int]$Year)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path (Join-Path $root 'scripts') 'solidworks.ps1')

$templateFolder = Join-Path $root 'template'
$fileName       = 'Rocket_Team_ED_'     # followed by the name of the page

# Extra sheets in a drawing look for their page here. Install.bat puts a copy there on every PC.
$sharedFolder = 'C:\ProgramData\RocketTeam'

$templateBuilder = @'
using System;
using System.IO;
using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks;
using SolidWorks.Interop.swconst;

namespace RocketTeam
{
    // Draws the template in SolidWorks. Distances are in millimetres.
    public class TemplateBuilder
    {
        readonly SldWorks sw;
        ModelDoc2 model;
        DrawingDoc draw;

        public TemplateBuilder(int version)
        {
            sw = (SldWorks)Activator.CreateInstance(Type.GetTypeFromProgID("SldWorks.Application." + version, true));
            string answered = sw.RevisionNumber();
            if (!answered.StartsWith(version + ".")) throw new Exception("A different SolidWorks version is running. Close it and try again.");
            sw.Visible = true;
            sw.UserControl = true;    // leaves SolidWorks open afterwards
        }

        // Starts a blank page in ISO and millimetres. Projection: 1 = first angle, 3 = third angle, 0 = as in the base drawing.
        // Returns true if the page ends up in first angle.
        public bool NewPage(string baseDrawing, double width, double height, int projection)
        {
            if (!File.Exists(baseDrawing)) baseDrawing = sw.GetUserPreferenceStringValue((int)swUserPreferenceStringValue_e.swDefaultTemplateDrawing);
            if (String.IsNullOrEmpty(baseDrawing) || !File.Exists(baseDrawing))
                throw new Exception("SolidWorks has no normal drawing template to start from. Set one in Tools > Options > Default Templates.");

            int custom = (int)swDwgPaperSizes_e.swDwgPapersUserDefined;
            model = (ModelDoc2)sw.NewDocument(baseDrawing, custom, width / 1000, height / 1000);
            if (model == null) throw new Exception("SolidWorks could not start a drawing from " + baseDrawing);
            draw = (DrawingDoc)model;

            Sheet sheet = (Sheet)draw.GetCurrentSheet();
            double[] current = (double[])sheet.GetProperties2();
            bool firstAngle = projection == 0 ? current[4] != 0 : projection == 1;
            if (!draw.SetupSheet5(sheet.GetName(), custom, (int)swDwgTemplates_e.swDwgTemplateNone, 1, 1, firstAngle, "", width / 1000, height / 1000, "", true))
                throw new Exception("SolidWorks did not accept the page size.");

            model.Extension.SetUserPreferenceInteger((int)swUserPreferenceIntegerValue_e.swDetailingDimensionStandard, 0, (int)swDetailingStandard_e.swDetailingStandardISO);
            model.Extension.SetUserPreferenceInteger((int)swUserPreferenceIntegerValue_e.swUnitSystem, 0, (int)swUnitSystem_e.swUnitSystem_MMGS);

            draw.EditTemplate();
            model.ClearSelection2(true);
            return firstAngle;
        }

        public void Line(double x1, double y1, double x2, double y2, bool thick)
        {
            model.SketchManager.AddToDB = true;
            SketchSegment line = (SketchSegment)model.SketchManager.CreateLine(x1 / 1000, y1 / 1000, 0, x2 / 1000, y2 / 1000, 0);
            model.SketchManager.AddToDB = false;
            if (line == null) throw new Exception("SolidWorks could not draw the line from " + x1 + ", " + y1 + " to " + x2 + ", " + y2);
            model.ClearSelection2(true);
            line.Select4(false, null);
            draw.SetLineColor(0);
            if (thick) draw.SetLineWidthCustom(0.001); else draw.SetLineWidth((int)swLineWeights_e.swLW_THIN);
            model.ClearSelection2(true);
        }

        public void Text(string text, double x, double y, int size, string font, bool centred)
        {
            model.ClearSelection2(true);
            Note note = (Note)model.InsertNote(text);
            if (note == null) throw new Exception("SolidWorks could not add the text: " + text);
            Annotation annotation = (Annotation)note.GetAnnotation();
            TextFormat format = (TextFormat)annotation.GetTextFormat(0);
            format.TypeFaceName = font;
            format.CharHeightInPts = size;
            annotation.SetTextFormat(0, false, format);
            note.SetTextJustification((int)(centred ? swTextJustification_e.swTextJustificationCenter : swTextJustification_e.swTextJustificationLeft));
            annotation.SetPosition2(x / 1000, y / 1000, 0);
            model.ClearSelection2(true);
        }

        public void Picture(string file, double x, double y, double width, double height)
        {
            model.ClearSelection2(true);
            SketchPicture picture = (SketchPicture)model.SketchManager.InsertSketchPicture(file);
            if (picture == null) throw new Exception("SolidWorks could not insert the logo.");

            // SolidWorks adds a thick dashed line to every new picture, its "scale tool". Scripts have no switch for it,
            // but it goes away if you leave the sheet format before you place the picture. Keep this order.
            draw.EditSheet();
            bool placed = Place(picture, x, y, width, height);
            draw.EditTemplate();
            if (!placed) Place(picture, x, y, width, height);
            model.ClearSelection2(true);
        }

        static bool Place(SketchPicture picture, double x, double y, double width, double height)
        {
            try
            {
                bool sized = picture.SetSize(width / 1000, height / 1000, true);
                bool moved = picture.SetOrigin(x / 1000, y / 1000);
                return sized && moved;
            }
            catch (COMException) { return false; }
        }

        // Saves the page as a drawing template and opens that file. The last steps only work on a saved file.
        public void SaveAndReopen(string drawing)
        {
            int errors = 0, warnings = 0;
            draw.EditSheet();
            model.ForceRebuild3(false);
            model.ViewZoomtofit2();
            if (!model.Extension.SaveAs(drawing, (int)swSaveAsVersion_e.swSaveAsCurrentVersion, (int)swSaveAsOptions_e.swSaveAsOptions_Silent, null, ref errors, ref warnings))
                throw new Exception("SolidWorks could not save the template, error " + errors);
            Close();

            model = (ModelDoc2)sw.OpenDoc6(drawing, (int)swDocumentTypes_e.swDocDRAWING, (int)swOpenDocOptions_e.swOpenDocOptions_Silent, "", ref errors, ref warnings);
            if (model == null) throw new Exception("SolidWorks could not reopen the template, error " + errors);
            draw = (DrawingDoc)model;
            draw.EditTemplate();
            model.ViewZoomtofit2();
        }

        // Turns the given texts into boxes people can type in
        public int TypingBoxes(string[] texts)
        {
            draw.EditTemplate();
            Sheet sheet = (Sheet)draw.GetCurrentSheet();
            object[] notes = ((View)draw.GetFirstView()).GetNotes() as object[];
            DispatchWrapper[] boxes = new DispatchWrapper[texts.Length];
            for (int i = 0; i < texts.Length; i++)
            {
                Note match = null;
                if (notes != null)
                    foreach (object candidate in notes)
                        if (String.Equals((((Note)candidate).GetText() ?? "").Trim(), texts[i].Trim(), StringComparison.OrdinalIgnoreCase)) { match = (Note)candidate; break; }
                if (match == null) throw new Exception("The text '" + texts[i] + "' did not make it onto the page.");
                boxes[i] = new DispatchWrapper(match);
            }

            model.ClearSelection2(true);
            TitleBlock block = (TitleBlock)sheet.InsertTitleBlock(boxes);
            if (block == null)
            {
                draw.EditSheet();    // some versions only accept it from here
                block = (TitleBlock)sheet.InsertTitleBlock(boxes);
            }
            if (block == null) throw new Exception("SolidWorks did not create the typing boxes.");
            model.ClearSelection2(true);
            draw.EditSheet();
            model.ViewZoomtofit2();
            return block.GetNoteCount();
        }

        // Makes extra sheets in the same drawing use this page too. Returns false if this SolidWorks doesn't offer that.
        // The option is spelled differently in some versions, so it is looked up by name.
        public bool UseForExtraSheets(string page)
        {
            swUserPreferenceStringValue_e file;
            swUserPreferenceToggle_e use;
            if (!Enum.TryParse("swFileLocationsNewSheetFormat", out file)) return false;
            if (!Enum.TryParse("swDrawingSheetsUseDifferentSheetFormat", out use)
                && !Enum.TryParse("swDrawingSheetUseDifferentSheetFormat", out use)) return false;
            model.Extension.SetUserPreferenceToggle((int)use, 0, true);
            model.Extension.SetUserPreferenceString((int)file, 0, page);
            return String.Equals(model.Extension.GetUserPreferenceString((int)file, 0), page, StringComparison.OrdinalIgnoreCase);
        }

        public void SavePage(string sheetFormat)
        {
            if (!((Sheet)draw.GetCurrentSheet()).SaveFormat(sheetFormat)) throw new Exception("SolidWorks could not save the page.");
        }

        public void SaveDrawing()
        {
            int errors = 0, warnings = 0;
            if (!model.Save3((int)swSaveAsOptions_e.swSaveAsOptions_Silent, ref errors, ref warnings))
                throw new Exception("SolidWorks could not save the template, error " + errors);
        }

        public void Close()
        {
            if (model == null) return;
            sw.CloseDoc(model.GetTitle());
            model = null;
        }
    }
}
'@

# Reads layout.psd1, and says where to look if there is a typing mistake in it
function Read-Layout([string]$Path) {
    $words = $null
    $mistakes = $null
    $tree = [Management.Automation.Language.Parser]::ParseFile($Path, [ref]$words, [ref]$mistakes)
    if ($mistakes.Count -gt 0) {
        # Most mistakes also make PowerShell complain about the very first bracket. That line is never the real one.
        $opening = ($words | Where-Object { $_.Kind -eq 'AtCurly' } | Select-Object -First 1).Extent.StartLineNumber
        $useful = @($mistakes | Where-Object { $_.Extent.StartLineNumber -ne $opening })
        if ($useful.Count -eq 0) { throw 'layout.psd1: the last } at the end of the file is missing.' }
        $line = ($useful | ForEach-Object { $_.Extent.StartLineNumber } | Measure-Object -Minimum).Minimum
        if (@($useful | Where-Object { $_.ErrorId -ne 'MissingEndParenthesisInSubexpression' }).Count -eq 0) {
            throw "layout.psd1: a closing bracket ) is missing somewhere above line $line."
        }
        throw "layout.psd1: there is a typing mistake in line $line or just above it. Look for a missing quote, bracket, ; or = sign."
    }
    # Anything that isn't a number, or a text in quotes, looks like a command to PowerShell
    $odd = $tree.Find({ $args[0] -is [Management.Automation.Language.CommandAst] }, $true)
    if ($odd) {
        throw "layout.psd1: in line $($odd.Extent.StartLineNumber) or just above it, something is not a number and not a text in quotes."
    }
    try { return Import-PowerShellDataFile -LiteralPath $Path }
    catch { throw 'layout.psd1: something in this file could not be read. Compare it with the last version that worked.' }
}

function Test-Number($Value) {
    return $Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal]
}

# Turns '0, 45, 160, 45' into four numbers
function ConvertTo-LineEnds([string]$Line) {
    $numbers = @($Line -split ',' | ForEach-Object {
        $number = 0.0
        if (-not [double]::TryParse($_.Trim(), 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) {
            throw "layout.psd1: the line '$($Line.Trim())' has something in it that isn't a number."
        }
        $number
    })
    if ($numbers.Count -ne 4) { throw "layout.psd1: the line '$($Line.Trim())' needs four numbers: X, Y, X, Y." }
    return $numbers
}

# Catches typing mistakes before SolidWorks opens
function Test-Layout($Layout) {
    foreach ($name in 'Pages', 'Margin', 'Projection', 'BlockWidth', 'BlockHeight', 'Lines', 'Headings', 'Boxes', 'Automatic', 'Logo', 'HeadingFont', 'BoxFont') {
        if (-not $Layout.ContainsKey($name)) { throw "layout.psd1: $name is missing." }
    }
    foreach ($name in 'Margin', 'BlockWidth', 'BlockHeight') {
        if (-not (Test-Number $Layout[$name])) { throw "layout.psd1: $name has to be a number, such as 2.5" }
    }
    foreach ($name in 'X', 'Y', 'Width', 'Height') {
        if (-not (Test-Number $Layout.Logo[$name])) { throw "layout.psd1: $name of the logo has to be a number, such as 34.2" }
    }
    if ($Layout.Projection -notin 'first angle', 'third angle', 'same as SolidWorks') {
        throw "layout.psd1: Projection has to be 'first angle', 'third angle' or 'same as SolidWorks'."
    }
    if (@($Layout.Pages).Count -eq 0) { throw 'layout.psd1: Pages needs at least one page.' }
    $names = @{}
    foreach ($page in $Layout.Pages) {
        if ([string]$page.Name -notmatch '^[A-Za-z0-9_]+$') { throw "layout.psd1: the page name '$($page.Name)' can only have letters, digits and _" }
        if ($names[$page.Name]) { throw "layout.psd1: there are two pages called '$($page.Name)'." }
        $names[$page.Name] = $true
        foreach ($name in 'Width', 'Height') {
            if (-not (Test-Number $page[$name])) { throw "layout.psd1: $name of the page '$($page.Name)' has to be a number, such as 297" }
        }
        if ($Layout.BlockWidth + 2 * $Layout.Margin -gt $page.Width -or $Layout.BlockHeight + 2 * $Layout.Margin -gt $page.Height) {
            throw "layout.psd1: the title block doesn't fit on the page '$($page.Name)'. The page is too small, or its width or height is wrong."
        }
    }
    $seen = @{}
    foreach ($item in @($Layout.Headings) + @($Layout.Boxes) + @($Layout.Automatic)) {
        foreach ($name in 'Text', 'X', 'Y', 'Size') {
            if (-not $item.ContainsKey($name)) { throw "layout.psd1: the text '$($item.Text)' has no $name." }
            if ($name -ne 'Text' -and -not (Test-Number $item[$name])) { throw "layout.psd1: $name of '$($item.Text)' has to be a number, such as 28.4" }
        }
        if ($item.Size -ne [math]::Floor($item.Size) -or $item.Size -lt 1) { throw "layout.psd1: Size of '$($item.Text)' has to be a whole number." }
        if ($item.X -lt 0 -or $item.X -gt $Layout.BlockWidth -or $item.Y -lt 0 -or $item.Y -gt $Layout.BlockHeight) {
            throw "layout.psd1: '$($item.Text)' is outside the title block. X goes from 0 to $($Layout.BlockWidth), Y from 0 to $($Layout.BlockHeight)."
        }
        if ($seen[$item.Text]) { throw "layout.psd1: '$($item.Text)' is there twice. Every text has to be different." }
        $seen[$item.Text] = $true
    }
    foreach ($line in $Layout.Lines) {
        $ends = ConvertTo-LineEnds $line
        if ($ends[0] -lt 0 -or $ends[2] -lt 0 -or $ends[0] -gt $Layout.BlockWidth -or $ends[2] -gt $Layout.BlockWidth -or
            $ends[1] -lt 0 -or $ends[3] -lt 0 -or $ends[1] -gt $Layout.BlockHeight -or $ends[3] -gt $Layout.BlockHeight) {
            throw "layout.psd1: the line '$($line.Trim())' goes outside the title block."
        }
    }
    foreach ($needed in 'Your Name', 'Phone No.') {
        if (@($Layout.Boxes | Where-Object { $_.Text -eq $needed }).Count -ne 1) {
            throw "layout.psd1: Boxes needs one box that says '$needed'. The Rocket Team ED window swaps it for each person's details."
        }
    }
}

# Centres the logo on white, in the shape of its area, at a size that prints sharply but keeps drawings small
function New-LogoPicture($Source, $Target, [double]$Width, [double]$Height) {
    Add-Type -AssemblyName System.Drawing
    $logo = [System.Drawing.Image]::FromFile($Source)
    try {
        $pixelsWide = 2048
        $pixelsHigh = [int][math]::Round($pixelsWide * $Height / $Width)
        $scale = [math]::Min($pixelsWide / $logo.Width, $pixelsHigh / $logo.Height)
        $logoWide = $logo.Width * $scale
        $logoHigh = $logo.Height * $scale
        $canvas = New-Object System.Drawing.Bitmap $pixelsWide, $pixelsHigh, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
        $pen = [System.Drawing.Graphics]::FromImage($canvas)
        try {
            $pen.Clear([System.Drawing.Color]::White)
            $pen.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $area = New-Object System.Drawing.RectangleF ([single](($pixelsWide - $logoWide) / 2)), ([single](($pixelsHigh - $logoHigh) / 2)), ([single]$logoWide), ([single]$logoHigh)
            $pen.DrawImage($logo, $area)
            $canvas.Save($Target, [System.Drawing.Imaging.ImageFormat]::Png)
        }
        finally { $pen.Dispose(); $canvas.Dispose() }
    }
    finally { $logo.Dispose() }
}

# Waits while you look at the page. The dashed line next to the logo is the one thing the script can't check by itself.
function Wait-ForLook([string]$PageName) {
    $text = @(
        "Look at the page $PageName in SolidWorks."
        ''
        'Is there a thick dashed line next to the logo? Then put it away:'
        '   1. Double-click the logo.'
        '   2. In the panel on the left, untick "Enable scale tool".'
        '   3. Click the green tick.'
        ''
        'Click OK here when there is no dashed line.'
    ) -join "`n"
    $alwaysOnTop = 4096
    (New-Object -ComObject WScript.Shell).Popup($text, 0, 'Rocket Team ED template', $alwaysOnTop) | Out-Null
}

# Draws one page and saves both of its files. Returns what the summary needs.
function New-Page($Builder, $Layout, $Page, [string]$BaseDrawing, [string]$Picture) {
    $sheetFormat = Join-Path $templateFolder "$fileName$($Page.Name).slddrt"
    $drawing     = Join-Path $templateFolder "$fileName$($Page.Name).DRWDOT"

    $projection = @{ 'first angle' = 1; 'third angle' = 3; 'same as SolidWorks' = 0 }[$Layout.Projection]
    $firstAngle = $Builder.NewPage($BaseDrawing, $Page.Width, $Page.Height, $projection)

    # The border
    $near  = $Layout.Margin
    $right = $Page.Width - $Layout.Margin
    $top   = $Page.Height - $Layout.Margin
    $Builder.Line($near, $near, $right, $near, $true)
    $Builder.Line($right, $near, $right, $top, $true)
    $Builder.Line($right, $top, $near, $top, $true)
    $Builder.Line($near, $top, $near, $near, $true)

    # The title block, in the bottom-right corner of the border
    $left   = $right - $Layout.BlockWidth
    $bottom = $near
    foreach ($line in $Layout.Lines) {
        $ends = ConvertTo-LineEnds $line
        $Builder.Line($left + $ends[0], $bottom + $ends[1], $left + $ends[2], $bottom + $ends[3], $false)
    }
    foreach ($item in $Layout.Headings)  { $Builder.Text($item.Text, $left + $item.X, $bottom + $item.Y, $item.Size, $Layout.HeadingFont, $false) }
    foreach ($item in $Layout.Boxes)     { $Builder.Text($item.Text, $left + $item.X, $bottom + $item.Y, $item.Size, $Layout.BoxFont, $false) }
    foreach ($item in $Layout.Automatic) { $Builder.Text($item.Text, $left + $item.X, $bottom + $item.Y, $item.Size, $Layout.BoxFont, $true) }
    $Builder.Picture($Picture, $left + $Layout.Logo.X, $bottom + $Layout.Logo.Y, $Layout.Logo.Width, $Layout.Logo.Height)

    $Builder.SaveAndReopen($drawing)
    Wait-ForLook $Page.Name
    $boxCount = $Builder.TypingBoxes([string[]]@($Layout.Boxes | ForEach-Object { $_.Text }))
    $Builder.SavePage($sheetFormat)

    # Extra sheets get the same page. SolidWorks may only accept that if the file is already there.
    $shared = Join-Path $sharedFolder (Split-Path -Leaf $sheetFormat)
    try {
        if (-not (Test-Path -LiteralPath $sharedFolder)) { New-Item -ItemType Directory -Path $sharedFolder | Out-Null }
        Copy-Item -LiteralPath $sheetFormat -Destination $shared -Force
    }
    catch { Write-Verbose $_.Exception.Message }
    $extraSheets = $Builder.UseForExtraSheets($shared)
    $Builder.SaveDrawing()
    $Builder.Close()

    foreach ($file in $sheetFormat, $drawing) {
        if (-not (Test-Path -LiteralPath $file) -or (Get-Item -LiteralPath $file).Length -lt 10KB) { throw "$(Split-Path -Leaf $file) was not saved properly." }
    }
    return @{ FirstAngle = $firstAngle; Boxes = $boxCount; ExtraSheets = $extraSheets; File = $sheetFormat }
}

function Get-TemplateFile {
    if (Test-Path -LiteralPath $templateFolder) {
        Get-ChildItem -LiteralPath $templateFolder -File | Where-Object { $_.Name -like 'Rocket_Team_ED*' -and $_.Extension -in '.slddrt', '.DRWDOT' }
    }
}

$work = $null
$builder = $null
$changing = $false
$exitCode = 0
try {
    Write-Host ''
    Write-Host '  Rocket Team ED template: rebuild' -ForegroundColor Cyan
    Write-Host ''

    # 1. Read and check the layout
    $layout = Read-Layout (Join-Path $PSScriptRoot 'layout.psd1')
    Test-Layout $layout
    $logo = Join-Path $PSScriptRoot 'logo.png'
    if (-not (Test-Path -LiteralPath $logo)) { throw 'logo.png is missing from the change-the-template folder.' }

    # 2. Choose the SolidWorks version
    $installed = @(Get-SolidWorks)
    if ($installed.Count -eq 0) { throw 'SolidWorks 2025 or newer was not found on this PC.' }
    $solidWorks = $installed[0]
    if ($Year) {
        $solidWorks = $installed | Where-Object { $_.Year -eq $Year } | Select-Object -First 1
        if (-not $solidWorks) { throw "SolidWorks $Year was not found on this PC. Installed: $(($installed | ForEach-Object { $_.Year }) -join ', ')." }
    }
    $worksFrom = 0
    foreach ($file in Get-TemplateFile) { $worksFrom = [math]::Max($worksFrom, (Get-FileYear $file.FullName)) }
    if ($worksFrom -eq 0) { $worksFrom = 2025 }
    if ($solidWorks.Year -gt $worksFrom) {
        Write-Host "  Careful: the template works in SolidWorks $worksFrom and newer. If you rebuild it here," -ForegroundColor Yellow
        Write-Host "  it will only work in SolidWorks $($solidWorks.Year) and newer. Nobody on an older version can use it." -ForegroundColor Yellow
        if ((Read-Host '  Go ahead? (y/n)').Trim() -notmatch '^y') { throw 'Nothing was changed.' }
        Write-Host ''
    }

    # 3. Get everything ready, and keep the old files in case something goes wrong
    $work = Join-Path ([IO.Path]::GetTempPath()) ('RocketTeamED_' + [guid]::NewGuid().ToString('N'))
    $oldFiles = Join-Path $work 'old'
    New-Item -ItemType Directory -Path $oldFiles | Out-Null
    $picture = Join-Path $work 'logo.png'
    New-LogoPicture $logo $picture $layout.Logo.Width $layout.Logo.Height
    if (-not (Test-Path -LiteralPath $templateFolder)) { New-Item -ItemType Directory -Path $templateFolder | Out-Null }
    $before = @(Get-TemplateFile)
    foreach ($file in $before) { Copy-Item -LiteralPath $file.FullName -Destination $oldFiles }
    $changing = $true
    foreach ($file in $before) {
        try { Remove-Item -LiteralPath $file.FullName -Force }
        catch { throw "$($file.Name) is in use. Close it in SolidWorks and try again." }
    }

    # 4. Draw every page
    Write-Host "  Using SolidWorks $($solidWorks.Year). It opens by itself and draws the pages."
    Write-Host '  At each page a message asks you to look at the logo.'
    Write-Host '  Apart from that, please leave SolidWorks alone until this window says Done.'
    Add-Type -Path $solidWorks.Library
    Add-Type -TypeDefinition $templateBuilder -ReferencedAssemblies $solidWorks.Library -IgnoreWarnings
    $builder = New-Object RocketTeam.TemplateBuilder $solidWorks.Number
    $baseDrawing = [IO.Path]::Combine($env:ProgramData, "SOLIDWORKS\SOLIDWORKS $($solidWorks.Year)\templates\Drawing.drwdot")
    $results = @()
    foreach ($page in $layout.Pages) {
        Write-Host "    Drawing $($page.Name) ..."
        $results += New-Page $builder $layout $page $baseDrawing $picture
    }

    # 5. Report
    $worksFrom = 0
    foreach ($result in $results) { $worksFrom = [math]::Max($worksFrom, (Get-FileYear $result.File)) }
    if ($worksFrom -eq 0) { $worksFrom = $solidWorks.Year }
    $changing = $false

    Write-Host ''
    Write-Host '  Done. The files in the template folder are new.' -ForegroundColor Green
    Write-Host ''
    foreach ($page in $layout.Pages) { Write-Host "    Page:          $($page.Name), $($page.Width) x $($page.Height) mm" }
    Write-Host "    Works in:      SolidWorks $worksFrom and newer"
    Write-Host "    Projection:    $(if ($results[0].FirstAngle) { 'first angle' } else { 'third angle' })"
    Write-Host "    Typing boxes:  $($results[0].Boxes) on each page"
    if (@($results | Where-Object { -not $_.ExtraSheets }).Count -gt 0) {
        Write-Host '    Extra sheets:  this SolidWorks did not accept the setting, so people pick the page themselves' -ForegroundColor Yellow
    }
    Write-Host ''
    Write-Host '  Next: run Install.bat in the main folder and try a drawing before you share it.'
}
catch {
    $reason = $_.Exception
    while ($reason.InnerException) { $reason = $reason.InnerException }
    Write-Host ''
    Write-Host "  Stopped: $($reason.Message)" -ForegroundColor Red
    $exitCode = 1
    if ($builder) { try { $builder.Close() } catch { Write-Verbose $_.Exception.Message } }
    if ($changing) {
        try {
            foreach ($file in Get-TemplateFile) { Remove-Item -LiteralPath $file.FullName -Force }
            foreach ($file in Get-ChildItem -LiteralPath $oldFiles -File) { Copy-Item -LiteralPath $file.FullName -Destination $templateFolder -Force }
            Write-Host '  The template folder is back to how it was.'
        }
        catch { Write-Host '  Could not put the old template files back. Get them again from GitHub or the team drive.' -ForegroundColor Yellow }
    }
}
finally {
    if ($work -and (Test-Path -LiteralPath $work)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
exit $exitCode
