param([string]$Mode = 'install')
# ติดตั้ง / ถอนการติดตั้ง "ระบบยา รพ.สวี" จากเว็บ (ต่อผู้ใช้ ไม่ต้องใช้สิทธิ์ admin)
#   ติดตั้ง : Win+R แล้ววางคำสั่งจากหน้า https://sawee-hosp.github.io/sawee-mr/floatapp/install/
#   ถอน    : Settings > Apps > "ระบบยา รพ.สวี" > Uninstall  หรือ  คลิกขวาไอคอนใน Start > Uninstall
$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
$BASE_URL = 'https://sawee-hosp.github.io/sawee-mr/floatapp/install/app/'
$FILES    = @('appt.ps1', 'start.vbs', 'appt.ico')
$APP_NAME = 'ระบบยา รพ.สวี'
$OLD_NAME = 'ตารางนัด รพ.สวี'
$DEST     = Join-Path $env:LOCALAPPDATA 'SaweeAppt'
$UKEY     = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SaweeRx'
$desktop  = [Environment]::GetFolderPath('Desktop')
$startupDir = [Environment]::GetFolderPath('Startup')
$programs = [Environment]::GetFolderPath('Programs')
$links    = @((Join-Path $desktop "$APP_NAME.lnk"), (Join-Path $programs "$APP_NAME.lnk"), (Join-Path $startupDir "$APP_NAME.lnk"))
$oldLinks = @((Join-Path $desktop "$OLD_NAME.lnk"), (Join-Path $programs "$OLD_NAME.lnk"), (Join-Path $startupDir "$OLD_NAME.lnk"))

function Stop-App {
  $f = Join-Path $DEST 'hwnd.txt'
  if (Test-Path $f) {
    Add-Type -Namespace SwSetup -Name U -MemberDefinition '[DllImport("user32.dll")] public static extern bool PostMessage(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);'
    try { [void][SwSetup.U]::PostMessage([IntPtr][long]([IO.File]::ReadAllText($f).Trim()), 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) } catch {}
    Start-Sleep -Seconds 2
  }
  $prof = (Join-Path $DEST 'profile').ToLower()
  Get-WmiObject Win32_Process -Filter "Name='chrome.exe' OR Name='msedge.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine.ToLower().Contains($prof) } | ForEach-Object { try { [void]$_.Terminate() } catch {} }
  Start-Sleep -Milliseconds 800
}
function New-Link($path) {
  $sh = New-Object -ComObject WScript.Shell
  $l = $sh.CreateShortcut($path)
  $l.TargetPath = "$env:WINDIR\System32\wscript.exe"
  $l.Arguments = '"' + (Join-Path $DEST 'start.vbs') + '"'
  $l.WorkingDirectory = $DEST
  $l.IconLocation = (Join-Path $DEST 'appt.ico') + ',0'
  $l.Description = $APP_NAME
  $l.Save()
}

if ($Mode -eq 'uninstall') {
  Stop-App
  foreach ($p in ($links + $oldLinks)) { Remove-Item $p -ErrorAction SilentlyContinue }
  Remove-Item $UKEY -Recurse -Force -ErrorAction SilentlyContinue
  Remove-Item 'HKCU:\Software\Policies\Google\Chrome\OverrideSecurityRestrictionsOnInsecureOrigin' -Recurse -Force -ErrorAction SilentlyContinue
  # ลบโฟลเดอร์หลังสคริปต์นี้ปิดแล้ว (สคริปต์อยู่ในโฟลเดอร์เดียวกัน)
  Start-Process cmd.exe -WindowStyle Hidden -ArgumentList ('/c timeout /t 2 >nul & rmdir /s /q "' + $DEST + '"')
  Write-Host "ถอนการติดตั้ง $APP_NAME เรียบร้อย"
  Start-Sleep -Seconds 2
  exit
}

Write-Host "กำลังติดตั้ง $APP_NAME ..."
Stop-App
foreach ($p in $oldLinks) { Remove-Item $p -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force -Path $DEST | Out-Null
$wc = New-Object Net.WebClient
foreach ($f in $FILES) { $wc.DownloadFile($BASE_URL + $f + '?t=' + [DateTime]::Now.Ticks, (Join-Path $DEST $f)) }
# เก็บตัวติดตั้งไว้ในเครื่อง ใช้เป็นตัวถอน (เรียกจาก Settings > Apps)
$me = $MyInvocation.MyCommand.Path
if ($me -and (Test-Path $me)) { Copy-Item $me (Join-Path $DEST 'setup.ps1') -Force }
else { $wc.DownloadFile('https://sawee-hosp.github.io/sawee-mr/floatapp/install/setup.ps1', (Join-Path $DEST 'setup.ps1')) }
foreach ($p in $links) { New-Link $p }    # Desktop + Start menu + เปิดเองเมื่อเปิดเครื่อง
# ลงทะเบียนใน Settings > Apps → ถอนได้ด้วยคลิกขวา / Uninstall
New-Item -Path $UKEY -Force | Out-Null
$un = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $DEST 'setup.ps1') + '" uninstall'
Set-ItemProperty $UKEY DisplayName $APP_NAME
Set-ItemProperty $UKEY DisplayIcon (Join-Path $DEST 'appt.ico')
Set-ItemProperty $UKEY Publisher 'ห้องยา รพ.สวี'
Set-ItemProperty $UKEY DisplayVersion '2.0'
Set-ItemProperty $UKEY UninstallString $un
Set-ItemProperty $UKEY QuietUninstallString $un
Set-ItemProperty $UKEY InstallLocation $DEST
Set-ItemProperty $UKEY NoModify 1 -Type DWord
Set-ItemProperty $UKEY NoRepair 1 -Type DWord
Write-Host "ติดตั้ง $APP_NAME เรียบร้อย — มีไอคอนบน Desktop แล้ว"
Start-Process "$env:WINDIR\System32\wscript.exe" -ArgumentList ('"' + (Join-Path $DEST 'start.vbs') + '"')
