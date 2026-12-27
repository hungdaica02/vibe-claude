<#
  ThongBaoNhanh - build, cai, cap quyen shell va keo log qua cap USB.
  Dien thoai bat "Go loi USB" va cam cap vao may tinh.

  Cach dung (PowerShell, trong thu muc ThongBaoNhanh):
    .\tools\phone.ps1 install    # build release + cai de (giu du lieu) + cap quyen shell
    .\tools\phone.ps1 shell      # chi cap quyen shell (vd. sau khi khoi dong lai may)
    .\tools\phone.ps1 logs       # keo log + trang thai cua app ve device-logs\<thoi gian>\
    .\tools\phone.ps1 all        # install roi logs
    .\tools\phone.ps1 status     # xem ket noi
#>
param(
    [ValidateSet('install', 'shell', 'logs', 'all', 'status', 'logcat')]
    [string]$Action = 'status'
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Pkg = 'com.hung.thongbaonhanh'
$Adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
if (-not (Test-Path $Adb)) { $Adb = 'adb' }
$DeviceFile = Join-Path $PSScriptRoot '.device'

function Connect-Phone {
    $lines = & $Adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' }
    foreach ($l in $lines) {
        $serial = ($l -split '\t')[0]
        if ($serial -notmatch ':\d+$' -and $serial -notlike '*_adb-tls*') {
            Write-Host "Ket noi qua cap USB: $serial"
            Assert-SameDevice $serial
            return $serial
        }
    }
    throw 'Khong thay dien thoai. Cam cap USB, bat Go loi USB va chap nhan hop thoai tren dien thoai.'
}

# Cap quyen thong bao va khoi dong shell nen cho app (song toi khi khoi dong lai may)
function Start-AppShell([string]$dev) {
    $ErrorActionPreference = 'Continue'   # canh bao cua am start (stderr) khong phai loi
    & $Adb -s $dev shell pm grant $Pkg android.permission.POST_NOTIFICATIONS 2>$null
    $start = "/sdcard/Android/data/$Pkg/files/tbn_start.sh"
    & $Adb -s $dev shell am start -n "$Pkg/.ui.MainActivity" 2>&1 | Out-Null
    for ($i = 0; $i -lt 20; $i++) {
        if ((& $Adb -s $dev shell "[ -f $start ] && echo y") -eq 'y') { break }
        Start-Sleep -Milliseconds 500
    }
    $out = & $Adb -s $dev shell sh $start
    Write-Host $out
    $ps = & $Adb -s $dev shell "ps -A -o NAME | grep tbn_shell"
    if (-not $ps) { throw 'Khong khoi dong duoc shell nen.' }
    # Mo lai app de no thay shell va ap dung ngay
    & $Adb -s $dev shell am start -n "$Pkg/.ui.MainActivity" 2>&1 | Out-Null
    Write-Host 'Da cap quyen shell. Co the thao cap.'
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
    'status' { & $Adb devices -l }
    'shell' {
        $dev = Connect-Phone
        Start-AppShell $dev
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
        Get-ChildItem (Join-Path $Root 'release') -Filter 'ThongBaoNhanh-*.apk' | Remove-Item
        Copy-Item $apk (Join-Path $Root "release\ThongBaoNhanh-$ver.apk") -Force
        Write-Host "Dang cai $ver ... (neu dien thoai hoi cai qua USB, bam Cho phep)"
        & $Adb -s $dev install -r $apk
        if ($LASTEXITCODE -ne 0) { throw 'Cai loi (neu dien thoai hoi, bam Cho phep roi chay lai).' }
        Start-Sleep -Seconds 6   # cho shell nen cu (ban APK cu) tu thoat
        Start-AppShell $dev
        if ($Action -eq 'install') { break }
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
        & $Adb -s $dev logcat -v time '*:I' | Select-String -Pattern 'thongbaonhanh|tbn_shell|AndroidRuntime'
    }
}
