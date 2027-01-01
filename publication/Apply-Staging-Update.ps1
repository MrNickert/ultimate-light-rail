param([switch]$CheckOnly)

$ErrorActionPreference = 'Stop'
if (-not $CheckOnly -and (Get-Process TransportFever3 -ErrorAction SilentlyContinue)) {
    throw 'Close Transport Fever 3 fully before updating staging.'
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archiveName = 'ultimate-light-rail-2.5.0.zip'
$archivePath = Join-Path $PSScriptRoot "downloads/$archiveName"
$checksumPath = Join-Path $PSScriptRoot 'downloads/SHA256SUMS.txt'
$checksums = @(Get-Content -LiteralPath $checksumPath | Where-Object {
    $_.EndsWith('  ' + $archiveName, [StringComparison]::Ordinal)
})
if ($checksums.Count -ne 1) { throw 'Missing or duplicate core archive checksum.' }
$expected = ($checksums[0] -split '  ', 2)[0]
if ((Get-FileHash -LiteralPath $archivePath).Hash -ne $expected) { throw 'Core archive checksum mismatch.' }

$modId = 'mrnickert_ultimate_metro'
$target = 'C:\Program Files (x86)\Steam\userdata\87691647\3493540\local\staging_area\mrnickert_ultimate_metro'
$mod = Get-Content -LiteralPath (Join-Path $target 'mod.json') -Raw | ConvertFrom-Json
if ($mod.modId -ne $modId -or $mod.revision -notin @(73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 92, 93, 94, 123, 131, 135, 136, 137, 138, 139, 140)) {
    throw "Unexpected staging mod '$($mod.modId)' or revision '$($mod.revision)'. Expected ULR revision 73 through 90, 92, 93, 94, 123, 131, 135, 136, 137, 138, 139 or 140."
}

$retired = @(
    'content/aboveground_interchange.con.lua',
    'content/aboveground_interchange.script.lua',
    'content/aboveground_interchange_util.lua',
    'content/mixed_interchange.con.lua',
    'content/mixed_interchange.script.lua'
)
$archive = [IO.Compression.ZipFile]::OpenRead($archivePath)
try {
    $prefix = "$modId/"
    $runtimePaths = @($archive.Entries | ForEach-Object {
        if (-not $_.FullName.StartsWith($prefix, [StringComparison]::Ordinal)) { throw 'Unexpected archive root.' }
        $path = $_.FullName.Substring($prefix.Length)
        if ($path.StartsWith('content/', [StringComparison]::Ordinal)) {
            if ($path -notmatch '^content/(?:[a-z0-9_-]+/)*[a-z0-9_-]+(?:\.[a-z0-9_-]+)+$' -or $path -in $retired) {
                throw "Unexpected runtime path: $path"
            }
            $path
        }
    })
    $modEntry = $archive.GetEntry("${prefix}mod.json")
    if (-not $modEntry) { throw 'Missing archive mod.json.' }
    $reader = [IO.StreamReader]::new($modEntry.Open())
    try { $candidate = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
    if ($candidate.modId -ne $modId -or $candidate.revision -ne 140) { throw 'Unexpected release candidate.' }

    # Update mod.json after content, while leaving all listing metadata in place.
    $expectedRuntime = $runtimePaths + @('strings.json', 'credits.txt', 'mod.json')
    $updates = @()
    $sha256 = [Security.Cryptography.SHA256]::Create()
    try {
        foreach ($path in $expectedRuntime) {
            $entry = $archive.GetEntry("$prefix$path")
            if (-not $entry) { throw "Missing $path in the archive." }
            $current = Join-Path $target $path
            if (-not (Test-Path -LiteralPath $current -PathType Leaf)) { $updates += $path; continue }
            $stream = $entry.Open()
            try { $hash = [BitConverter]::ToString($sha256.ComputeHash($stream)).Replace('-', '') }
            finally { $stream.Dispose() }
            if ((Get-FileHash -LiteralPath $current).Hash -ne $hash) { $updates += $path }
        }
    } finally { $sha256.Dispose() }

    $removals = @($retired | Where-Object { Test-Path -LiteralPath (Join-Path $target $_) -PathType Leaf })
    $paths = $removals + $updates
    # New releases can add nested runtime directories under the existing content root.
    if (-not (Test-Path -LiteralPath (Join-Path $target 'content') -PathType Container)) {
        throw 'Missing staging content directory.'
    }
    $directories = @{}
    foreach ($path in $paths) {
        $parent = Split-Path -Parent (Join-Path $target $path)
        while (-not (Test-Path -LiteralPath $parent -PathType Container)) {
            if (Test-Path -LiteralPath $parent) { throw "Expected a directory at $parent." }
            $directories[$parent] = $true
            $parent = Split-Path -Parent $parent
        }
    }
    if ($CheckOnly) {
        Write-Output "Verified staging revision $($mod.revision). Files to update: $($updates.Count). Prototype files to remove: $($removals.Count)."
        return
    }
    if ($paths.Count -eq 0) { Write-Output 'Staging already matches Ultimate Light Rail 2.5.0.'; return }
    if (Get-Process TransportFever3 -ErrorAction SilentlyContinue) {
        throw 'Close Transport Fever 3 fully before updating staging.'
    }

    $backup = Join-Path $PSScriptRoot ('staging-backups/' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
    foreach ($path in $paths) {
        $current = Join-Path $target $path
        if (Test-Path -LiteralPath $current -PathType Leaf) {
            $saved = Join-Path $backup $path
            New-Item -ItemType Directory -Path (Split-Path -Parent $saved) -Force | Out-Null
            Copy-Item -LiteralPath $current -Destination $saved
        }
    }

    $attempted = @()
    $created = @()
    try {
        foreach ($directory in ($directories.Keys | Sort-Object Length)) {
            if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
                [IO.Directory]::CreateDirectory($directory) | Out-Null
                $created += $directory
            }
        }
        foreach ($path in $paths) {
            $attempted += $path
            $destination = Join-Path $target $path
            if ($path -in $removals) {
                Remove-Item -LiteralPath $destination
            } else {
                [IO.Compression.ZipFileExtensions]::ExtractToFile($archive.GetEntry("$prefix$path"), $destination, $true)
            }
        }
    } catch {
        foreach ($path in $attempted) {
            $saved = Join-Path $backup $path
            $current = Join-Path $target $path
            if (Test-Path -LiteralPath $saved -PathType Leaf) {
                Copy-Item -LiteralPath $saved -Destination $current -ErrorAction Continue
            } elseif (Test-Path -LiteralPath $current -PathType Leaf) {
                Remove-Item -LiteralPath $current -ErrorAction Continue
            }
        }
        # Only undo directories created here, and only when still empty.
        foreach ($directory in ($created | Sort-Object Length -Descending)) {
            if ([IO.Directory]::Exists($directory) -and [IO.Directory]::GetFileSystemEntries($directory).Length -eq 0) {
                [IO.Directory]::Delete($directory, $false)
            }
        }
        throw
    }
    Write-Output "Staged Ultimate Light Rail 2.5.0 (revision 140). Prototype files removed: $($removals.Count). Backup: $backup"
    Write-Output 'Refresh the Mod Hub and run validation before uploading.'
} finally { $archive.Dispose() }
