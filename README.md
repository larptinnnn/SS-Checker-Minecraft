# SS-Checker Minecraft

A simple PowerShell tool for Minecraft screenshare (SS) checks. It scans the client and builds an HTML report.

<div dir="rtl">

ابزاری ساده با PowerShell برای چک کردن (SS) ماینکرفت. کلاینت را اسکن می‌کند و یک گزارش HTML می‌سازد.

</div>

## Run / اجرا

PowerShell → **Run as administrator**

```powershell
$u = 'https://raw.githubusercontent.com/larptinnnn/SS-Checker-Minecraft/main/SS-Checker.ps1'
(irm $u).TrimStart([char]0xFEFF) | iex
```

Press Enter to find the client folder automatically, or paste its path.

<div dir="rtl">

برای پیدا شدن خودکار پوشه کلاینت Enter بزنید، یا مسیر آن را وارد کنید.

</div>

## Features

- Checks file names and `.jar` contents for known cheats
- Verifies mods with Modrinth
- Finds hidden files, hidden data (ADS) and fake extensions
- Checks the running game (javaagent and loaded DLLs)
- Checks the Recycle Bin, and deleted or renamed files (needs admin)

<div dir="rtl">

## امکانات

- بررسی اسم فایل‌ها و محتوای `.jar` برای چیت‌های شناخته‌شده
- تأیید مادها با Modrinth
- پیدا کردن فایل‌های مخفی، داده پنهان (ADS) و پسوند قلابی
- بررسی بازی در حال اجرا (javaagent و DLLهای لودشده)
- بررسی سطل زباله و فایل‌های پاک‌شده یا تغییرنام‌داده‌شده (نیاز به ادمین)

</div>

## Report / گزارش

The report is saved to the Desktop as `SS-Report.html` (in Persian).

<div dir="rtl">

گزارش با نام `SS-Report.html` روی دسکتاپ ذخیره می‌شود.

</div>

## Notes

- It does not delete or change your files.
- Only file hashes (SHA1) of `.jar` and `.zip` files are sent to Modrinth.
- A flagged item is not proof of cheating. Always check it yourself.

<div dir="rtl">

## نکته‌ها

- هیچ فایلی را پاک یا تغییر نمی‌دهد.
- فقط Hash (SHA1) فایل‌های `.jar` و `.zip` برای Modrinth فرستاده می‌شود.
- علامت خوردن یک مورد دلیل قطعی چیت نیست؛ خودتان هم بررسی کنید.

</div>
