# Kiem tra phan quyen API Devices cua VMS bang token cua chinh ban.
# Mac dinh: staging. Them -Production: chi goi pair-by-code voi ma sai, khong goi API doc du lieu.
# Khong tao/sua du lieu: pairingCode "abc" luon bi tu choi truoc khi ghep may.
# Khong in token, khong in noi dung response cua cac API doc du lieu.
param([switch]$Production)
$ErrorActionPreference = 'Stop'
$envName = if ($Production) { 'PRODUCTION' } else { 'STAGING' }
$base = if ($Production) { 'https://api.blazeup.ai/vms-api' } else { 'https://api.stg.blazeup.ai/vms-api' }
Write-Host "Moi truong: $envName"

$token = $env:VMS_TOKEN
if (-not $token) {
  $sec = Read-Host "Dan access token $envName cua user thuong (khong co chu Bearer)" -AsSecureString
  $token = (New-Object System.Net.NetworkCredential('', $sec)).Password
}
$token = ($token -replace '^\s*Bearer\s+', '').Trim()

function Invoke-Check($name, $method, $path, $body) {
  $p = @{ Uri = "$base$path"; Method = $method; UseBasicParsing = $true; TimeoutSec = 20
          Headers = @{ Authorization = "Bearer $token" } }
  if ($body) { $p.Body = $body; $p.ContentType = 'application/json' }
  $code = 0; $text = ''
  try { $code = [int](Invoke-WebRequest @p).StatusCode }
  catch {
    if ($_.Exception.Response) {
      $code = [int]$_.Exception.Response.StatusCode
      $text = [string]$_.ErrorDetails.Message
    } else { $text = $_.Exception.Message }
  }
  $msg = ''
  if ($text) { try { $msg = [string](($text | ConvertFrom-Json).message) } catch { $msg = $text } }

  if ($code -eq 401) { $kq = 'TOKEN SAI / HET HAN - chua ket luan duoc' }
  elseif ($code -eq 403) { $kq = 'DUNG - bi chan quyen' }
  elseif ($code -ge 200 -and $code -lt 300) { $kq = 'LOI - user thuong goi duoc' }
  elseif ($code -eq 400 -and $msg -match 'six-digit') { $kq = 'LOI - da qua het lop kiem tra quyen' }
  else { $kq = 'CHUA RO - xem message' }
  [pscustomobject]@{ API = $name; HTTP = $code; KetQua = $kq; Message = $msg }
}

@(
  Invoke-Check 'POST pair-by-code' 'POST' '/devices/pair-by-code' '{"pairingCode":"abc"}'
  if (-not $Production) {
  Invoke-Check 'GET devices'       'GET'  '/devices?limit=1' $null
  Invoke-Check 'GET demo-config'   'GET'  '/devices/demo-config' $null
  }
) | Format-List
