# SS-Checker-Minecraft

[فارسی](#فارسی) | [English](#english)

## Run / اجرا

PowerShell → **Run as administrator**

```powershell
$u = 'https://raw.githubusercontent.com/larptinnnn/SS-Checker-Minecraft/main/SS-Checker.ps1'
(irm $u).TrimStart([char]0xFEFF) | iex
```

A Minecraft cheat checking tool for server staff. The script only reads files and creates a report on the Desktop. Keep
