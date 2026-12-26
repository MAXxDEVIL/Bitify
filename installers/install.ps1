# Release packaging replaces the version and digest placeholders.
param([string]$LocalDirectory, [switch]$NoPath)
$ErrorActionPreference = 'Stop'
$version = '@VERSION@'
$cpu = $env:PROCESSOR_ARCHITEW6432
if (!$cpu) { $cpu = $env:PROCESSOR_ARCHITECTURE }
switch ($cpu) {
    'AMD64' { $arch = 'amd64'; $expected = '@windows-amd64@' }
    'ARM64' { $arch = 'arm64'; $expected = '@windows-arm64@' }
    default { throw 'Unsupported CPU. Use 64-bit Windows on x64 or ARM64.' }
}
if ($expected -notmatch '^[a-f0-9]{64}$') {
    throw 'Use the packaged installer, not the source template.'
}
$asset = "bitify-windows-$arch.exe"
$dest = Join-Path $env:LOCALAPPDATA 'Programs/Bitify'
[IO.Directory]::CreateDirectory($dest) | Out-Null
$target = Join-Path $dest 'bitify.exe'
$tmp = Join-Path $dest ([IO.Path]::GetRandomFileName())
try {
    if ($LocalDirectory) {
        [IO.File]::Copy((Join-Path $LocalDirectory $asset), $tmp)
    } else {
        $url = "https://github.com/MAXxDEVIL/Bitify/releases/download/$version/$asset"
        Invoke-RestMethod -Uri $url -OutFile $tmp -TimeoutSec 180
    }
    if ((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $expected) {
        throw 'Bitify checksum mismatch. Installation stopped.'
    }
    if ([IO.File]::Exists($target)) {
        $backup = "$tmp.bak"
        [IO.File]::Replace($tmp, $target, $backup)
        [IO.File]::Delete($backup)
    } else {
        [IO.File]::Move($tmp, $target)
    }
} finally {
    if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
}
if (!$NoPath) {
    $path = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($path -split ';') -notcontains $dest) {
        $updated = if ($path) { $path.TrimEnd(';') + ';' + $dest } else { $dest }
        [Environment]::SetEnvironmentVariable('Path', $updated, 'User')
    }
    if (($env:Path -split ';') -notcontains $dest) { $env:Path += ";$dest" }
}
Write-Output "Installed $version at $target"
