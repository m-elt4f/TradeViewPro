# PowerShell 7 on Windows. Never pass an invite as an argument.
param(
 [Parameter(Mandatory)][ValidateSet('init','add','expire','revoke','list','publish','sign')][string]$Action,
 [string]$Label,
 [datetimeoffset]$Until = [datetimeoffset]::UtcNow.AddDays(90),
 [string]$Origin,
 [securestring]$PrivateInput
)
$ErrorActionPreference='Stop'
$root=Join-Path $env:LOCALAPPDATA 'TradeWorldOwner'
$file=Join-Path $root 'owner.dpapi'
function Save-OwnerState {
 $json=$state | ConvertTo-Json -Depth 6 -Compress
 $secret=ConvertTo-SecureString -String $json -AsPlainText -Force
 [IO.File]::WriteAllText($file,(ConvertFrom-SecureString $secret))
}
if($Action -eq 'init' -and !(Test-Path -LiteralPath $file)){
 [IO.Directory]::CreateDirectory($root) | Out-Null
 $signer=[Security.Cryptography.ECDsa]::Create([Security.Cryptography.ECCurve+NamedCurves]::nistP256)
 $state=@{key=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32));invites=@{};private=[Convert]::ToBase64String($signer.ExportPkcs8PrivateKey())}
 Save-OwnerState
}
$secret=ConvertTo-SecureString ([IO.File]::ReadAllText($file))
$state=ConvertFrom-Json -AsHashtable -InputObject (ConvertFrom-SecureString $secret -AsPlainText)
$signer=[Security.Cryptography.ECDsa]::Create()
$used=0
$signer.ImportPkcs8PrivateKey([Convert]::FromBase64String($state.private),[ref]$used)
if($Action -eq 'init'){[Convert]::ToBase64String($signer.ExportSubjectPublicKeyInfo());return}
if($Action -eq 'list'){foreach($entry in $state.invites.Values){[PSCustomObject]@{Label=$entry.label;Until=[datetimeoffset]::FromUnixTimeMilliseconds($entry.until)}};return}
if($Action -eq 'sign'){
 if($Origin -cnotmatch '^https://trade-world-access\.[a-z0-9-]+\.workers\.dev$'){throw 'Invalid Worker origin'}
 $sig=$signer.SignData([Text.Encoding]::UTF8.GetBytes($Origin),[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.DSASignatureFormat]::IeeeP1363FixedFieldConcatenation)
 @{origin=$Origin;signature=[Convert]::ToBase64String($sig)}|ConvertTo-Json
 return
}
if($Action -eq 'publish'){
 $config=@{key=$state.key;invites=@{}}
 foreach($hash in $state.invites.Keys){
  $v=$state.invites[$hash]
  $config.invites[$hash]=@{id=$v.id;until=$v.until}
 }
 Push-Location $PSScriptRoot
 try {
  $env:WRANGLER_SEND_METRICS='false'
  $config | ConvertTo-Json -Depth 5 -Compress | npx --yes wrangler@4.177.0 secret put INVITES
  if($LASTEXITCODE -ne 0){throw 'Publish failed. Local changes pending.'}
 } finally {Pop-Location}
 return
}
if($Label -notmatch '^[a-zA-Z0-9_-]{1,32}$'){throw 'Choose a short nonsecret label.'}
$existing=@($state.invites.Keys | Where-Object {$state.invites[$_].label -eq $Label})
if($Action -eq 'add'){
 if($existing.Count){throw 'Label already exists'}
 $inputCode=if($PrivateInput){$PrivateInput.Copy()}else{Read-Host -AsSecureString 'Invite (not echoed)'}
 $plain=ConvertFrom-SecureString $inputCode -AsPlainText
 if($plain.Length -lt 8 -or $plain.Length -gt 128 -or $Until -le [datetimeoffset]::UtcNow){throw 'Invalid length or expiry'}
 $hmac=[Security.Cryptography.HMACSHA256]::new([Text.Encoding]::UTF8.GetBytes($state.key))
 $hash=[Convert]::ToHexString($hmac.ComputeHash([Text.Encoding]::UTF8.GetBytes($plain))).ToLowerInvariant()
 $plain=$null;$inputCode.Dispose();$hmac.Dispose()
 if($state.invites.Contains($hash)){throw 'Already configured'}
 $state.invites[$hash]=@{id=[guid]::NewGuid().ToString('N');label=$Label;until=$Until.ToUnixTimeMilliseconds()}
} else {
 if(!$existing.Count){throw 'Unknown label'}
 if($Action -eq 'expire'){
  if(!$PSBoundParameters.ContainsKey('Until')){$Until=[datetimeoffset]::UtcNow}
  $state.invites[$existing[0]].until=[Math]::Min([long]$state.invites[$existing[0]].until,$Until.ToUnixTimeMilliseconds())
 }else{$state.invites.Remove($existing[0])}
}
Save-OwnerState
'Local change saved. Use publish to apply the complete catalog.'
