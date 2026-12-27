# SS-Checker-Minecraft

[فارسی](#فارسی) | [English](#english)

## Run / اجرا

PowerShell → **Run as administrator**

```powershell
$u = 'https://raw.githubusercontent.com/larptinnnn/SS-Checker-Minecraft/main/SS-Checker.ps1'
(irm $u).TrimStart([char]0xFEFF) | iex
```

## فارسی

ابزار بررسی چیت ماینکرفت برای استف سرور. اسکریپت فقط می‌خواند و چیزی را پاک یا تغییر نمی‌دهد و گزارشی روی سیستم ذخیره نمی‌کند.

### مراحل

1. دستور بالا را اجرا کنید.
2. برای موافقت با ارسال اطلاعات `YES` بنویسید.
3. مسیر کلاینت را وارد کنید یا فقط Enter بزنید.
4. آدرس `Result` را که در آخر نمایش داده می‌شود به استف بدهید.

### چه چیزهایی بررسی می‌شود

- همه فایل‌های پوشه کلاینت ماینکرفت
- بازی در حال اجرا (Java)
- سطل زباله
- فایل‌های پاک‌شده یا تغییرنام‌داده‌شده (فقط با دسترسی ادمین)

### حریم خصوصی

اسم و مسیر کامل فایل‌ها (شامل نام کاربری ویندوز) به سایت SS ارسال و **۲۴ ساعت** نگه داشته می‌شود. دیدن نتیجه کد می‌خواهد. برای تطبیق مادها، Hash فایل‌های jar و zip به Modrinth فرستاده می‌شود.

مورد «مشکوک» به معنی چیت بودن نیست و باید دستی بررسی شود.

## English

A Minecraft cheat checking tool for server staff. The script only reads; it does not delete or change anything, and it saves no report on your PC.

### Steps

1. Run the command above.
2. Type `YES` to agree to the upload.
3. Enter your client folder path, or press Enter for auto-detect.
4. Give the `Result` link shown at the end to the staff member.

### What is checked

- Every file in your Minecraft client folders
- The running game (Java)
- Recycle Bin
- Deleted or renamed files (administrator only)

### Privacy

File names and full paths (including your Windows user name) are uploaded to the SS website and kept for **24 hours**. Viewing a result requires a code. Hashes of jar and zip files are sent to Modrinth to identify known mods.

A “suspicious” entry does not mean cheating; check it manually.

---

Created by Larptin · Copyright © 2026
