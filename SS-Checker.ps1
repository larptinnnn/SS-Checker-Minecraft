# SS-Checker: فقط می‌خواند و گزارش می‌سازد؛ چیزی را پاک یا تغییر نمی‌دهد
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
    Write-Host "Check $(("$item" -split '\\')[-1])  [$t]  ($section)" -ForegroundColor $c
    $rows.Add([pscustomobject]@{Level=$level; Section=$section; Item="$item"; Why="$why"})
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

$mc = Join-Path $env:APPDATA '.minecraft'

Write-Host 'Hidden files...'
$roots = @(@{Path=$env:USERPROFILE; Depth=6})
$roots += Get-ChildItem "$env:SystemDrive\" -Directory -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notmatch '^(Windows|Program Files|Program Files \(x86\)|ProgramData|Users|\$Recycle\.Bin|System Volume Information|Recovery)$' -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
    ForEach-Object { @{Path=$_.FullName; Depth=4} }
$roots += [IO.DriveInfo]::GetDrives() |
    Where-Object { $_.IsReady -and $_.DriveType -in 'Fixed', 'Removable' -and $_.Name -ne "$env:SystemDrive\" } |
    ForEach-Object { @{Path=$_.Name; Depth=4} }

foreach ($root in $roots) {
    Get-ChildItem -LiteralPath $root.Path -Recurse -Depth $root.Depth -Force -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -match '\.(jar|dll|exe|ahk|lua|py|bat|cmd|ps1|zip|png|jpe?g|gif|txt|log|cfg|dat|mp3|mp4|pdf)$' -and $_.FullName -notmatch $other -and $_.FullName -notmatch '\\(Packages|INetCache|\$Recycle\.Bin|libraries)\\' } |
    ForEach-Object {
        $file = $_
        $how = Test-Hidden $file
        if (-not $how) { return }
        $inUser = $file.FullName -match '\\(Downloads|Desktop|Documents|\.minecraft)\\'
        $magic = ''
        if ($file.Extension -notmatch $ext -and $file.Length -gt 3 -and $file.Length -lt 50MB) { $magic = Get-Magic $file.FullName }
        $hit = $null
        if (($file.Extension -eq '.jar' -or $magic -ceq 'PK') -and $file.Length -lt 50MB) { $hit = Test-Jar $file.FullName }
        if ($file.Name -match $cheat) { Add-Row 'bad' 'Hidden' $file.FullName "اسم چیت | $how" }
        elseif ($hit -and $hit -ne 'ERROR') { Add-Row 'bad' 'Hidden' $file.FullName "$hit | $how" }
        elseif ($magic -ceq 'MZ') { Add-Row 'warn' 'Hidden' $file.FullName "در اصل exe یا dll است | $how" }
        elseif ($file.Extension -match '^\.(jar|ahk)$' -or ($inUser -and $file.Extension -match '^\.(dll|exe|lua|py|bat|cmd|ps1)$')) {
            Add-Row 'warn' 'Hidden' $file.FullName $how
        }
    }
}

# فایلی که پشت یک فایل دیگر قایم شده (Alternate Data Stream)
Get-ChildItem "$env:USERPROFILE\Downloads", ([Environment]::GetFolderPath('Desktop')), $mc -Recurse -Depth 3 -Force -File -ErrorAction SilentlyContinue |
ForEach-Object {
    $file = $_
    Get-Item -LiteralPath $file.FullName -Stream * -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.Stream -notin ':$DATA', 'Zone.Identifier', 'SmartScreen' -and $_.Length -gt 1KB } |
    ForEach-Object {
        $level = if ($_.Stream -match $cheat) { 'bad' } else { 'warn' }
        Add-Row $level 'ADS' $file.FullName "داده پنهان: $($_.Stream) ($([int]($_.Length/1KB)) KB)"
    }
}

Write-Host 'Mods...'
$mods = @(Get-ChildItem "$mc\mods","$mc\versions" -Recurse -Force -File -Filter *.jar -ErrorAction SilentlyContinue)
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
        Add-Row 'warn' 'Files' $_.FullName "فایل تازه | $($_.LastWriteTime)"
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
    if ($file.Extension -eq '.zip') { return }
    $magic = Get-Magic $file.FullName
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

# ---------- گزارش ----------
$bad  = @($rows | Where-Object Level -eq 'bad').Count
$warn = @($rows | Where-Object Level -eq 'warn').Count
$ok   = @($rows | Where-Object Level -eq 'ok').Count

$titles = [ordered]@{
    'Hidden'='فایل‌های مخفی'; 'ADS'='داده پنهان پشت فایل'; 'Java'='بازی در حال اجرا'; 'Mods'='مادها'
    'Files'='فایل‌های سیستم'; 'Content'='محتوای داخل فایل'; 'Fake extension'='پسوند قلابی'
    'RecycleBin'='سطل زباله'; 'Deleted'='پاک‌شده‌ها'; 'Renamed'='تغییر نام‌ها'
    'Modrinth'='وضعیت Modrinth'; 'Deleted / Renamed'='تاریخچه حذف'
}
$label = @{bad='چیت'; warn='مشکوک'; ok='اوکی'}
$order = @{bad=0; warn=1; ok=2}
function Enc($s) { [Net.WebUtility]::HtmlEncode("$s") }

$nav = New-Object Text.StringBuilder
$body = New-Object Text.StringBuilder
foreach ($key in $titles.Keys) {
    $list = @($rows | Where-Object Section -eq $key | Sort-Object { $order[$_.Level] })
    if (-not $list.Count) { continue }
    $null = $nav.AppendLine("<button data-cat='$(Enc $key)'><span>$($titles[$key])</span><i>$($list.Count)</i></button>")
    $null = $body.AppendLine("<section data-cat='$(Enc $key)'><h2>$($titles[$key])</h2>")
    foreach ($row in $list) {
        $name = ($row.Item -split '\\')[-1]
        $actions = ''
        if ($row.Item -match '^[A-Za-z]:\\' -and (Test-Path -LiteralPath $row.Item)) {
            $dir = [IO.Path]::GetDirectoryName($row.Item)
            $uri = ([Uri]$dir).AbsoluteUri
            $cmd = 'explorer /select,"' + $row.Item + '"'
            $actions = "<div class='act'><a href='$(Enc $uri)' target='_blank'>باز کردن پوشه</a><button data-cmd='$(Enc $cmd)'>کپی دستور نمایش فایل</button></div>"
        }
        $null = $body.AppendLine("<article class='row $($row.Level)'><span class='tag'>$($label[$row.Level])</span><div class='info'><b dir='ltr'>$(Enc $name)</b><small>$(Enc $row.Why)</small><code dir='ltr'>$(Enc $row.Item)</code></div>$actions</article>")
    }
    $null = $body.AppendLine('</section>')
}

$verdict = if ($bad) { "$bad مورد احتمال چیت" } elseif ($warn) { "$warn مورد نیاز به بررسی" } else { 'چیز مشکوکی پیدا نشد' }
$state = if ($bad) { 'bad' } elseif ($warn) { 'warn' } else { 'ok' }
$info = Enc "$env:COMPUTERNAME / $env:USERNAME / $(Get-Date -Format 'yyyy-MM-dd HH:mm') / $([int]$timer.Elapsed.TotalSeconds)s"

$out = Join-Path ([Environment]::GetFolderPath('Desktop')) 'SS-Report.html'
@"
<!doctype html><html lang='fa' dir='rtl'><head><meta charset='utf-8'>
<meta name='viewport' content='width=device-width, initial-scale=1'><title>گزارش SS</title>
<link rel='stylesheet' href='https://fonts.googleapis.com/css2?family=Vazirmatn:wght@400;500;800&display=swap'>
<style>
:root{--bg:#101a24;--panel:#182635;--line:#2b3f54;--text:#e8f0f7;--mute:#8fa6bc;--bad:#ff5a67;--warn:#f5c04a;--ok:#4fc98a;color-scheme:dark}
*{box-sizing:border-box}
body{font-family:Vazirmatn,Tahoma,sans-serif;background:var(--bg);color:var(--text);margin:0;line-height:1.7}
.wrap{max-width:1150px;margin:auto;padding:28px 20px}
header{border-right:10px solid var(--ok);padding:4px 20px;margin-bottom:24px}
header.bad{border-color:var(--bad)}header.warn{border-color:var(--warn)}
h1{font-size:34px;font-weight:800;margin:0}
header p{color:var(--mute);margin:4px 0 0}
.levels{display:flex;gap:8px;flex-wrap:wrap;margin-bottom:12px}
button,a,input{font:inherit;color:var(--text)}
button,.act a{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:7px 14px;cursor:pointer;text-decoration:none}
button:hover,.act a:hover{border-color:var(--mute)}
:focus-visible{outline:2px solid var(--text);outline-offset:2px}
button.on{background:var(--text);color:var(--bg)}
input{width:100%;background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:12px 16px}
.layout{display:grid;grid-template-columns:230px 1fr;gap:24px;margin-top:20px;align-items:start}
nav{display:flex;flex-direction:column;gap:6px;position:sticky;top:16px}
nav button{display:flex;justify-content:space-between;gap:10px}
nav i{font-style:normal;opacity:.7}
h2{font-size:19px;margin:0 0 10px}
section{margin-bottom:28px}
.row{display:grid;grid-template-columns:70px minmax(0,1fr) auto;gap:14px;align-items:center;background:var(--panel);border-radius:10px;padding:12px 16px;margin-bottom:8px}
.tag{text-align:center;border-radius:6px;font-size:13px;font-weight:800;color:var(--bg);background:var(--ok)}
.bad .tag{background:var(--bad)}.warn .tag{background:var(--warn)}
b,small,code{display:block;text-align:right;overflow-wrap:anywhere}
small{color:var(--mute)}
code{font-family:Consolas,monospace;font-size:12px;color:var(--mute)}
.act{display:flex;flex-direction:column;gap:6px;text-align:center;font-size:13px}
.hide{display:none}
#empty{color:var(--mute)}
@media(max-width:800px){.layout{grid-template-columns:1fr}nav{position:static;flex-direction:row;flex-wrap:wrap}.row{grid-template-columns:70px minmax(0,1fr)}.act{grid-column:1/-1;flex-direction:row}}
</style></head><body><div class='wrap'>
<header class='$state'><h1>$verdict</h1><p dir='ltr' style='text-align:right'>$info</p></header>
<div class='levels'>
<button class='on' data-level=''>همه</button>
<button data-level='bad'>چیت: $bad</button>
<button data-level='warn'>مشکوک: $warn</button>
<button data-level='ok'>اوکی: $ok</button>
</div>
<input id='search' placeholder='جستجوی اسم یا مسیر فایل'>
<div class='layout'>
<nav><button class='on' data-cat=''><span>همه دسته‌ها</span><i>$($rows.Count)</i></button>
$nav</nav>
<main>
$body
<p id='empty' class='hide'>موردی با این فیلتر پیدا نشد.</p>
</main></div></div>
<script>
var level='', cat='';
function all(s){return document.querySelectorAll(s)}
var search=document.getElementById('search');
function show(){
  var q=search.value.toLowerCase(), total=0;
  all('section').forEach(function(sec){
    var n=0;
    sec.querySelectorAll('.row').forEach(function(r){
      var v=(!level||r.classList.contains(level))&&r.textContent.toLowerCase().indexOf(q)>-1;
      r.classList.toggle('hide',!v); if(v)n++;
    });
    var on=n>0&&(!cat||sec.dataset.cat===cat);
    sec.classList.toggle('hide',!on); if(on)total+=n;
  });
  document.getElementById('empty').classList.toggle('hide',total>0);
}
function mark(list,el){list.forEach(function(x){x.classList.toggle('on',x===el)})}
all('.levels button').forEach(function(b){b.onclick=function(){level=b.dataset.level;mark(all('.levels button'),b);show()}});
all('nav button').forEach(function(b){b.onclick=function(){cat=b.dataset.cat;mark(all('nav button'),b);show()}});
all('[data-cmd]').forEach(function(b){b.onclick=function(){
  var t=b.dataset.cmd;
  function done(){b.textContent='کپی شد (Win+R)'}
  navigator.clipboard.writeText(t).then(done,function(){prompt('Win+R',t)});
}});
search.oninput=show;
show();
</script></body></html>
"@ | Set-Content $out -Encoding UTF8

Write-Host "Done: CHEAT?=$bad  SUSPICIOUS=$warn  Time=$([int]$timer.Elapsed.TotalSeconds)s" -ForegroundColor Cyan
Start-Process $out

# با زدن شماره، Explorer باز می‌شود و همان فایل انتخاب می‌شود
$found = @($rows | Where-Object { $_.Level -ne 'ok' -and $_.Item -match '^[A-Za-z]:\\' -and (Test-Path -LiteralPath $_.Item) } | Sort-Object { $order[$_.Level] })
if ($found.Count) {
    Write-Host ''
    for ($i = 0; $i -lt $found.Count; $i++) {
        $color = if ($found[$i].Level -eq 'bad') { 'Red' } else { 'Yellow' }
        Write-Host "[$($i + 1)] $($found[$i].Item)" -ForegroundColor $color
    }
    while ($true) {
        $pick = Read-Host 'Number to open the file (Enter = exit)'
        if (-not $pick) { break }
        $n = 0
        if ([int]::TryParse($pick, [ref]$n) -and $n -ge 1 -and $n -le $found.Count) {
            Start-Process explorer.exe -ArgumentList "/select,`"$($found[$n - 1].Item)`""
        }
    }
}
