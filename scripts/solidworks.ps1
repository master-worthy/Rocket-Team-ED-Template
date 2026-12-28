# Shared by install.ps1 and rebuild_template.ps1.

# Lists the SolidWorks versions installed on this PC, oldest first.
# Each version registers itself as SldWorks.Application.<number>: 33 is 2025, 34 is 2026, 35 is 2027, and so on.
function Get-SolidWorks {
    $classes = 'Registry::HKEY_CLASSES_ROOT'
    foreach ($number in 33..70) {
        $key = Get-Item "$classes\SldWorks.Application.$number\CLSID" -ErrorAction SilentlyContinue
        if (-not $key) { continue }
        $server = Get-Item "$classes\CLSID\$($key.GetValue(''))\LocalServer32" -ErrorAction SilentlyContinue
        if (-not $server) { continue }
        if ([string]$server.GetValue('') -match '^\s*"?(.+?\.exe)') {
            # The library that lets scripts drive SolidWorks sits next to SLDWORKS.exe
            $folder = [IO.Path]::Combine([IO.Path]::GetDirectoryName($Matches[1]), 'api\redist')
            $library = 'SolidWorks.Interop.sldworks.dll', 'SolidWorks.Interop.swconst.dll' |
                ForEach-Object { [IO.Path]::Combine($folder, $_) }
            if ((Test-Path -LiteralPath $library[0]) -and (Test-Path -LiteralPath $library[1])) {
                [pscustomobject]@{ Year = 1992 + $number; Number = $number; Library = $library }
            }
        }
    }
}

# Tells which SolidWorks version saved a file, as a year. Returns 0 if it can't tell.
# This matters because a file only opens in the version that saved it, or a newer one.
function Get-FileYear($Path) {
    # Inside the file SolidWorks writes _MO_VERSION_18000 for 2025, 19000 for 2026, and so on.
    # The two halves of every byte are swapped, so "_MO_VERSION_" looks like this:
    $marker = '\xF5\xD4\xF4\xF5\x65\x54\x25\x35\x94\xF4\xE4\xF5'
    $digits = '([\x03\x13\x23\x33\x43\x53\x63\x73\x83\x93]{4,6})'

    $content = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($Path))
    $year = 0
    foreach ($match in [regex]::Matches($content, $marker + $digits)) {
        $number = -join ($match.Groups[1].Value.ToCharArray() | ForEach-Object { [int]$_ -shr 4 })
        $year = [math]::Max($year, 2007 + [math]::Floor([int]$number / 1000))
    }
    if ($year -ge 2015 -and $year -le 2100) { return [int]$year }
    return 0
}
