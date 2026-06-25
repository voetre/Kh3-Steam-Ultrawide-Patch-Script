# KH3 Ultrawide Patcher - Windows
# Patches KINGDOM HEARTS III.exe for custom aspect ratio
# Usage: .\patch-kh3-uw.ps1 <WIDTH> <HEIGHT>
#   e.g. .\patch-kh3-uw.ps1 3440 1440  ->  21:9 (2.388888...)
#   .\patch-kh3-uw.ps1 -Revert         ->  Restore from backup

param(
    [Parameter(Mandatory=$true, Position=0, ParameterSetName='Patch')]
    [int]$Width,
    [Parameter(Mandatory=$true, Position=1, ParameterSetName='Patch')]
    [int]$Height,
    [Parameter(Mandatory=$true, ParameterSetName='Revert')]
    [switch]$Revert
)

$ErrorActionPreference = "Stop"

$ExeName = "KINGDOM HEARTS III.exe"
$BackupName = "$ExeName.backup"
$ExpectedHash = "f53c398936560d543f2aa8e6283733572fdf8ad7c14e03459c12e039cb1bd0bc"

$ArOffsets = @(0xEBA52B, 0x3FA1D5B, 0x65675C8, 0x3FA3212)

# --- Revert mode ---
if ($Revert) {
    if (-not (Test-Path $BackupName)) {
        Write-Error "Backup not found: $BackupName"
        exit 1
    }
    Write-Host "Restoring $ExeName from $BackupName..."
    Copy-Item $BackupName $ExeName
    Write-Host "Done! $ExeName has been reverted to its original state."
    exit 0
}

if ($Width -le 0 -or $Height -le 0) {
    Write-Error "Width and height must be positive integers"
    exit 1
}

$Ratio = $Width / $Height
Write-Host "Aspect ratio: $Width/$Height = $Ratio"

if (-not (Test-Path $ExeName)) {
    Write-Error "$ExeName not found in current directory"
    exit 1
}

Write-Host "Verifying $ExeName against known hash..."
$Hash = Get-FileHash $ExeName -Algorithm SHA256
if ($Hash.Hash -ne $ExpectedHash) {
    Write-Warning "$ExeName hash does not match the expected backup hash."
    Write-Warning "  Expected: $ExpectedHash"
    Write-Warning "  Got:      $($Hash.Hash)"
    Write-Warning "This binary may already be patched or is a different version."
    $yn = Read-Host "Continue anyway? [y/N]"
    if ($yn -notmatch '^[Yy]') { exit 1 }
}

if (-not (Test-Path $BackupName)) {
    Write-Host "Creating backup: $BackupName"
    Copy-Item $ExeName $BackupName
}

Write-Host "Patching aspect ratio ($Ratio)..."
$RatioBytes = [System.BitConverter]::GetBytes([single]$Ratio)

foreach ($offset in $ArOffsets) {
    $stream = [System.IO.File]::Open($ExeName, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite)
    $reader = New-Object System.IO.BinaryReader($stream)
    $writer = New-Object System.IO.BinaryWriter($stream)
    try {
        $stream.Seek($offset, [System.IO.SeekOrigin]::Begin) | Out-Null
        $current = $reader.ReadSingle()
        Write-Host "  Offset 0x$('{0:X}' -f $offset): $current -> $Ratio"
        $stream.Seek($offset, [System.IO.SeekOrigin]::Begin) | Out-Null
        $writer.Write($RatioBytes)
    } finally {
        $writer.Close()
        $reader.Close()
        $stream.Close()
    }
}

Write-Host "Done! All patches applied successfully."
