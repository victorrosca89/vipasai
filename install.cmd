@echo off
setlocal EnableExtensions
title ViPasAI - instalare

rem ================================================================
rem  Instaleaza ViPasAI. Nu cere nimic: linkul GitHub e deja scris.
rem  Pune vipasai.cmd in %LOCALAPPDATA%\ViPasAI si il adauga in PATH,
rem  ca sa scrii oriunde in CMD:   vipasai C:\cale\caiet.pdf
rem ================================================================

set "EC=0"
set "RAW=https://raw.githubusercontent.com/victorrosca89/vipasai/main/vipasai.cmd"
set "VP_DEST=%LOCALAPPDATA%\ViPasAI"

where curl.exe >nul 2>nul
if errorlevel 1 goto :nocurl
where powershell.exe >nul 2>nul
if errorlevel 1 goto :nops

if not exist "%VP_DEST%" mkdir "%VP_DEST%"

echo.
echo Instalez ViPasAI...
curl.exe -fsSL --connect-timeout 30 "%RAW%" -o "%VP_DEST%\vipasai.cmd"
if errorlevel 1 goto :dlerr
findstr /c:"ViPasAI" "%VP_DEST%\vipasai.cmd" >nul
if errorlevel 1 goto :dlerr

powershell -NoProfile -Command "$d=$env:VP_DEST.TrimEnd('\'); $k=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment',$true); $p=[string]$k.GetValue('Path','',[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames); $has=@($p.Split(';') | Where-Object { $_.TrimEnd('\') -ieq $d }).Count -gt 0; if(-not $has){ $n=$p.TrimEnd(';'); if($n){$n=$n+';'}; $k.SetValue('Path',$n+$d,[Microsoft.Win32.RegistryValueKind]::ExpandString) }; $k.Close()"
if errorlevel 1 goto :patherr

rem setx trimite notificarea de schimbare a mediului, ca ferestrele CMD noi sa vada PATH-ul
setx VIPASAI_INSTALLED 1 >nul

echo.
echo Gata! ViPasAI este instalat.
echo Deschide o fereastra CMD NOUA si scrie:
echo     vipasai C:\cale\caiet.pdf
goto :end

:dlerr
echo.
echo Descarcarea a esuat. Verifica internetul si incearca din nou.
set "EC=1"
goto :end
:patherr
echo.
echo Fisierul e instalat in %VP_DEST%, dar nu am putut modifica PATH-ul.
echo Il poti rula direct:  "%VP_DEST%\vipasai.cmd" "C:\cale\caiet.pdf"
set "EC=1"
goto :end
:nocurl
echo curl.exe lipseste. Ai nevoie de Windows 10 (1803+) sau Windows 11.
set "EC=1"
goto :end
:nops
echo PowerShell lipseste (vine cu Windows 10/11).
set "EC=1"
goto :end

:end
exit /b %EC%
