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

Write-Host 'Mods...'
$mc = Join-Path $env:APPDATA '.minecraft'
Get-ChildItem "$mc\mods","$mc\versions" -Recurse -File -Filter *.jar -ErrorAction SilentlyContinue | ForEach-Object {
    $level = 'ok'; $why = 'نشانه‌ای پیدا نشد'
    if ($_.Name -match $cheat) { $level = 'bad'; $why = 'اسم چیت در نام فایل' }
    else {
        try {
            $zip = [IO.Compression.ZipFile]::OpenRead($_.FullName)
            $hit = $zip.Entries | Where-Object { $_.FullName -match $cheat } | Select-Object -First 1
            if ($hit) { $level = 'bad'; $why = "داخل jar: $($hit.FullName)" }
            $zip.Dispose()
        } catch { $level = 'warn'; $why = 'jar باز نشد' }
    }
    Add-Row $level 'Mods' $_.FullName $why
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
    $head = 'Usn','Name','Len','ReasonNo','Reason','Time'
    cmd /c "fsutil usn readjournal $env:SystemDrive csv | findstr /i /c:.jar /c:.ahk /c:.dll /c:.exe /c:.lua" |
    Where-Object { $_ -match '^\d+,' -and ($_ -match $cheat -or $_ -match '\.(jar|ahk)"?,') } |
    ConvertFrom-Csv -Header $head | ForEach-Object {
        $r = [Convert]::ToInt64($_.ReasonNo, 16)
        $type = $null
        if ($r -band 0x200) { $type = 'Deleted' }
        elseif ($r -band 0x1000) { $type = 'Rename (old name)' }
        elseif ($r -band 0x2000) { $type = 'Rename (new name)' }
        if ($type) {
            if ($_.Name -match $cheat) { Add-Row 'bad' $type $_.Name $_.Time }
            elseif ($_.Name -match '\.(jar|ahk)$') { Add-Row 'warn' $type $_.Name $_.Time }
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
