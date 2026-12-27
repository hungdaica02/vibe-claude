<#
  ThongBaoNhanh - build, cai va keo log qua Wi-Fi (khong can cap).
  May tinh va dien thoai phai cung mang Wi-Fi. Dien thoai bat "Go loi khong day".

  Cach dung (PowerShell, trong thu muc ThongBaoNhanh):
    .\tools\wifi.ps1 pair       # lan dau: ghep noi may tinh voi dien thoai bang ma 6 so
    .\tools\wifi.ps1 install    # build release + cai de len dien thoai (giu du lieu app)
    .\tools\wifi.ps1 logs       # keo log + trang thai cua app ve device-logs\<thoi gian>\
    .\tools\wifi.ps1 all        # install roi logs
    .\tools\wifi.ps1 status     # xem ket noi
#>
param(
    [ValidateSet('pair', 'install', 'logs', 'all', 'status', 'logcat')]
    [string]$Action = 'status',
    [string]$Code
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Pkg = 'com.hung.thongbaonhanh'
$Adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
if (-not (Test-Path $Adb)) { $Adb = 'adb' }
$DeviceFile = Join-Path $PSScriptRoot '.device'

function Get-MdnsServices([string]$Type) {
    $out = & $Adb mdns services 2>$null
    foreach ($line in $out) {
        $parts = ($line -split '\s+') | Where-Object { $_ }
        if ($parts.Count -ge 3 -and $parts[1] -like "$Type*") {
            [pscustomobject]@{ Name = $parts[0]; Type = $parts[1]; Addr = $parts[2] }
        }
    }
}

function Wait-Mdns([string]$Type, [int]$Seconds = 60) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        $s = @(Get-MdnsServices $Type)
        if ($s.Count -gt 0) { return $s[0] }
        Start-Sleep -Seconds 2
    }
    return $null
}

function Get-WifiDevice {
    # Thiet bi dang ket noi qua Wi-Fi (serial dang ip:port hoac adb-...._adb-tls-connect._tcp)
    $lines = & $Adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' }
    foreach ($l in $lines) {
        $serial = ($l -split '\t')[0]
        if ($serial -match ':\d+$' -or $serial -like '*_adb-tls-connect*') { return $serial }
    }
    return $null
}

function Get-UsbDevice {
    # Thiet bi cam cap USB (serial khong co dang ip:port)
    $lines = & $Adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' }
    foreach ($l in $lines) {
        $serial = ($l -split '\t')[0]
        if ($serial -notmatch ':\d+$' -and $serial -notlike '*_adb-tls*') { return $serial }
    }
    return $null
}

function Connect-Phone {
    # Uu tien cap USB; khong co cap thi dung Wi-Fi
    $dev = Get-UsbDevice
    if ($dev) { Write-Host "Ket noi qua cap USB: $dev"; Assert-SameDevice $dev; return $dev }
    $dev = Get-WifiDevice
    if (-not $dev) {
        Write-Host 'Dang tim dien thoai bang mDNS...'
        $svc = Wait-Mdns '_adb-tls-connect' 30
        if (-not $svc) { throw 'Khong thay dien thoai. Kiem tra: cung Wi-Fi, da bat Go loi khong day, da chay "pair" lan dau.' }
        & $Adb connect $svc.Addr | Write-Host
        Start-Sleep -Seconds 1
        $dev = Get-WifiDevice
        if (-not $dev) { throw "Khong ket noi duoc $($svc.Addr). Neu moi doi may tinh/dien thoai, chay: .\tools\wifi.ps1 pair" }
    }
    Assert-SameDevice $dev
    return $dev
}

function Assert-SameDevice([string]$dev) {
    $serial = (& $Adb -s $dev shell getprop ro.serialno).Trim()
    $model = (& $Adb -s $dev shell getprop ro.product.model).Trim()
    if (Test-Path $DeviceFile) {
        $saved = Get-Content $DeviceFile -Raw | ConvertFrom-Json
        if ($saved.serial -and $saved.serial -ne $serial) {
            Write-Warning "Day KHONG phai may da dung truoc day ($($saved.model)). May hien tai: $model"
            $ans = Read-Host 'Van tiep tuc? (y/N)'
            if ($ans -ne 'y') { throw 'Huy.' }
        }
    } else {
        @{ serial = $serial; model = $model; first_seen = (Get-Date -Format 's') } | ConvertTo-Json | Set-Content -Encoding utf8 $DeviceFile
        Write-Host "Da ghi nho may: $model"
    }
    Write-Host "May: $model ($dev)"
}

switch ($Action) {
    'pair' {
        Write-Host 'Tren dien thoai: Tuy chon nha phat trien > Go loi khong day > Ghep noi thiet bi bang ma ghep noi.'
        $svc = Wait-Mdns '_adb-tls-pairing' 90
        if (-not $svc) { throw 'Khong thay hop thoai ghep noi tren dien thoai (cung Wi-Fi chua?).' }
        if (-not $Code) { $Code = Read-Host "Nhap ma 6 so dang hien tren dien thoai ($($svc.Addr))" }
        & $Adb pair $svc.Addr $Code
        Start-Sleep -Seconds 2
        $dev = Connect-Phone
        Write-Host "Xong. Lan sau chi can: .\tools\wifi.ps1 install"
    }
    'status' {
        & $Adb devices -l
        Write-Host '--- mDNS ---'
        & $Adb mdns services
    }
    { $_ -in 'install', 'all' } {
        $dev = Connect-Phone
        Push-Location $Root
        try {
            & .\gradlew.bat :app:assembleRelease
            if ($LASTEXITCODE -ne 0) { throw 'Build loi.' }
        } finally { Pop-Location }
        $apk = Join-Path $Root 'app\build\outputs\apk\release\app-release.apk'
        $ver = (Select-String -Path (Join-Path $Root 'app\build.gradle.kts') -Pattern 'versionName = "(.+)"').Matches[0].Groups[1].Value
        New-Item -ItemType Directory -Force (Join-Path $Root 'release') | Out-Null
        Copy-Item $apk (Join-Path $Root "release\ThongBaoNhanh-$ver.apk") -Force
        Write-Host "Dang cai $ver ..."
        & $Adb -s $dev install -r $apk
        if ($LASTEXITCODE -ne 0) { throw 'Cai loi (neu bao chu ky khac nhau: go ban cu tren dien thoai roi cai lai).' }
        & $Adb -s $dev shell am start -n "$Pkg/.ui.MainActivity" | Out-Null
        Write-Host 'Da cai va mo app.'
        if ($Action -eq 'install') { break }
        # 'all' chay tiep phan logs
        & $PSCommandPath logs
    }
    'logs' {
        $dev = Connect-Phone
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $out = Join-Path $Root "device-logs\$stamp"
        New-Item -ItemType Directory -Force $out | Out-Null
        # Log cua app (JSONL), snapshot.json, gcm_dump.txt
        & $Adb -s $dev pull "/sdcard/Android/data/$Pkg/files" $out | Write-Host
        # Thong tin bo sung doc thang tu may tinh
        & $Adb -s $dev shell dumpsys deviceidle whitelist | Out-File -Encoding utf8 (Join-Path $out 'deviceidle.txt')
        & $Adb -s $dev shell dumpsys activity service com.google.android.gms/.gcm.GcmService | Out-File -Encoding utf8 (Join-Path $out 'gcm_from_pc.txt')
        & $Adb -s $dev shell "dumpsys package $Pkg | grep -E 'versionName|granted=true'" | Out-File -Encoding utf8 (Join-Path $out 'app_package.txt')
        & $Adb -s $dev shell "ps -A -o USER,PID,NAME | grep -E 'tbn_shell|thongbaonhanh|gms.persistent'" | Out-File -Encoding utf8 (Join-Path $out 'processes.txt')
        & $Adb -s $dev shell "dumpsys batterystats --charged $Pkg" | Out-File -Encoding utf8 (Join-Path $out 'batterystats.txt')
        & $Adb -s $dev logcat -d -v threadtime -b main,system,crash | Out-File -Encoding utf8 (Join-Path $out 'logcat.txt')
        Write-Host "Da luu vao $out"
    }
    'logcat' {
        $dev = Connect-Phone
        & $Adb -s $dev logcat -v time '*:I' | Select-String -Pattern 'thongbaonhanh|tbn_shell|AndroidRuntime|libadb'
    }
}
