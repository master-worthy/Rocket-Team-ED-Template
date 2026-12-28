# Installs the newest Rocket Team ED template straight from GitHub, so there is nothing to download or extract.
# To run it, paste this line into PowerShell:
#   irm https://raw.githubusercontent.com/master-worthy/Rocket-Team-ED-Template/HEAD/online.ps1 | iex

& {
    $repository = 'master-worthy/Rocket-Team-ED-Template'

    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'    # Windows PowerShell downloads much faster without its progress bar
    $folder = Join-Path ([IO.Path]::GetTempPath()) ('RocketTeamED_' + [guid]::NewGuid().ToString('N'))
    try {
        Write-Host ''
        Write-Host '  Getting the newest Rocket Team ED template from GitHub ...'
        New-Item -ItemType Directory -Path $folder | Out-Null
        $zip = Join-Path $folder 'template.zip'
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        try { Invoke-WebRequest "https://github.com/$repository/archive/HEAD.zip" -OutFile $zip -UseBasicParsing }
        catch { throw "the download didn't work. Check your internet connection and try again. ($($_.Exception.Message))" }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $folder)

        $installer = Get-ChildItem -LiteralPath $folder -Recurse -Filter 'install.ps1' | Select-Object -First 1
        if (-not $installer) { throw 'the installer is missing from the download. Tell whoever looks after the template.' }
        & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $installer.FullName
    }
    catch {
        Write-Host ''
        Write-Host "  Stopped: $($_.Exception.Message)" -ForegroundColor Red
    }
    finally {
        if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
