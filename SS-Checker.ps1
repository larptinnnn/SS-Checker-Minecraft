# SS-Checker: فقط می‌خواند و نتیجه را به سایت می‌فرستد؛ چیزی را پاک، تغییر یا ذخیره نمی‌کند
$site = 'https://l5977u5chl.apps.bot-hosting.cloud/'          # آدرس سایت خودت
$Deep = $false   # $true = بررسی کامل همه کلاس‌ها (خیلی کندتر)
$UploadKey = 'b0ee98506d9323add0524f0fb046eaa3'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Write-Host 'This checker scans your Minecraft folders, running Java, Recycle Bin and deleted-file history.' -ForegroundColor Cyan
Write-Host "File names and full paths (including your Windows user name) will be SENT to $site and kept 24 hours." -ForegroundColor Cyan
if ((Read-Host 'Type YES to agree') -ne 'YES') { return }

$cheat = 'wurst|meteor-client|meteorclient|liquidbounce|aristois|vape(lite|v4|client)?\b|prestige|krypton|doomsday|killaura|aimassist|autoclick|auto-click|triggerbot|autocrystal|xray|x-ray|injector'
$ext = '\.(jar|dll|exe|ahk|lua|py|bat|cmd|ps1|zip)$'
$rows = New-Object System.Collections.Generic.List[object]
$added = @{}
$other = '\\(steamapps|Steam|Epic Games|Riot Games|Rockstar Games|Ubisoft|EA Games|Battle\.net|Roblox|FiveM|Discord|NVIDIA|Microsoft|Google|Adobe)\\'
function Add-Row($level, $section, $item, $why) {
    # هر فایل فقط یک بار در گزارش می‌آید
    $key = if ($section -ne 'ADS' -and "$item" -match '^[A-Za-z]:\\') { "$item" } else { "$section|$item" }
    if ($added.ContainsKey($key)) { return }
    $added[$key] = $true
    $c = @{bad='Red'; warn='Yellow'; ok='Green'}[$level]
    $t = @{bad='CHEAT?'; warn='SUSPICIOUS'; ok='OK'}[$level]
    # چاپ هزاران خط سالم اسکن را کند می‌کند
    if ($level -ne 'ok') { Write-Host "Check $(("$item" -split '\\')[-1])  [$t]  ($section)" -ForegroundColor $c }
    $rows.Add([pscustomobject]@{Level=$level; Section=$section; Item="$item"; Why="$why"})
}
$timer = [Diagnostics.Stopwatch]::StartNew()
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrator')
Add-Type -AssemblyName System.IO.Compression.FileSystem

$code = 'killaura|autocrystal|crystalaura|aimassist|triggerbot|autoclicker|selfdestruct|wurstclient|meteordevelopment|liquidbounce'
$latin = [Text.Encoding]::GetEncoding(28591)

# محتوای داخل jar را می‌خواند، نه فقط اسم آن
function Test-Jar($path, [switch]$namesOnly) {
    $zip = $null
    try {
        $zip = [IO.Compression.ZipFile]::OpenRead($path)
        foreach ($e in $zip.Entries) {
            if ($e.FullName -match $code) { return "داخل jar: $($e.FullName)" }
            if (-not $namesOnly -and $e.Name -like '*.class' -and $e.Length -lt 1MB) {
                $m = New-Object IO.MemoryStream
                $st = $e.Open(); $st.CopyTo($m); $st.Dispose()
                if ($latin.GetString($m.ToArray()) -match $code) { return "متن '$($Matches[0])' در $($e.FullName)" }
            }
        }
    } catch { return 'ERROR' } finally { if ($zip) { $zip.Dispose() } }
}

# دو بایت اول فایل (برای تشخیص پسوند قلابی)
function Get-Magic($path) {
    try {
        $st = [IO.File]::OpenRead($path)
        $b = New-Object byte[] 2
        $null = $st.Read($b, 0, 2); $st.Dispose()
        return $latin.GetString($b)
    } catch { return '' }
}

# آیا خود فایل یا یکی از پوشه‌های بالای آن مخفی است؟
function Test-Hidden($file) {
    if ($file.Attributes -band [IO.FileAttributes]'Hidden, System') { return 'خود فایل مخفی است' }
    $d = $file.Directory
    while ($d -and $d.Parent) {
        if ($d.Name -notin 'AppData', 'ProgramData' -and ($d.Attributes -band [IO.FileAttributes]::Hidden)) { return "داخل پوشه مخفی: $($d.Name)" }
        $d = $d.Parent
    }
}

# ---------- پیدا کردن پوشه کلاینت ----------
$candidates = @(
    "$env:APPDATA\.minecraft"
    "$env:APPDATA\.tlauncher"
    "$env:USERPROFILE\.lunarclient"
    "$env:APPDATA\.feather"
    "$env:APPDATA\Badlion Client"
    "$env:APPDATA\PrismLauncher"
    "$env:APPDATA\MultiMC"
    "$env:APPDATA\ModrinthApp"
    "$env:APPDATA\com.modrinth.theseus"
    "$env:USERPROFILE\curseforge\minecraft"
)
# مسیر بازی در حال اجرا (اگر پوشه جای دیگری باشد)
Get-CimInstance Win32_Process -Filter "Name='javaw.exe' OR Name='java.exe'" | ForEach-Object {
    if ($_.CommandLine -match '--gameDir\s+(?:"([^"]+)"|(\S+))') { $candidates += "$($Matches[1])$($Matches[2])" }
}
$manual = Read-Host 'Client folder path (Enter = auto)'
if ($manual) { $candidates = @($manual.Trim().Trim('"')) }

$clients = @($candidates | Where-Object { Test-Path -LiteralPath $_ -PathType Container } |
    ForEach-Object { (Get-Item -LiteralPath $_ -Force).FullName.TrimEnd('\') } | Sort-Object -Unique)
# پوشه‌ای که داخل پوشه دیگری از همین لیست است دوباره اسکن نمی‌شود
$clients = @($clients | Where-Object { $c = $_; -not ($clients | Where-Object { $c.StartsWith("$_\", [StringComparison]::OrdinalIgnoreCase) }) })

if (-not $clients.Count) {
    Write-Host 'Minecraft client folder not found!' -ForegroundColor Red
    Read-Host 'Enter = exit'
    return
}
$clients | ForEach-Object { Write-Host "Client folder: $_" -ForegroundColor Cyan }

# همه فایل‌ها، بدون محدودیت عمق و پسوند
$files = @(Get-ChildItem -LiteralPath $clients -Recurse -Force -File -ErrorAction SilentlyContinue)
Write-Host "Total files: $($files.Count)" -ForegroundColor Cyan

Write-Host 'Modrinth...'
$hash = @{}
$files | Where-Object { $_.Extension -in '.jar', '.zip' } | ForEach-Object {
    $h = Get-FileHash -LiteralPath $_.FullName -Algorithm SHA1 -ErrorAction SilentlyContinue
    if ($h) { $hash[$_.FullName] = $h.Hash.ToLower() }
}
$known = $null
if ($hash.Count) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $json = @{hashes=@($hash.Values); algorithm='sha1'} | ConvertTo-Json
        $known = Invoke-RestMethod -Method Post -Uri 'https://api.modrinth.com/v2/version_files' -ContentType 'application/json' -Body $json -UserAgent 'SS-Checker' -TimeoutSec 30
    } catch { Add-Row 'warn' 'Modrinth' 'بررسی Hash انجام نشد' 'اتصال برقرار نشد' }
}

# متن لاگ‌ها و کانفیگ‌ها (فایل gz هم باز می‌شود)
function Test-Text($path) {
    $fs = $null
    try {
        $fs = New-Object IO.FileStream($path, 'Open', 'Read', 'ReadWrite')
        $src = $fs
        if ($path -like '*.gz') { $src = New-Object IO.Compression.GZipStream($fs, [IO.Compression.CompressionMode]::Decompress) }
        $reader = New-Object IO.StreamReader($src)
        if ($reader.ReadToEnd() -match $code) { return $Matches[0] }
    } catch {} finally { if ($fs) { $fs.Dispose() } }
}

Write-Host 'Scanning all files (this can take a few minutes)...'
$i = 0
foreach ($file in $files) {
    $i++
    if ($i % 100 -eq 0) { Write-Progress -Activity 'Scanning' -Status "$i / $($files.Count)" -PercentComplete ($i * 100 / $files.Count) }
    $path = $file.FullName
    $x = $file.Extension.ToLower()
    $section = if ($path -match '\\mods\\') { 'Mods' } else { 'Files' }

    # پوشه‌های خود بازی (کتابخانه، جاوا، صدا و تصویر) سبک‌تر بررسی می‌شوند
    $heavy = -not $Deep -and $path -match '\\(libraries|runtime|assets|processedMods|remappedJars)\\'

    # داده پنهان پشت فایل
    $(if (-not $heavy) { Get-Item -LiteralPath $path -Stream * -Force -ErrorAction SilentlyContinue }) |
    Where-Object { $_.Stream -notin ':$DATA', 'Zone.Identifier', 'SmartScreen' -and $_.Length -gt 1KB } |
    ForEach-Object {
        $level = if ($_.Stream -match $cheat) { 'bad' } else { 'warn' }
        Add-Row $level 'ADS' $path "داده پنهان: $($_.Stream) ($([int]($_.Length/1KB)) KB)"
    }

    $verified = $known -and $hash[$path] -and $known.PSObject.Properties[$hash[$path]]
    $magic = ''
    if ($file.Length -gt 3) { $magic = Get-Magic $path }
    $hit = $null
    if (-not $verified -and ($x -in '.jar', '.zip' -or $magic -ceq 'PK') -and $file.Length -lt 200MB) { $hit = Test-Jar $path -namesOnly:$heavy }
    $how = Test-Hidden $file

    if ($file.Name -match $cheat) { Add-Row 'bad' $section $path 'اسم چیت در نام فایل' }
    elseif ($hit -and $hit -ne 'ERROR') { Add-Row 'bad' $section $path $hit }
    elseif ($magic -ceq 'MZ' -and $x -notin '.exe', '.dll', '.node', '.pyd') { Add-Row 'warn' 'Fake extension' $path 'در اصل exe یا dll است' }
    elseif ($x -eq '.ahk') { Add-Row 'warn' $section $path 'اسکریپت AutoHotkey' }
    elseif ($how) { Add-Row 'warn' 'Hidden' $path $how }
    elseif ($hit -eq 'ERROR' -and $x -eq '.jar') { Add-Row 'warn' $section $path 'jar باز نشد' }
    else {
        $word = $null
        if ($path -match '\.(log|log\.gz|txt|json|cfg|toml|properties)$' -and $file.Length -lt 5MB) { $word = Test-Text $path }
        if ($word) { Add-Row 'warn' 'Logs' $path "کلمه '$word' داخل متن (ممکن است فقط چت باشد)" }
        elseif ($verified) { Add-Row 'ok' $section $path 'فایل اصلی ثبت‌شده در Modrinth' }
        elseif ($section -eq 'Mods' -and $x -eq '.jar') { Add-Row 'warn' 'Mods' $path 'در Modrinth پیدا نشد (ناشناس)' }
        elseif ($x -in '.jar', '.zip', '.exe', '.dll') { Add-Row 'ok' $section $path 'مورد مشکوکی پیدا نشد' }
        else { Add-Row 'ok' $section $path 'مورد مشکوکی پیدا نشد' }
    }
}
Write-Progress -Activity 'Scanning' -Completed

Write-Host 'Java...'
Get-CimInstance Win32_Process -Filter "Name='javaw.exe' OR Name='java.exe'" | ForEach-Object {
    if ($_.CommandLine -match '-javaagent:("[^"]+"|\S+)') {
        $a = $Matches[0]
        $level = if ($a -match $cheat) { 'bad' } else { 'warn' }
        Add-Row $level 'Java' $a 'javaagent'
    }
    Get-Process -Id $_.ProcessId -Module -ErrorAction SilentlyContinue |
    Where-Object { $_.FileName -match $cheat -or $_.FileName -match '\\(Temp|Downloads|Desktop)\\' } | ForEach-Object {
        $level = if ($_.FileName -match $cheat) { 'bad' } else { 'warn' }
        Add-Row $level 'Java' $_.FileName 'DLL لود شده در بازی'
    }
}

Write-Host 'Recycle Bin...'
(New-Object -ComObject Shell.Application).Namespace(10).Items() |
Where-Object { ($_.Name -match $cheat -or $_.Name -match '\.(jar|ahk)$') -and "$($_.ExtendedProperty('System.Recycle.DeletedFrom'))\" -notmatch $other } | ForEach-Object {
    $level = if ($_.Name -match $cheat) { 'bad' } else { 'warn' }
    Add-Row $level 'RecycleBin' $_.Name "از مسیر: $($_.ExtendedProperty('System.Recycle.DeletedFrom'))"
}

Write-Host 'Deleted / Renamed...'
if ($admin) {
    $head = 'Usn','Name','Len','ReasonNo','Reason','Time','AttrNo','Attr','FileId'
    $old = @{}; $seen = @{}
    $interest = '\.(jar|ahk)$'
    cmd /c "fsutil usn readjournal $env:SystemDrive csv | findstr /i /c:.jar /c:.ahk /c:.dll /c:.exe /c:.lua /c:0x00001000 /c:0x00002000" |
    Where-Object { $_ -match '^\d+,' } | ConvertFrom-Csv -Header $head | ForEach-Object {
        $r = [Convert]::ToInt64($_.ReasonNo, 16)
        if ($r -band 0x1000) { $old[$_.FileId] = $_.Name; return }
        $type = $null; $item = $_.Name
        if (($r -band 0x2000) -and $old.ContainsKey($_.FileId)) {
            $from = $old[$_.FileId]; $old.Remove($_.FileId)
            if ($from -ne $_.Name -and ($from -match $interest -or $_.Name -match $interest -or "$from $($_.Name)" -match $cheat)) {
                $type = 'Renamed'; $item = "$from → $($_.Name)"
            }
        }
        elseif ($r -band 0x200) {
            if ($_.Name -match $interest -or $_.Name -match $cheat) { $type = 'Deleted' }
        }
        if ($type -and -not $seen["$type$item"]) {
            $seen["$type$item"] = $true
            $level = if ($item -match $cheat) { 'bad' } else { 'warn' }
            Add-Row $level $type $item $_.Time
        }
    }
} else {
    Add-Row 'warn' 'Deleted / Renamed' 'بررسی نشد' 'PowerShell را Run as administrator کنید'
}

# ---------- ارسال نتیجه (روی این سیستم چیزی ذخیره نمی‌شود) ----------
$send = @($rows | ForEach-Object {
    @{ level = $_.Level; name = ($_.Item -split '\\')[-1]; why = $_.Why; path = $_.Item }
})
$bytes = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json @{ rows = $send } -Depth 4 -Compress))
do {
    $retry = $false
    try {
        $answer = Invoke-RestMethod -Method Post -Uri "$($site.TrimEnd('/'))/api/upload" -Headers @{ 'X-Upload-Key' = $UploadKey } -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 60
        Write-Host "Result: $($site.TrimEnd('/'))$($answer.path)" -ForegroundColor Cyan
    } catch {
        Write-Host "Send failed: $($_.Exception.Message)" -ForegroundColor Red
        $retry = (Read-Host 'Type R to retry') -eq 'R'
    }
} while ($retry)
Read-Host 'Enter = exit'
