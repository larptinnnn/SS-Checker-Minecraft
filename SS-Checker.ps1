# SS-Checker: فقط می‌خواند و گزارش می‌سازد؛ چیزی را پاک یا تغییر نمی‌دهد
$cheat = 'wurst|meteor-client|meteorclient|liquidbounce|aristois|vape(lite|v4|client)?\b|prestige|krypton|doomsday|killaura|aimassist|autoclick|auto-click|triggerbot|autocrystal|xray|x-ray|injector'
$ext = '\.(jar|dll|exe|ahk|lua|py|bat|cmd|ps1|zip)$'
$rows = New-Object System.Collections.Generic.List[object]
$other = '\\(steamapps|Steam|Epic Games|Riot Games|Rockstar Games|Ubisoft|EA Games|Battle\.net|Roblox|FiveM|Discord|NVIDIA|Microsoft|Google|Adobe)\\'
function Add-Row($level, $section, $item, $why) {
    $c = @{bad='Red'; warn='Yellow'; ok='Green'}[$level]
    $t = @{bad='CHEAT?'; warn='SUSPICIOUS'; ok='OK'}[$level]
    Write-Host "Check $(("$item" -split '\\')[-1])  [$t]  ($section)" -ForegroundColor $c
    $rows.Add([pscustomobject]@{Level=$level; Section=$section; Item=$item; Why=$why})
}
$timer = [Diagnostics.Stopwatch]::StartNew()
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrator')
Add-Type -AssemblyName System.IO.Compression.FileSystem

$code = 'killaura|autocrystal|crystalaura|aimassist|triggerbot|autoclicker|selfdestruct|wurstclient|meteordevelopment|liquidbounce'
$latin = [Text.Encoding]::GetEncoding(28591)

# محتوای داخل jar را می‌خواند، نه فقط اسم آن
function Test-Jar($path) {
    $zip = $null
    try {
        $zip = [IO.Compression.ZipFile]::OpenRead($path)
        foreach ($e in $zip.Entries) {
            if ($e.FullName -match $code) { return "داخل jar: $($e.FullName)" }
            if ($e.Name -like '*.class' -and $e.Length -lt 1MB) {
                $m = New-Object IO.MemoryStream
                $st = $e.Open(); $st.CopyTo($m); $st.Dispose()
                if ($latin.GetString($m.ToArray()) -match $code) { return "متن '$($Matches[0])' در $($e.FullName)" }
            }
        }
    } catch { return 'ERROR' } finally { if ($zip) { $zip.Dispose() } }
}

Write-Host 'Mods...'
$mc = Join-Path $env:APPDATA '.minecraft'
$mods = @(Get-ChildItem "$mc\mods","$mc\versions" -Recurse -File -Filter *.jar -ErrorAction SilentlyContinue)
$hash = @{}
$mods | ForEach-Object { $hash[$_.FullName] = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA1).Hash.ToLower() }
$known = $null
if ($mods.Count) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $json = @{hashes=@($hash.Values); algorithm='sha1'} | ConvertTo-Json
        $known = Invoke-RestMethod -Method Post -Uri 'https://api.modrinth.com/v2/version_files' -ContentType 'application/json' -Body $json -UserAgent 'SS-Checker' -TimeoutSec 20
    } catch { Add-Row 'warn' 'Modrinth' 'بررسی Hash انجام نشد' 'اتصال برقرار نشد' }
}
foreach ($f in $mods) {
    $verified = $known -and $known.PSObject.Properties[$hash[$f.FullName]]
    if ($f.Name -match $cheat) { Add-Row 'bad' 'Mods' $f.FullName 'اسم چیت در نام فایل' }
    elseif ($verified) { Add-Row 'ok' 'Mods' $f.FullName 'فایل اصلی ثبت‌شده در Modrinth' }
    else {
        $hit = Test-Jar $f.FullName
        if ($hit -eq 'ERROR') { Add-Row 'warn' 'Mods' $f.FullName 'jar باز نشد' }
        elseif ($hit) { Add-Row 'bad' 'Mods' $f.FullName $hit }
        else { Add-Row 'warn' 'Mods' $f.FullName 'در Modrinth پیدا نشد (ناشناس)' }
    }
}

Write-Host 'Files...'
$dirs = @(
    "$env:USERPROFILE\Downloads",
    [Environment]::GetFolderPath('Desktop'),
    [Environment]::GetFolderPath('MyDocuments'),
    $env:TEMP,
    $env:APPDATA
)
Get-ChildItem $dirs -Recurse -Depth 3 -Force -File -ErrorAction SilentlyContinue |
Where-Object { $_.Extension -match $ext -and $_.FullName -notmatch $other -and $_.FullName -notlike "$mc\mods\*" -and $_.FullName -notlike "$mc\versions\*" } | ForEach-Object {
    if ($_.Name -match $cheat) { Add-Row 'bad' 'Files' $_.FullName "اسم مشکوک به چیت | $($_.LastWriteTime)" }
    elseif ($_.Extension -match '^\.(jar|ahk)$' -and $_.LastWriteTime -gt (Get-Date).AddDays(-3) -and $_.FullName -match '\\(Temp|Downloads|Desktop)\\') {
        $why = "فایل تازه | $($_.LastWriteTime)"
        Add-Row 'warn' 'Files' $_.FullName $why
    }
    else { Write-Host "Check $($_.Name)  [OK]" -ForegroundColor Green }
}

Write-Host 'Content / Fake extension...'
$scan = @("$env:USERPROFILE\Downloads", [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'), $env:TEMP, $mc)
Get-ChildItem $scan -Recurse -Depth 3 -Force -File -ErrorAction SilentlyContinue |
Where-Object { $_.Extension -match '^\.(jar|zip|png|jpe?g|gif|txt|log|cfg|mp3|mp4|pdf)$' -and $_.Length -gt 3 -and $_.Length -lt 50MB -and $_.FullName -notmatch $other -and $_.FullName -notlike "$mc\mods\*" -and $_.FullName -notlike "$mc\versions\*" -and $_.FullName -notlike "$mc\libraries\*" } | ForEach-Object {
    $file = $_
    if ($file.Extension -eq '.jar') {
        $hit = Test-Jar $file.FullName
        if ($hit -and $hit -ne 'ERROR') { Add-Row 'bad' 'Content' $file.FullName $hit }
        return
    }
    try {
        $st = [IO.File]::OpenRead($file.FullName)
        $b = New-Object byte[] 2
        $null = $st.Read($b, 0, 2); $st.Dispose()
    } catch { return }
    $magic = $latin.GetString($b)
    if ($file.Extension -eq '.zip') { return }
    if ($magic -ceq 'MZ') { Add-Row 'warn' 'Fake extension' $file.FullName 'در اصل exe یا dll است' }
    elseif ($magic -ceq 'PK') {
        $hit = Test-Jar $file.FullName
        if ($hit -and $hit -ne 'ERROR') { Add-Row 'bad' 'Fake extension' $file.FullName $hit }
        else {
            try {
                $z = [IO.Compression.ZipFile]::OpenRead($file.FullName)
                if ($z.Entries | Where-Object Name -like '*.class') { Add-Row 'warn' 'Fake extension' $file.FullName 'در اصل jar است' }
                $z.Dispose()
            } catch {}
        }
    }
}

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

$order = @{bad=0; warn=1; ok=2}
$label = @{bad='چیت'; warn='مشکوک'; ok='اوکی'}
$body = $rows | Sort-Object { $order[$_.Level] } | ForEach-Object {
    $name = ("$($_.Item)" -split '\\')[-1]
    $n, $p, $sec, $why = $name, $_.Item, $_.Section, $_.Why | ForEach-Object { [Net.WebUtility]::HtmlEncode("$_") }
    "<div class='row $($_.Level)'><span class='tag'>$($label[$_.Level])</span><div><b dir='ltr'>$n</b><small>$sec • $why</small><small dir='ltr'>$p</small></div></div>"
}
$out = Join-Path ([Environment]::GetFolderPath('Desktop')) 'SS-Report.html'
$ok = @($rows | Where-Object Level -eq 'ok').Count
@"
<!doctype html><html dir='rtl'><head><meta charset='utf-8'><title>SS Report</title><style>
body{font-family:Tahoma,sans-serif;background:#0f1220;color:#eee;max-width:900px;margin:auto;padding:20px}
.cards{display:flex;gap:10px}
.card{flex:1;padding:14px;border-radius:14px;background:#1b1f33;border:0;color:#eee;font:inherit;font-size:18px;cursor:pointer}
input{width:100%;box-sizing:border-box;margin:14px 0;padding:12px;border-radius:10px;border:1px solid #333a5c;background:#1b1f33;color:#eee}
.row{display:flex;gap:12px;align-items:center;background:#1b1f33;border-radius:12px;padding:12px;margin:8px 0;border-right:6px solid}
.row div{min-width:0;word-break:break-all}
b{display:block;font-size:16px;text-align:right}
small{display:block;color:#9aa3c7;margin-top:4px;text-align:right}
.tag{min-width:60px;text-align:center;padding:5px;border-radius:8px;font-size:13px;color:#000}
.bad{border-color:#ff4d5e}.bad .tag{background:#ff4d5e}
.warn{border-color:#ffd43b}.warn .tag{background:#ffd43b}
.ok{border-color:#40c057}.ok .tag{background:#40c057}
</style></head><body><h2>گزارش بررسی ماینکرفت</h2>
<div class='cards'>
<button class='card' onclick="f('')">همه</button>
<button class='card bad' onclick="f('bad')">چیت: $bad</button>
<button class='card warn' onclick="f('warn')">مشکوک: $warn</button>
<button class='card ok' onclick="f('ok')">اوکی: $ok</button>
</div>
<input placeholder='جستجو: xray.zip' oninput="q=this.value.toLowerCase();show()">
$($body -join "`n")
<script>
var l='',q='';
function f(x){l=x;show()}
function show(){document.querySelectorAll('.row').forEach(function(r){r.style.display=(!l||r.classList.contains(l))&&r.textContent.toLowerCase().indexOf(q)>-1?'':'none'})}
</script></body></html>
"@ | Set-Content $out -Encoding UTF8
Write-Host "Done: CHEAT?=$bad  SUSPICIOUS=$warn  Time=$([int]$timer.Elapsed.TotalSeconds)s" -ForegroundColor Cyan
Start-Process $out
