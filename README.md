# SS-Checker-Minecraft

[فارسی](#فارسی) | [English](#english)

## Run / اجرا

PowerShell → **Run as administrator**

```powershell
$u = 'https://raw.githubusercontent.com/larptinnnn/SS-Checker-Minecraft/main/SS-Checker.ps1'
(irm $u).TrimStart([char]0xFEFF) | iex
```

## فارسی

ابزار بررسی چیت ماینکرفت برای استف سرور. اسکریپت فقط فایل‌ها را می‌خواند و گزارشی روی دسکتاپ می‌سازد. ماینکرفت را نبندید.

**بررسی می‌کند:**
- مادها و محتوای فایل‌های jar
- فایل‌های مشکوک در Downloads، Desktop، Documents، Temp و AppData
- javaagent و DLLهای لودشده در بازی
- سطل زباله و فایل‌های حذف‌شده یا تغییر نام‌داده‌شده

**رنگ‌ها:** 🔴 چیت | 🟡 مشکوک | 🟢 اوکی

**توجه:** نتیجه مدرک قطعی نیست. فقط با اجازه بازیکن اجرا کنید و گزارش را منتشر نکنید.

## English

A Minecraft cheat checking tool for server staff. The script only reads files and creates a report on the Desktop. Keep
