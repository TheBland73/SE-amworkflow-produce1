#requires -Version 5.1
<#
.SYNOPSIS
Create/update a GitHub tag + Release for a built EMBERLINE Windows package and verify uploads.

.DESCRIPTION
Default mode is a DRY RUN: it validates local artifacts and prints the plan without any remote
mutation. Pass -Execute to create/move the tag, create/edit the Release, upload assets with
exponential-backoff retries, and compare every remote asset's size and GitHub digest with local.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Tag,
    [string]$Repository = 'TheBland73/SE-amworkflow-produce1',
    [string]$DistDir = '',
    [string]$Commitish = 'main',
    [string]$Title = '',
    [string]$NotesFile = '',
    [int]$MaxAttempts = 7,
    [int]$BaseDelaySeconds = 2,
    [switch]$Draft,
    [switch]$Prerelease,
    [switch]$MoveTag,
    [switch]$Execute
)

$ErrorActionPreference = 'Stop'
if (Test-Path variable:PSNativeCommandUseErrorActionPreference) { $PSNativeCommandUseErrorActionPreference = $false }
if ($Tag -notmatch '^v(?<version>\d+\.\d+\.\d+(?:[-.][0-9A-Za-z.-]+)?)$') { throw "Tag '$Tag' must look like vMAJOR.MINOR.PATCH (e.g. v0.2.0)." }
$Version = $Matches.version
$ReleaseRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (-not $DistDir) { $DistDir = Join-Path $ReleaseRoot 'dist' }
$DistDir = (Resolve-Path -LiteralPath $DistDir).Path
if (-not $NotesFile) {
    foreach ($candidate in @((Join-Path $ReleaseRoot 'CHANGELOG.md'), (Join-Path $ReleaseRoot 'overlay\CHANGELOG.md'))) {
        if (Test-Path -LiteralPath $candidate) { $NotesFile = $candidate; break }
    }
}
if (-not $NotesFile -or -not (Test-Path -LiteralPath $NotesFile -PathType Leaf)) { throw "NotesFile not found: $NotesFile" }
$NotesFile = (Resolve-Path -LiteralPath $NotesFile).Path
if (-not $Title) { $Title = "RUN AND GUN $Tag (EMBERLINE)" }
if ($MaxAttempts -lt 1 -or $BaseDelaySeconds -lt 1) { throw 'MaxAttempts and BaseDelaySeconds must be >= 1.' }

$ZipName = "EMBERLINE-$Tag-win64.zip"
$ZipPath = Join-Path $DistDir $ZipName
$ChecksumsPath = Join-Path $DistDir 'SHA256SUMS.txt'
$ManifestPath = Join-Path $DistDir 'release-manifest.json'
foreach ($required in @($ZipPath, $ChecksumsPath, $ManifestPath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Missing release artifact: $required" }
}

function Get-Sha256([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }

function Invoke-Gh {
    param(
        [Parameter(Mandatory = $true, Position = 0)][string[]]$GhArgs,
        [int]$Attempts = $MaxAttempts,
        [int]$DelayBase = $BaseDelaySeconds,
        [switch]$Allow404
    )
    for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
        $oldNativeEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'  # native stderr must become captured text, not a terminating PowerShell error
        $raw = & gh @GhArgs 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = $oldNativeEap
        $text = ($raw | ForEach-Object { "$_" }) -join "`n"
        if ($code -eq 0) { return $text }
        if ($code -ne 0 -and $Allow404 -and $text -match 'HTTP 404|Not Found') { return $null }
        $rateLimited = $text -match '(?i)rate limit|abuse detection'
        $permanent = ($text -match 'HTTP (400|401|403|404|409|422)(?![0-9])') -and -not $rateLimited
        if ($attempt -eq $Attempts -or $permanent) {
            throw "gh $($GhArgs -join ' ') failed (exit $code): $text"
        }
        $delay = [int][Math]::Min(60, [Math]::Pow(2, $attempt - 1) * $DelayBase)
        Write-Warning ("gh {0} failed (attempt {1}/{2}, exit {3}); retrying in {4}s. {5}" -f ($GhArgs[0..([Math]::Min(1, $GhArgs.Count - 1))] -join ' '), $attempt, $Attempts, $code, $delay, ($text -split "`n" | Select-Object -First 1))
        Start-Sleep -Seconds $delay
    }
}

function Get-ReleaseRaw {
    param([Parameter(Mandatory = $true)][string]$ReleaseTag, [switch]$AllowMissing)
    # GET /releases/tags/{tag} can return 404 for authenticated drafts; fall back to the release list, which includes them.
    $raw = Invoke-Gh @('api', "repos/$Repository/releases/tags/$ReleaseTag") -Allow404
    if ($null -ne $raw) { return $raw }
    $listed = Invoke-Gh @('api', "repos/$Repository/releases?per_page=100")
    $parsedList = @($listed | ConvertFrom-Json)
    $hit = $parsedList | Where-Object { $_.tag_name -eq $ReleaseTag } | Select-Object -First 1
    if ($null -ne $hit) { return ($hit | ConvertTo-Json -Depth 20 -Compress) }
    if ($AllowMissing) { return $null }
    throw "Remote release $ReleaseTag was not found by tag endpoint or in the recent release list."
}

# ---------- Local artifact verification (no remote mutation) ----------
Write-Host "[publish] local preflight: $ZipPath"
$manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
if ($manifest.product -ne 'EMBERLINE' -or $manifest.tag -ne $Tag -or $manifest.version -ne $Version) {
    throw "release-manifest.json is for product=$($manifest.product) tag=$($manifest.tag) version=$($manifest.version), expected EMBERLINE $Tag / $Version."
}
$zipInfo = Get-Item -LiteralPath $ZipPath
$manifestZip = $manifest.artifacts.zip
if ($manifestZip.file -ne $ZipName -or [int64]$manifestZip.size -ne $zipInfo.Length) { throw 'ZIP name/size differs from release-manifest.json.' }
$zipSha = Get-Sha256 $ZipPath
if ($manifestZip.sha256 -ne $zipSha) { throw 'ZIP SHA-256 differs from release-manifest.json.' }

$checksumMap = @{}
foreach ($line in (Get-Content -LiteralPath $ChecksumsPath)) {
    if ($line -match '^([0-9a-fA-F]{64})\s{2}(.+)$') { $checksumMap[$Matches[2]] = $Matches[1].ToLowerInvariant() }
}
foreach ($pair in @(@($ZipName, $zipSha), @('release-manifest.json', (Get-Sha256 $ManifestPath)))) {
    if (-not $checksumMap.ContainsKey($pair[0]) -or $checksumMap[$pair[0]] -ne $pair[1]) { throw "SHA256SUMS.txt does not match $($pair[0])." }
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($ZipPath)
try {
    $expectedNames = @($manifest.package_files.PSObject.Properties.Name | Sort-Object)
    $actualNames = @($archive.Entries | ForEach-Object FullName | Sort-Object)
    if (($expectedNames -join '|') -ne ($actualNames -join '|')) { throw "ZIP entries differ from release-manifest.json: [$($actualNames -join ', ')]" }
    if (-not ($actualNames -contains 'EMBERLINE.exe')) { throw 'ZIP does not contain EMBERLINE.exe.' }
    foreach ($name in $expectedNames) {
        $entry = $archive.GetEntry($name)
        $sha = [Security.Cryptography.SHA256]::Create()
        $stream = $entry.Open()
        try { $entryHash = ([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-', '').ToLowerInvariant() } finally { $stream.Dispose(); $sha.Dispose() }
        $want = $manifest.package_files.$name
        if ([int64]$entry.Length -ne [int64]$want.size -or $entryHash -ne $want.sha256) { throw "ZIP member $name does not match release-manifest.json." }
        if (-not $checksumMap.ContainsKey($name) -or $checksumMap[$name] -ne $entryHash) { throw "SHA256SUMS.txt does not list the packaged hash for $name." }
    }
} finally { $archive.Dispose() }
Write-Host "[publish] local preflight OK: zip=$($zipInfo.Length) bytes sha256=$zipSha"

$Assets = @($ZipPath, $ChecksumsPath, $ManifestPath)
if (-not $Execute) {
    Write-Host '[publish] DRY RUN - no tag, release, or asset was changed remotely.'
    Write-Host "[publish] would resolve commit: gh api repos/$Repository/commits/$Commitish --jq .sha"
    Write-Host "[publish] would ensure tag $Tag (MoveTag=$($MoveTag.IsPresent))"
    if ($Draft) { Write-Host "[publish] would ensure Release $Tag as draft (title '$Title'); upload $($Assets.Count) assets with --clobber" }
    else { Write-Host "[publish] would ensure Release $Tag (title '$Title'); upload $($Assets.Count) assets with --clobber" }
    foreach ($asset in $Assets) { Write-Host "[publish]   upload $(Split-Path -Leaf $asset) ($((Get-Item -LiteralPath $asset).Length) bytes) --retries $MaxAttempts base ${BaseDelaySeconds}s" }
    Write-Host "[publish] would verify each remote asset size + digest against SHA-256."
    Write-Host "[publish] To execute later: add -Execute -Commitish <full-commit-sha>"
    exit 0
}

# ---------- Execute: remote operations (all use retry wrapper) ----------
$oldEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'  # Windows PowerShell 5.1 turns native stderr such as `gh auth status` success output into ErrorRecords when EAP=Stop.
& gh --version *> $null
$ghVersionCode = $LASTEXITCODE
& gh auth status *> $null
$ghAuthCode = $LASTEXITCODE
$ErrorActionPreference = $oldEap
if ($ghVersionCode -ne 0) { throw 'gh CLI is not available.' }
if ($ghAuthCode -ne 0) { throw 'gh is not authenticated; run `gh auth login` or set GH_TOKEN.' }
Write-Host "[publish] EXECUTE repository=$Repository tag=$Tag commitish=$Commitish draft=$($Draft.IsPresent) prerelease=$($Prerelease.IsPresent)"

$targetSha = if ($Commitish -match '^[0-9a-fA-F]{40}$') { $Commitish.ToLowerInvariant() } else { (Invoke-Gh @('api', "repos/$Repository/commits/$Commitish", '--jq', '.sha')).Trim().ToLowerInvariant() }
if ($targetSha -notmatch '^[0-9a-f]{40}$') { throw "Could not resolve commit '$Commitish' to a SHA (got '$targetSha')." }
Write-Host "[publish] target commit: $targetSha"

# 1. Create or update the tag.
$refRaw = Invoke-Gh @('api', "repos/$Repository/git/ref/tags/$Tag") -Allow404
if ($null -eq $refRaw) {
    Write-Host "[publish] creating lightweight tag $Tag -> $targetSha"
    $created = Invoke-Gh @('api', '--method', 'POST', "repos/$Repository/git/refs", '-f', "ref=refs/tags/$Tag", '-f', "sha=$targetSha") | ConvertFrom-Json
    if ($created.ref -ne "refs/tags/$Tag" -or $created.object.sha -ne $targetSha) { throw "Tag creation response did not match expected ref/sha: $($created | ConvertTo-Json -Compress)" }
} else {
    $ref = $refRaw | ConvertFrom-Json
    $object = $ref.object
    while ($object.type -eq 'tag') {
        $tagObject = (Invoke-Gh @('api', "repos/$Repository/git/tags/$($object.sha)")) | ConvertFrom-Json
        $object = $tagObject.object
    }
    $existingCommit = $object.sha
    if ($existingCommit -eq $targetSha) {
        Write-Host "[publish] tag $Tag already exists at $existingCommit (ref object type $($ref.object.type)); reusing"
    } elseif (-not $MoveTag) {
        throw "Tag $Tag currently points to $existingCommit, not $targetSha. Re-run with -MoveTag to force-update it."
    } else {
        Write-Warning "[publish] moving tag $Tag from $existingCommit to $targetSha (force)"
        $updated = Invoke-Gh @('api', '--method', 'PATCH', "repos/$Repository/git/refs/tags/$Tag", '-f', "sha=$targetSha", '-F', 'force=true') | ConvertFrom-Json
        if ($updated.object.sha -ne $targetSha) { throw "Tag update response did not point at $targetSha." }
    }
}

# 2. Create or edit the Release.
$releaseRaw = Get-ReleaseRaw -ReleaseTag $Tag -AllowMissing
if ($null -eq $releaseRaw) {
    Write-Host "[publish] creating Release $Tag"
    $createArgs = @('release', 'create', $Tag, '--repo', $Repository, '--title', $Title, '--notes-file', $NotesFile, '--verify-tag')
    if ($Draft) { $createArgs += '--draft' }
    if ($Prerelease) { $createArgs += '--prerelease' }
    $null = Invoke-Gh $createArgs
} else {
    Write-Host "[publish] updating existing Release $Tag"
    $editArgs = @('release', 'edit', $Tag, '--repo', $Repository, '--title', $Title, '--notes-file', $NotesFile, "--draft=$($Draft.IsPresent.ToString().ToLowerInvariant())", "--prerelease=$($Prerelease.IsPresent.ToString().ToLowerInvariant())")
    $null = Invoke-Gh $editArgs
}

# 3. Upload every asset, each with exponential-backoff retries.
foreach ($asset in $Assets) {
    $leaf = Split-Path -Leaf $asset
    Write-Host "[publish] uploading $leaf ($((Get-Item -LiteralPath $asset).Length) bytes, max attempts $MaxAttempts)"
    $out = Invoke-Gh @('release', 'upload', $Tag, $asset, '--repo', $Repository, '--clobber')
    if ($out) { Write-Host $out }
}

# 4. Read back remote Release/asset metadata and compare with local bytes.
$remoteRaw = Get-ReleaseRaw -ReleaseTag $Tag
$release = $remoteRaw | ConvertFrom-Json
if ($release.tag_name -ne $Tag) { throw "Remote release tag '$($release.tag_name)' != '$Tag'." }
$remoteByName = @{}
foreach ($a in $release.assets) { $remoteByName[$a.name] = $a }
$verification = [ordered]@{ tag = $Tag; repository = $Repository; release_url = $release.html_url; release_id = $release.id; draft = [bool]$release.draft; prerelease = [bool]$release.prerelease; target_commit = $targetSha; checked_utc = [DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture); assets = @() }
foreach ($asset in $Assets) {
    $leaf = Split-Path -Leaf $asset
    if (-not $remoteByName.ContainsKey($leaf)) { throw "Remote release is missing uploaded asset $leaf." }
    $ra = $remoteByName[$leaf]
    $localSize = (Get-Item -LiteralPath $asset).Length
    $localSha = Get-Sha256 $asset
    if ([int64]$ra.size -ne $localSize) { throw "Remote asset $leaf size $($ra.size) != local $localSize." }
    $remoteDigest = "$($ra.digest)".ToLowerInvariant()
    if ($remoteDigest.StartsWith('sha256:')) {
        if ($remoteDigest -ne "sha256:$localSha") { throw "Remote asset $leaf digest $remoteDigest != local sha256:$localSha." }
    } else {
        # Older GitHub API responses may omit digest: download the uploaded asset and hash it locally.
        $verifyDir = Join-Path $DistDir 'remote-download-verify'
        New-Item -ItemType Directory -Force -Path $verifyDir | Out-Null
        $null = Invoke-Gh @('release', 'download', $Tag, '--repo', $Repository, '--pattern', $leaf, '--dir', $verifyDir, '--clobber')
        $downloaded = Join-Path $verifyDir $leaf
        $downSha = Get-Sha256 $downloaded
        if ((Get-Item -LiteralPath $downloaded).Length -ne $localSize -or $downSha -ne $localSha) { throw "Downloaded asset $leaf does not match local bytes." }
        $remoteDigest = "sha256:$downSha (downloaded and verified)"
    }
    Write-Host "[publish] VERIFIED remote $leaf size=$($ra.size) digest=$remoteDigest"
    $verification.assets += [ordered]@{ name = $leaf; id = $ra.id; size = $ra.size; digest = $remoteDigest; browser_download_url = $ra.browser_download_url }
}
$verificationPath = Join-Path $DistDir 'remote-verification.json'
[IO.File]::WriteAllText($verificationPath, ($verification | ConvertTo-Json -Depth 6) + "`n", [Text.UTF8Encoding]::new($false))
Write-Host "[publish] SUCCESS release=$($release.html_url) verification=$verificationPath"
