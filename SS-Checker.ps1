# SS-Checker: فقط می‌خواند و گزارش را روی همین سیستم می‌سازد؛ فقط همان گزارش را (با تأیید خودت) پاک می‌کند
$Deep = $false   # $true = بررسی کامل همه کلاس‌ها (خیلی کندتر)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Write-Host 'This checker scans your Minecraft folders, running Java, Recycle Bin and deleted-file history.' -ForegroundColor Cyan
Write-Host 'The report is saved on THIS computer only. Only file hashes (no names or paths) are sent to api.modrinth.com.' -ForegroundColor Cyan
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

$code = 'killaura|autocrystal|crystalaura|aimassist|triggerbot|autoclicker|selfdestruct|wurstclient|meteordevelopment|liquidbounce'

# ---------- موتور اسکن چندهسته‌ای (C#) ----------
$cs = @'
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

public class ScanResult {
    public string Magic = "";
    public string Hit;
    public string Word;
    public List<string> Streams = new List<string>();
    public List<long> Sizes = new List<long>();
}

public static class FastScan {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct StreamData {
        public long Size;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 296)] public string Name;
    }
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    static extern IntPtr FindFirstStreamW(string path, int level, out StreamData data, int flags);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    static extern bool FindNextStreamW(IntPtr handle, out StreamData data);
    [DllImport("kernel32.dll")]
    static extern bool FindClose(IntPtr handle);

    static readonly Encoding Latin = Encoding.GetEncoding(28591);

    static FileStream Open(string p) {
        return new FileStream(p, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
    }

    static ParallelOptions Options() {
        ParallelOptions o = new ParallelOptions();
        o.MaxDegreeOfParallelism = Math.Max(2, Math.Min(8, Environment.ProcessorCount));
        return o;
    }

    public static string[] Hashes(string[] paths) {
        string[] result = new string[paths.Length];
        Parallel.For(0, paths.Length, Options(), i => {
            try {
                using (FileStream fs = Open(paths[i]))
                using (SHA1 sha = SHA1.Create())
                    result[i] = BitConverter.ToString(sha.ComputeHash(fs)).Replace("-", "").ToLowerInvariant();
            } catch { }
        });
        return result;
    }

    static void ReadStreams(string path, ScanResult r) {
        try {
            string p = path.StartsWith("\\\\") ? path : "\\\\?\\" + path;
            StreamData d;
            IntPtr h = FindFirstStreamW(p, 0, out d, 0);
            if (h == new IntPtr(-1)) return;
            try {
                do {
                    int end = d.Name.LastIndexOf(':');
                    if (end <= 1) continue;
                    string name = d.Name.Substring(1, end - 1);
                    if (d.Size > 1024 && !name.Equals("Zone.Identifier", StringComparison.OrdinalIgnoreCase)
                        && !name.Equals("SmartScreen", StringComparison.OrdinalIgnoreCase)) {
                        r.Streams.Add(name); r.Sizes.Add(d.Size);
                    }
                } while (FindNextStreamW(h, out d));
            } finally { FindClose(h); }
        } catch { }
    }

    static string Jar(string path, Regex code, bool namesOnly) {
        try {
            using (FileStream fs = Open(path))
            using (ZipArchive zip = new ZipArchive(fs, ZipArchiveMode.Read)) {
                foreach (ZipArchiveEntry e in zip.Entries)
                    if (code.IsMatch(e.FullName)) return "داخل jar: " + e.FullName;
                if (namesOnly) return null;
                foreach (ZipArchiveEntry e in zip.Entries) {
                    if (!e.Name.EndsWith(".class", StringComparison.OrdinalIgnoreCase) || e.Length >= 1048576) continue;
                    using (Stream s = e.Open())
                    using (MemoryStream m = new MemoryStream((int)e.Length)) {
                        s.CopyTo(m);
                        Match x = code.Match(Latin.GetString(m.GetBuffer(), 0, (int)m.Length));
                        if (x.Success) return "متن '" + x.Value + "' در " + e.FullName;
                    }
                }
            }
        } catch { return "ERROR"; }
        return null;
    }

    static string Text(string path, Regex code) {
        try {
            using (FileStream fs = Open(path)) {
                Stream s = fs;
                if (path.EndsWith(".gz", StringComparison.OrdinalIgnoreCase)) s = new GZipStream(fs, CompressionMode.Decompress);
                using (StreamReader reader = new StreamReader(s)) {
                    string line;
                    while ((line = reader.ReadLine()) != null) {
                        Match x = code.Match(line);
                        if (x.Success) return x.Value;
                    }
                }
            }
        } catch { }
        return null;
    }

    public static ScanResult[] Scan(string[] paths, long[] sizes, bool[] heavy, bool[] verified, string pattern) {
        Regex code = new Regex(pattern, RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.Compiled);
        Regex textFile = new Regex(@"\.(log|log\.gz|txt|json|cfg|toml|properties)$", RegexOptions.IgnoreCase);
        ScanResult[] result = new ScanResult[paths.Length];
        Parallel.For(0, paths.Length, Options(), i => {
            ScanResult r = new ScanResult();
            result[i] = r;
            string p = paths[i];
            if (!heavy[i]) ReadStreams(p, r);
            if (sizes[i] > 3) {
                try {
                    using (FileStream fs = Open(p)) {
                        byte[] b = new byte[2];
                        fs.Read(b, 0, 2);
                        r.Magic = Latin.GetString(b);
                    }
                } catch { }
            }
            string ext = Path.GetExtension(p).ToLowerInvariant();
            if (!verified[i] && (ext == ".jar" || ext == ".zip" || r.Magic == "PK") && sizes[i] < 209715200)
                r.Hit = Jar(p, code, heavy[i]);
            // کتابخانه‌ها و فایل‌های صدا/تصویر بازی متن لاگ ندارند
            if (!heavy[i] && sizes[i] < 5242880 && textFile.IsMatch(p)) r.Word = Text(p, code);
        });
        return result;
    }
}
'@
if ($PSVersionTable.PSEdition -eq 'Core') { Add-Type -TypeDefinition $cs }
else { Add-Type -TypeDefinition $cs -ReferencedAssemblies 'System.IO.Compression' }

# مخفی بودن هر پوشه فقط یک بار حساب می‌شود
$dirCache = @{}
function Get-HiddenDir($dir) {
    if (-not $dir -or -not $dir.Parent) { return '' }
    $k = $dir.FullName
    if (-not $dirCache.ContainsKey($k)) {
        $dirCache[$k] = if ($dir.Name -notin 'AppData', 'ProgramData' -and ($dir.Attributes -band [IO.FileAttributes]::Hidden)) { "داخل پوشه مخفی: $($dir.Name)" }
                        else { Get-HiddenDir $dir.Parent }
    }
    return $dirCache[$k]
}
function Test-Hidden($file) {
    if ($file.Attributes -band [IO.FileAttributes]'Hidden, System') { return 'خود فایل مخفی است' }
    return Get-HiddenDir $file.Directory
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

# خواندن تاریخچه حذف از همین الان و همزمان با اسکن شروع می‌شود
$usn = $null
if ($admin) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = 'cmd.exe'
    $psi.Arguments = "/c fsutil usn readjournal $env:SystemDrive csv | findstr /i /c:.jar /c:.ahk /c:.dll /c:.exe /c:.lua /c:0x00001000 /c:0x00002000"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $proc = [Diagnostics.Process]::Start($psi)
    $usn = $proc.StandardOutput.ReadToEndAsync()
}

# همه فایل‌ها، بدون محدودیت عمق و پسوند
$files = @(Get-ChildItem -LiteralPath $clients -Recurse -Force -File -ErrorAction SilentlyContinue)
Write-Host "Total files: $($files.Count)" -ForegroundColor Cyan

Write-Host 'Modrinth...'
$hash = @{}
$jars = @($files | Where-Object { $_.Extension -in '.jar', '.zip' } | ForEach-Object { $_.FullName })
if ($jars.Count) {
    $h = [FastScan]::Hashes([string[]]$jars)
    for ($n = 0; $n -lt $jars.Count; $n++) { if ($h[$n]) { $hash[$jars[$n]] = $h[$n] } }
}
$known = $null
if ($hash.Count) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $json = @{hashes=@($hash.Values); algorithm='sha1'} | ConvertTo-Json
        $known = Invoke-RestMethod -Method Post -Uri 'https://api.modrinth.com/v2/version_files' -ContentType 'application/json' -Body $json -UserAgent 'SS-Checker' -TimeoutSec 30
    } catch { Add-Row 'warn' 'Modrinth' 'بررسی Hash انجام نشد' 'اتصال برقرار نشد' }
}

Write-Host 'Scanning all files...'
$batch = 300
for ($start = 0; $start -lt $files.Count; $start += $batch) {
    Write-Progress -Activity 'Scanning' -Status "$start / $($files.Count)" -PercentComplete ($start * 100 / $files.Count)
    $part = @($files[$start..([Math]::Min($start + $batch, $files.Count) - 1)])
    $paths = [string[]]@($part | ForEach-Object { $_.FullName })
    $sizes = [long[]]@($part | ForEach-Object { $_.Length })
    # پوشه‌های خود بازی (کتابخانه، جاوا، صدا و تصویر) سبک‌تر بررسی می‌شوند
    $light = [bool[]]@($paths | ForEach-Object { -not $Deep -and $_ -match '\\(libraries|runtime|assets|processedMods|remappedJars)\\' })
    $ok = [bool[]]@($paths | ForEach-Object { [bool]($known -and $hash[$_] -and $known.PSObject.Properties[$hash[$_]]) })
    $results = [FastScan]::Scan($paths, $sizes, $light, $ok, $code)

    for ($n = 0; $n -lt $part.Count; $n++) {
        $file = $part[$n]; $r = $results[$n]; $path = $paths[$n]
        $x = $file.Extension.ToLower()
        $section = if ($path -match '\\mods\\') { 'Mods' } else { 'Files' }

        # داده پنهان پشت فایل
        for ($s = 0; $s -lt $r.Streams.Count; $s++) {
            $level = if ($r.Streams[$s] -match $cheat) { 'bad' } else { 'warn' }
            Add-Row $level 'ADS' $path "داده پنهان: $($r.Streams[$s]) ($([int]($r.Sizes[$s]/1KB)) KB)"
        }

        $how = Test-Hidden $file
        if ($file.Name -match $cheat) { Add-Row 'bad' $section $path 'اسم چیت در نام فایل' }
        elseif ($r.Hit -and $r.Hit -ne 'ERROR') { Add-Row 'bad' $section $path $r.Hit }
        elseif ($r.Magic -ceq 'MZ' -and $x -notin '.exe', '.dll', '.node', '.pyd') { Add-Row 'warn' 'Fake extension' $path 'در اصل exe یا dll است' }
        elseif ($x -eq '.ahk') { Add-Row 'warn' $section $path 'اسکریپت AutoHotkey' }
        elseif ($how) { Add-Row 'warn' 'Hidden' $path $how }
        elseif ($r.Hit -eq 'ERROR' -and $x -eq '.jar') { Add-Row 'warn' $section $path 'jar باز نشد' }
        elseif ($r.Word) { Add-Row 'warn' 'Logs' $path "کلمه '$($r.Word)' داخل متن (ممکن است فقط چت باشد)" }
        elseif ($ok[$n]) { Add-Row 'ok' $section $path 'فایل اصلی ثبت‌شده در Modrinth' }
        elseif ($section -eq 'Mods' -and $x -eq '.jar') { Add-Row 'warn' 'Mods' $path 'در Modrinth پیدا نشد (ناشناس)' }
        # فقط فایل‌های اجرایی سالم فرستاده می‌شوند، نه هزاران صدا و عکس
        elseif ($x -in '.jar', '.zip', '.exe', '.dll') { Add-Row 'ok' $section $path 'مورد مشکوکی پیدا نشد' }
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
    $usn.Result -split "`r?`n" |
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

Write-Host "Scan time: $([int]$timer.Elapsed.TotalSeconds) s" -ForegroundColor Cyan

# ---------- ساخت گزارش روی همین سیستم (چیزی به سایت فرستاده نمی‌شود) ----------
$template = @'
<!doctype html>
<html lang="fa" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>نتیجه بررسی SS</title>
<link href="https://fonts.googleapis.com/css2?family=Handjet:wght@500;700&display=swap" rel="stylesheet">
<style>
*{box-sizing:border-box;margin:0;padding:0}
body{font:500 21px/1.35 Handjet,Tahoma,monospace;color:#2b2b2b;min-height:100vh;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:20px;background:#4a3322;image-rendering:pixelated}
.panel{width:min(940px,100%);background:#c6c6c6;border:4px solid #000;box-shadow:inset 4px 4px #fff,inset -4px -4px #555,0 14px 0 #0006;padding:16px}
header{display:flex;justify-content:space-between;flex-wrap:wrap;gap:8px;margin-bottom:12px}
h1{font-size:32px}h2{font-size:28px;overflow-wrap:anywhere;margin-bottom:12px}
.main{display:grid;grid-template-columns:minmax(0,1fr);gap:14px}
.sunk{background:#8b8b8b;border:3px solid;border-color:#373737 #fff #fff #373737}
.list{height:360px;overflow:auto;padding:3px;scrollbar-color:#c6c6c6 #555}
button{font:inherit;cursor:pointer;background:#6f6f6f;color:#fff;text-shadow:2px 2px #222;border:3px solid;border-color:#aaa #333 #333 #aaa}
button:hover{background:#7b86b8}
button.on{background:#565f93;border-color:#fff}
button:focus-visible{outline:3px solid #ffff55}
.item{display:flex;align-items:center;gap:8px;width:100%;padding:8px;text-align:right}
.item .text{flex:1;min-width:0;direction:ltr;text-align:right}
.item small{display:block;font:14px/1.4 Consolas,monospace;color:#eee;text-shadow:1px 1px #222;overflow-wrap:anywhere}
.gem{width:16px;height:16px;flex:none;border:3px solid #000;background:#ff4b4b}
.warn .gem{background:#ffcf33}.ok .gem{background:#4be06a}
.info{padding:12px;color:#fff;text-shadow:2px 2px #222}
.path{direction:ltr;text-align:left;overflow-wrap:anywhere;color:#eee;margin:6px 0}
.copy{padding:6px 18px;margin-top:10px}
.tabs{display:flex;flex-wrap:wrap;gap:4px;margin-top:14px}
.tabs button{padding:10px 16px;flex:1}
@media(max-width:700px){.main{grid-template-columns:1fr}.list{height:220px}}
footer{margin-top:28px;font-size:17px;text-align:center;color:#fff;text-shadow:2px 2px #000}
[hidden]{display:none!important}
</style>
</head>
<body>
<main class="panel">
  <header><h1>نتیجه بررسی</h1><bdi>__INFO__</bdi></header>
  <div class="main">
    <div class="list sunk" id="list"></div>
    <section aria-live="polite">
      <h2 id="name" dir="auto"></h2>
      <div class="info sunk">
        <div id="why"></div><div class="path" id="path"></div>
        <button class="copy" id="copy">کپی مسیر</button>
      </div>
    </section>
  </div>
  <nav class="tabs" id="tabs"></nav>
</main>
<footer dir="ltr">Created By Larptin<br>Copyright © 2026</footer>
<script>
const order={bad:0,warn:1,ok:2};
const data=__DATA__.sort((a,b)=>order[a[0]]-order[b[0]]);
const $=id=>document.getElementById(id);
function pick(r,b){
  document.querySelectorAll('.item').forEach(x=>x.classList.toggle('on',x===b));
  $('name').textContent=r[1];$('why').textContent=r[2];$('path').textContent=r[3];
  $('copy').textContent='کپی مسیر';
}
function show(level){
  $('list').textContent='';
  data.filter(r=>!level||r[0]===level).forEach((r,i)=>{
    const b=document.createElement('button');
    b.className='item '+r[0];
    b.innerHTML='<span class="gem"></span><span class="text"><bdi></bdi><small></small></span>';
    b.querySelector('bdi').textContent=r[1];
    b.querySelector('small').textContent=r[3];
    b.onclick=()=>pick(r,b);
    $('list').append(b);
    if(!i)pick(r,b);
  });
}
[['','همه'],['bad','چیت'],['warn','مشکوک'],['ok','سالم']].forEach(([k,t],i)=>{
  const b=document.createElement('button');
  b.textContent=t+' ('+data.filter(r=>!k||r[0]===k).length+')';
  if(!i)b.className='on';
  b.onclick=()=>{[...$('tabs').children].forEach(x=>x.classList.toggle('on',x===b));['name','why','path'].forEach(x=>$(x).textContent='');show(k)};
  $('tabs').append(b);
});
$('copy').onclick=()=>navigator.clipboard.writeText($('path').textContent).then(()=>$('copy').textContent='کپی شد');
show('');

// بافت خاک که خود صفحه می‌سازد (بدون عکس خارجی)
const c=document.createElement('canvas');c.width=c.height=16;
const g=c.getContext('2d'),dirt=['#866043','#79553a','#593d29','#966c4a','#6b4a32'];
for(let x=0;x<16;x++)for(let y=0;y<16;y++){g.fillStyle=dirt[Math.random()*5|0];g.fillRect(x,y,1,1)}
document.body.style.background=`linear-gradient(#0005,#0005),url(${c.toDataURL()}) 0 0/64px`;
</script>
</body>
</html>
'@
$data = New-Object System.Collections.Generic.List[object]
foreach ($row in $rows) {
    $data.Add([string[]]@($row.Level, ($row.Item -split '\\')[-1], $row.Why, $row.Item))
}
$json = (ConvertTo-Json -InputObject $data.ToArray() -Depth 3 -Compress).Replace('<', '\u003c')
$info = [Net.WebUtility]::HtmlEncode("$env:USERNAME / $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
$report = Join-Path $env:TEMP "SS-Result-$([guid]::NewGuid().ToString('N')).html"
$html = $template.Replace('__INFO__', $info).Replace('__DATA__', $json)
[IO.File]::WriteAllText($report, $html, (New-Object Text.UTF8Encoding $true))
Start-Process $report

Write-Host "Report: $report" -ForegroundColor Cyan
do {
    $answer = Read-Host 'Delete the report completely from this PC? (Y/N)'
} while ($answer -notin 'y', 'yes', 'n', 'no', 'اره', 'آره', 'نه')
if ($answer -in 'y', 'yes', 'اره', 'آره') {
    Remove-Item -LiteralPath $report -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $report) { Write-Host "Could not delete: $report" -ForegroundColor Red }
    else { Write-Host 'Report deleted. Close the browser tab too.' -ForegroundColor Green }
} else {
    Write-Host "Report kept: $report" -ForegroundColor Yellow
}
Read-Host 'Enter = exit'
