[CmdletBinding()]
param([Parameter(Mandatory)][string]$Path)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$absolute = (Resolve-Path -LiteralPath $Path).Path
$archive = [System.IO.Compression.ZipFile]::OpenRead($absolute)
try {
    $base = 'Payload/ApexTrade.app/'
    foreach ($name in @('Info.plist', 'ApexTrade', 'Assets.car')) {
        $entry = $archive.GetEntry($base + $name)
        if (!$entry -or $entry.Length -eq 0) { throw "Missing or empty $name" }
    }
    $binary = $archive.GetEntry($base + 'ApexTrade')
    $reader = [System.IO.BinaryReader]::new($binary.Open())
    try {
        if ($reader.ReadUInt32() -ne 4277009103) { throw 'Expected a 64-bit Mach-O binary' }
        if ($reader.ReadUInt32() -ne 16777228) { throw 'Expected an arm64 executable' }
        $null = $reader.ReadUInt32()
        if ($reader.ReadUInt32() -ne 2) { throw 'Mach-O is not executable' }
        $commands = $reader.ReadUInt32()
        $null = $reader.ReadBytes(12)
        $ios = $false
        for ($i = 0; $i -lt $commands; $i++) {
            $type = $reader.ReadUInt32()
            $size = $reader.ReadUInt32()
            if ($size -lt 8 -or $size -gt $binary.Length) { throw 'Invalid Mach-O command' }
            $payload = $reader.ReadBytes($size - 8)
            if ($type -eq 50 -and [BitConverter]::ToUInt32($payload,0) -eq 2) { $ios = $true }
        }
        if (!$ios) { throw 'Expected the iOS device platform in LC_BUILD_VERSION' }
    } finally { $reader.Dispose() }
    if ($archive.GetEntry($base + 'embedded.mobileprovision')) { throw 'Unexpected provisioning profile' }
    [PSCustomObject]@{
        File = $absolute
        SHA256 = (Get-FileHash -LiteralPath $absolute -Algorithm SHA256).Hash
        Platform = 'iOS device, arm64'
        ExecutableBytes = $binary.Length
        Entries = $archive.Entries.Count
    }
} finally { $archive.Dispose() }
