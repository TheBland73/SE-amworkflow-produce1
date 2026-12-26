#requires -Version 5.1
<#
.SYNOPSIS
Build a verified, self-contained Windows x64 release ZIP for the final game RUN AND GUN (internal release name EMBERLINE) with Godot 4.7.2.

.DESCRIPTION
The project path is read-only. Everything Godot imports/exports is written to an isolated
staging directory under -WorkRoot, with an isolated APPDATA containing the 4.7.2 templates.
The release preset and icons are overlaid into the staging copy, never into the project.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ProjectPath,
    [string]$GodotExe = $env:GODOT_EXE,
    [string]$Version = '',
    [string]$OutputDir = '',
    [string]$WorkRoot = '',
    [string]$TemplateDir = '',
    [string]$OverlayDir = '',
    [string]$PresetName = 'Windows Desktop',
    [string]$Repository = 'TheBland73/SE-amworkflow-produce1',
    [switch]$UseProjectPreset,
    [switch]$SkipSmokeTest
)

$ErrorActionPreference = 'Stop'
if (Test-Path variable:PSNativeCommandUseErrorActionPreference) { $PSNativeCommandUseErrorActionPreference = $false }
$ExpectedGodotVersion = '4.7.2.stable.official.ed1daf0bf'
$TemplateVersion = '4.7.2.stable'
$ExpectedReleaseTemplateSha256 = 'd34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562'
$ExpectedReleaseTemplateSize = 109268480
$ExpectedConsoleTemplateSha256 = '52bdcae9068e8d23b840e5c63b0c1798ffe2cb66144e5c4bc7af11fb8c8600df'
$ExpectedConsoleTemplateSize = 188928

function Get-Sha256([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Resolve-ExistingPath([string]$Path, [string]$What) {
    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path)) { throw "$What not found: $Path" }
    return (Resolve-Path -LiteralPath $Path).Path
}

$ReleaseRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path

if (-not $OverlayDir) {
    foreach ($candidate in @($ReleaseRoot, (Join-Path $ReleaseRoot 'overlay'))) {
        if (Test-Path -LiteralPath (Join-Path $candidate 'export_presets.cfg')) { $OverlayDir = $candidate; break }
    }
}
if (-not $OverlayDir) { throw "Could not locate overlay files (export_presets.cfg, icon.ico, RELEASE_README.md). Pass -OverlayDir." }
$OverlayDir = Resolve-ExistingPath $OverlayDir 'OverlayDir'

$ProjectPath = Resolve-ExistingPath $ProjectPath 'ProjectPath'
if (-not (Test-Path -LiteralPath (Join-Path $ProjectPath 'project.godot') -PathType Leaf)) {
    throw "ProjectPath does not contain project.godot: $ProjectPath"
}

if (-not $Version) { $Version = $env:RELEASE_VERSION }
if (-not $Version) {
    $versionFile = Join-Path $OverlayDir 'VERSION'
    if (Test-Path -LiteralPath $versionFile) { $Version = (Get-Content -LiteralPath $versionFile -Raw).Trim() }
}
if ($Version -notmatch '^\d+\.\d+\.\d+(?:[-.][0-9A-Za-z.-]+)?$') { throw "Invalid release version '$Version' (expected SemVer like 0.2.0)." }
$numeric = @(($Version -split '[-.]')[0..2] | ForEach-Object { [int]$_ })
if (($numeric | Where-Object { $_ -lt 0 -or $_ -gt 65535 }).Count -gt 0) { throw "Version '$Version' has a numeric component outside Windows 0..65535." }
$VersionQuad = (($numeric + @(0, 0, 0, 0))[0..3] -join '.')

if (-not $GodotExe) {
    $defaultGodot = 'D:\GoDot\Godot_v4.7.2-stable_win64.exe'
    if (Test-Path -LiteralPath $defaultGodot) { $GodotExe = $defaultGodot }
}
$GodotExe = Resolve-ExistingPath $GodotExe 'GodotExe (-GodotExe or GODOT_EXE)'
$versionOutput = (& $GodotExe --version 2>&1 | Out-String).Trim()
if ($LASTEXITCODE -ne 0) { throw "Godot --version failed with exit code $LASTEXITCODE`: $versionOutput" }
if ($versionOutput -ne $ExpectedGodotVersion) { throw "Godot version mismatch: got '$versionOutput', baseline is '$ExpectedGodotVersion'." }

if (-not $TemplateDir) {
    $candidates = @()
    if ($env:GODOT_TEMPLATES_DIR) { $candidates += $env:GODOT_TEMPLATES_DIR }
    $candidates += (Join-Path $ReleaseRoot "cache\templates\appdata\Godot\export_templates\$TemplateVersion")
    $candidates += (Join-Path $ReleaseRoot "cache\godot-appdata\Godot\export_templates\$TemplateVersion")
    if ($env:APPDATA) { $candidates += (Join-Path $env:APPDATA "Godot\export_templates\$TemplateVersion") }
    $candidates += (Join-Path $ReleaseRoot "Godot\export_templates\$TemplateVersion")
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath (Join-Path $candidate 'windows_release_x86_64.exe') -PathType Leaf)) { $TemplateDir = $candidate; break }
    }
}
$TemplateDir = Resolve-ExistingPath $TemplateDir 'TemplateDir (-TemplateDir / GODOT_TEMPLATES_DIR, or %APPDATA%\Godot\export_templates\4.7.2.stable)'
$templateVersionFile = Join-Path $TemplateDir 'version.txt'
if (-not (Test-Path -LiteralPath $templateVersionFile)) { throw "Templates missing version.txt: $TemplateDir" }
if ((Get-Content -LiteralPath $templateVersionFile -Raw).Trim() -ne $TemplateVersion) {
    throw "Template version.txt mismatch: expected '$TemplateVersion' in $TemplateDir"
}
$releaseTemplate = Join-Path $TemplateDir 'windows_release_x86_64.exe'
if (-not (Test-Path -LiteralPath $releaseTemplate -PathType Leaf)) { throw "Missing windows_release_x86_64.exe in $TemplateDir" }
$releaseTemplateSize = (Get-Item -LiteralPath $releaseTemplate).Length
if ($releaseTemplateSize -ne $ExpectedReleaseTemplateSize) { throw "Release template size $releaseTemplateSize != official $ExpectedReleaseTemplateSize bytes." }
$releaseTemplateSha256 = Get-Sha256 $releaseTemplate
if ($ExpectedReleaseTemplateSha256 -and $releaseTemplateSha256 -ne $ExpectedReleaseTemplateSha256) {
    throw "Release template SHA-256 mismatch: $releaseTemplateSha256 != pinned $ExpectedReleaseTemplateSha256"
}
$consoleTemplate = Join-Path $TemplateDir 'windows_release_x86_64_console.exe'
$hasConsoleWrapper = Test-Path -LiteralPath $consoleTemplate -PathType Leaf
if ($hasConsoleWrapper) {
    if ((Get-Item -LiteralPath $consoleTemplate).Length -ne $ExpectedConsoleTemplateSize) { throw 'Console wrapper template size mismatch.' }
    if ((Get-Sha256 $consoleTemplate) -ne $ExpectedConsoleTemplateSha256) { throw 'Console wrapper template SHA-256 mismatch.' }
}

if (-not $OutputDir) { $OutputDir = Join-Path $ReleaseRoot 'dist' }
if (-not $WorkRoot) { $WorkRoot = Join-Path $ReleaseRoot 'cache\build' }
$OutputDir = [IO.Path]::GetFullPath($OutputDir)
$WorkRoot = [IO.Path]::GetFullPath($WorkRoot)
New-Item -ItemType Directory -Force -Path $OutputDir, $WorkRoot | Out-Null
$RunRoot = [IO.Path]::GetFullPath((Join-Path $WorkRoot "v$Version"))
if (-not $RunRoot.StartsWith($WorkRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw "Unsafe run root: $RunRoot" }
if (Test-Path -LiteralPath $RunRoot) { Remove-Item -LiteralPath $RunRoot -Recurse -Force }
$Staging = Join-Path $RunRoot 'project'
$IsolatedAppData = Join-Path $RunRoot 'appdata'
$StagedTemplates = Join-Path $IsolatedAppData "Godot\export_templates\$TemplateVersion"
$ExportDir = Join-Path $RunRoot 'export'
$PackageDir = Join-Path $RunRoot 'package'
New-Item -ItemType Directory -Force -Path $Staging, $StagedTemplates, $ExportDir, $PackageDir | Out-Null

Write-Host "[build] Godot $versionOutput"
Write-Host "[build] project (read-only): $ProjectPath"
Write-Host "[build] templates: $TemplateDir (release sha256 $releaseTemplateSha256, console wrapper=$hasConsoleWrapper)"
Write-Host "[build] staging: $Staging"

# 1. Isolated copy of the project; never run Godot against the source/active worktree.
$rcArgs = @($ProjectPath, $Staging, '/MIR', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/XD', '.git', '.godot', '.se', 'runs', 'dist')
& robocopy @rcArgs | Out-Null
if ($LASTEXITCODE -gt 7) { throw "robocopy failed with exit code $LASTEXITCODE" }

# 2. Overlay fixed release preset + icons only into the staging copy.
$presetSrc = if ($UseProjectPreset) { Join-Path $Staging 'export_presets.cfg' } else { Join-Path $OverlayDir 'export_presets.cfg' }
if (-not (Test-Path -LiteralPath $presetSrc)) { throw "Missing export preset: $presetSrc" }
$presetText = [IO.File]::ReadAllText($presetSrc)
if (-not $UseProjectPreset) {
    $presetText = $presetText.Replace('{{VERSION_QUAD}}', $VersionQuad)
    if (-not $hasConsoleWrapper) { $presetText = $presetText -replace '(?m)^debug/export_console_wrapper=\d+\r?$', 'debug/export_console_wrapper=0' }
    [IO.File]::WriteAllText((Join-Path $Staging 'export_presets.cfg'), $presetText, [Text.UTF8Encoding]::new($false))
}
foreach ($iconName in @('icon.png', 'icon.ico')) {
    $iconSrc = Join-Path $OverlayDir $iconName
    if (-not (Test-Path -LiteralPath $iconSrc)) { throw "Missing overlay icon: $iconSrc" }
    $iconDst = Join-Path $Staging $iconName
    if (-not $UseProjectPreset -or -not (Test-Path -LiteralPath $iconDst)) { Copy-Item -LiteralPath $iconSrc -Destination $iconDst -Force }
}
$projectFile = Join-Path $Staging 'project.godot'
$projectText = [IO.File]::ReadAllText($projectFile)
if ($projectText -notmatch '(?m)^config/icon=') {
    $projectText = [regex]::new('(?m)^\[application\]\r?\n').Replace($projectText, "[application]`nconfig/icon=`"res://icon.png`"`n", 1)
}
if ($projectText -notmatch '(?m)^config/version=') {
    $projectText = [regex]::new('(?m)^\[application\]\r?\n').Replace($projectText, "[application]`nconfig/version=`"$Version`"`n", 1)
}
[IO.File]::WriteAllText($projectFile, $projectText, [Text.UTF8Encoding]::new($false))

# 3. Isolated APPDATA with only the exact 4.7.2 Windows template files Godot needs.
Copy-Item -LiteralPath $releaseTemplate -Destination (Join-Path $StagedTemplates 'windows_release_x86_64.exe') -Force
Copy-Item -LiteralPath $templateVersionFile -Destination (Join-Path $StagedTemplates 'version.txt') -Force
if ($hasConsoleWrapper) { Copy-Item -LiteralPath $consoleTemplate -Destination (Join-Path $StagedTemplates 'windows_release_x86_64_console.exe') -Force }
$oldAppData = $env:APPDATA
$env:APPDATA = $IsolatedAppData

function Invoke-GodotLogged([string[]]$GodotArguments, [string]$LogPath, [string]$Label) {
    $oldNativeEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'  # capture native stderr into the build log instead of aborting before the exit code is read
    $lines = & $GodotExe @GodotArguments 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $ErrorActionPreference = $oldNativeEap
    $text = ($lines -join "`n")
    [IO.File]::WriteAllText($LogPath, $text + "`n", [Text.UTF8Encoding]::new($false))
    if ($text) { Write-Host $text }
    if ($code -ne 0) { throw "$Label failed with exit code $code; see $LogPath" }
    return $text
}

try {
    # 4. Import resources as a fresh Godot cache inside staging only.
    Write-Host '[build] importing resources...'
    $importLogPath = Join-Path $RunRoot 'godot-import.log'
    $null = Invoke-GodotLogged @('--headless', '--path', $Staging, '--import') $importLogPath 'Godot import'
    if (-not (Test-Path -LiteralPath (Join-Path $Staging '.godot') -PathType Container)) { throw 'Godot import did not create a staging .godot cache.' }

    # 5. Export Windows x64 release with the official 4.7.2 template.
    $exportExe = Join-Path $ExportDir 'EMBERLINE.exe'
    Write-Host "[build] exporting release preset '$PresetName'..."
    $exportLogPath = Join-Path $RunRoot 'godot-export.log'
    $exportLog = Invoke-GodotLogged @('--headless', '--path', $Staging, '--export-release', $PresetName, $exportExe) $exportLogPath 'Godot export release'
    if ($exportLog -match '(?m)^ERROR(?:\:|\s)') { throw "Godot export log contains ERROR; see $exportLogPath" }
    if (-not (Test-Path -LiteralPath $exportExe -PathType Leaf)) { throw "Export did not produce $exportExe" }
    $exeInfo = Get-Item -LiteralPath $exportExe
    if ($exeInfo.Length -lt 50MB) { throw "Exported exe is unexpectedly small ($($exeInfo.Length) bytes); template/PCK embedding likely failed." }
    $fs = [IO.File]::OpenRead($exportExe)
    try {
        $mz = [byte[]]::new(2)
        if ($fs.Read($mz, 0, 2) -ne 2 -or $mz[0] -ne 0x4D -or $mz[1] -ne 0x5A) { throw 'Exported EMBERLINE.exe is not a PE executable (missing MZ header).' }
    } finally { $fs.Dispose() }
    $exportPck = Join-Path $ExportDir 'EMBERLINE.pck'
    $consoleExported = Join-Path $ExportDir 'EMBERLINE.console.exe'
    if (-not $hasConsoleWrapper -and (Test-Path -LiteralPath $consoleExported)) { $consoleExported = $null }
    if ($hasConsoleWrapper -and -not (Test-Path -LiteralPath $consoleExported)) { Write-Warning 'Console wrapper was requested but not produced by export.'; $consoleExported = $null }

    # 6. Smoke-test the actual exported executable with the headless engine.
    if (-not $SkipSmokeTest) {
        Write-Host '[build] smoke test: EMBERLINE.exe --headless --quit-after 3'
        $smokeOut = Join-Path $RunRoot 'smoke-test.stdout.log'
        $smokeErr = Join-Path $RunRoot 'smoke-test.stderr.log'
        # Use .NET Process directly: Windows PowerShell 5.1 Start-Process -PassThru can leave ExitCode null for GUI-subsystem PE files.
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $exportExe
        $psi.Arguments = '--headless --quit-after 3'
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $smokeProc = New-Object System.Diagnostics.Process
        $smokeProc.StartInfo = $psi
        [void]$smokeProc.Start()
        $smokeStdoutTask = $smokeProc.StandardOutput.ReadToEndAsync()
        $smokeStderrTask = $smokeProc.StandardError.ReadToEndAsync()
        if (-not $smokeProc.WaitForExit(45000)) {
            try { $smokeProc.Kill() } catch {}
            throw 'Smoke test timed out after 45s.'
        }
        $smokeStdout = $smokeStdoutTask.Result
        $smokeStderr = $smokeStderrTask.Result
        $smokeCode = $smokeProc.ExitCode
        [IO.File]::WriteAllText($smokeOut, $smokeStdout, [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText($smokeErr, $smokeStderr, [Text.UTF8Encoding]::new($false))
        $smokeTail = (($smokeStdout + "`n" + $smokeStderr) -split "`r?`n" | Select-Object -Last 30) -join "`n"
        [IO.File]::WriteAllText((Join-Path $RunRoot 'smoke-test.log'), "exit=$smokeCode`n$smokeTail`n", [Text.UTF8Encoding]::new($false))
        if ($smokeCode -ne 0) { throw "Smoke test failed with exit code $smokeCode; see $smokeOut and $smokeErr`n$smokeTail" }
        Write-Host "[build] smoke test passed (exit=$smokeCode)"
    }
} finally {
    $env:APPDATA = $oldAppData
}

# 7. Assemble release assets outside the project.
$PackageName = "EMBERLINE-v$Version-win64"
$ZipName = "$PackageName.zip"
$BuildUtc = [DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
Copy-Item -LiteralPath $exportExe -Destination (Join-Path $PackageDir 'EMBERLINE.exe') -Force
if (Test-Path -LiteralPath $exportPck -PathType Leaf) { Copy-Item -LiteralPath $exportPck -Destination (Join-Path $PackageDir 'EMBERLINE.pck') -Force }
if ($consoleExported -and (Test-Path -LiteralPath $consoleExported -PathType Leaf)) { Copy-Item -LiteralPath $consoleExported -Destination (Join-Path $PackageDir 'EMBERLINE.console.exe') -Force }
Copy-Item -LiteralPath (Join-Path $OverlayDir 'CHANGELOG.md') -Destination (Join-Path $PackageDir 'CHANGELOG.md') -Force
[IO.File]::WriteAllText((Join-Path $PackageDir 'VERSION'), "$Version`n", [Text.UTF8Encoding]::new($false))
$readmeTemplate = Join-Path $OverlayDir 'RELEASE_README.md'
if (-not (Test-Path -LiteralPath $readmeTemplate)) { throw "Missing release README template: $readmeTemplate" }
$readmeText = [IO.File]::ReadAllText($readmeTemplate)
$tokens = @{
    '{{VERSION}}' = $Version
    '{{ZIP_NAME}}' = $ZipName
    '{{GODOT_VERSION}}' = $versionOutput
    '{{BUILD_DATE}}' = $BuildUtc
    '{{REPOSITORY}}' = $Repository
}
foreach ($key in $tokens.Keys) { $readmeText = $readmeText.Replace($key, $tokens[$key]) }
if ($readmeText -match '\{\{[A-Z0-9_]+\}\}') { throw 'Unresolved placeholder remains in release README.' }
[IO.File]::WriteAllText((Join-Path $PackageDir 'README.md'), $readmeText, [Text.UTF8Encoding]::new($false))

$ZipPath = Join-Path $OutputDir $ZipName
if (Test-Path -LiteralPath $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }
Add-Type -AssemblyName System.IO.Compression
$zipStream = [IO.File]::Open($ZipPath, [IO.FileMode]::CreateNew)
$archive = [IO.Compression.ZipArchive]::new($zipStream, [IO.Compression.ZipArchiveMode]::Create, $false, [Text.Encoding]::UTF8)
try {
    foreach ($file in (Get-ChildItem -LiteralPath $PackageDir -File | Sort-Object Name)) {
        $entry = $archive.CreateEntry($file.Name, [IO.Compression.CompressionLevel]::Optimal)
        $entry.LastWriteTime = [DateTimeOffset]::Parse($BuildUtc, [Globalization.CultureInfo]::InvariantCulture)
        $in = [IO.File]::OpenRead($file.FullName)
        $out = $entry.Open()
        try { $in.CopyTo($out) } finally { $out.Dispose(); $in.Dispose() }
    }
} finally { $archive.Dispose(); $zipStream.Dispose() }

$packageFiles = [ordered]@{}
foreach ($f in (Get-ChildItem -LiteralPath $PackageDir -File | Sort-Object Name)) {
    $packageFiles[$f.Name] = [ordered]@{ size = $f.Length; sha256 = (Get-Sha256 $f.FullName) }
}
$zipInfo = Get-Item -LiteralPath $ZipPath
$zipSha = Get-Sha256 $ZipPath
$commit = 'unversioned'; $dirty = $null
if ((Test-Path -LiteralPath (Join-Path $ProjectPath '.git')) -and (Get-Command git -ErrorAction SilentlyContinue)) {
    # Only record VCS state when the project itself is a repository/worktree root; never inherit an unrelated parent repo.
    try {
        $commitOut = & git -C $ProjectPath rev-parse HEAD 2>$null
        if ($LASTEXITCODE -eq 0 -and $commitOut) { $commit = ($commitOut | Select-Object -First 1).Trim() }
        $statusOut = & git -C $ProjectPath status --porcelain 2>$null
        if ($LASTEXITCODE -eq 0) { $dirty = [bool]($statusOut | Where-Object { $_ }) }
    } catch {}
}

$manifest = [ordered]@{
    schema = 1
    product = 'EMBERLINE'
    version = $Version
    tag = "v$Version"
    repository = $Repository
    built_utc = $BuildUtc
    godot_version = $versionOutput
    preset = $PresetName
    source = [ordered]@{ project_path = $ProjectPath; git_commit = $commit; git_dirty = $dirty }
    template = [ordered]@{ version = $TemplateVersion; release_sha256 = $releaseTemplateSha256; release_size = $releaseTemplateSize; console_wrapper = [bool]$consoleExported }
    artifacts = [ordered]@{ zip = [ordered]@{ file = $ZipName; size = $zipInfo.Length; sha256 = $zipSha } }
    package_files = $packageFiles
}
$manifestPath = Join-Path $OutputDir 'release-manifest.json'
[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 8) + "`n", [Text.UTF8Encoding]::new($false))
$manifestInfo = Get-Item -LiteralPath $manifestPath
$checksumLines = @()
$checksumLines += "$zipSha  $ZipName"
foreach ($name in $packageFiles.Keys) { $checksumLines += "$($packageFiles[$name].sha256)  $name" }
$checksumLines += "$(Get-Sha256 $manifestPath)  release-manifest.json"
$checksumPath = Join-Path $OutputDir 'SHA256SUMS.txt'
[IO.File]::WriteAllText($checksumPath, ($checksumLines -join "`n") + "`n", [Text.UTF8Encoding]::new($false))

# Copy build logs next to the output as auditable evidence.
$logsDir = Join-Path $OutputDir "logs\v$Version"
New-Item -ItemType Directory -Force -Path $logsDir | Out-Null
foreach ($logName in @('godot-import.log', 'godot-export.log', 'smoke-test.log', 'smoke-test.stdout.log', 'smoke-test.stderr.log')) {
    $src = Join-Path $RunRoot $logName
    if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $logsDir $logName) -Force }
}

Write-Host "[build] OK zip=$ZipPath size=$($zipInfo.Length) sha256=$zipSha"
Write-Host "[build] manifest=$manifestPath checksums=$checksumPath"
Write-Host "[build] package files: $((($packageFiles.Keys | Sort-Object) -join ', '))"
