@echo off
setlocal EnableExtensions
title ViPasAI - instalare

rem ================================================================
rem  Instaleaza ViPasAI dintr-un link GitHub.
rem
rem  Folosire:
rem     install.cmd https://github.com/USER/REPO
rem        (ia vipasai.cmd din radacina repo-ului, ramura main)
rem     install.cmd https://github.com/USER/REPO/blob/main/vipasai.cmd
rem     install.cmd https://raw.githubusercontent.com/USER/REPO/main/vipasai.cmd
rem
rem  Pune vipasai.cmd in %LOCALAPPDATA%\ViPasAI si il adauga in PATH,
rem  ca sa scrii oriunde in CMD:   vipasai "C:\cale\caiet.pdf"
rem ================================================================

set "EC=0"
set "LINK=%~1"
if defined LINK goto :havelink
echo.
set /p "LINK=Link GitHub (repo sau fisierul vipasai.cmd): "
if not defined LINK goto :nolink
:havelink

where curl.exe >nul 2>nul
if errorlevel 1 goto :nocurl
where powershell.exe >nul 2>nul
if errorlevel 1 goto :nops

set "VP_LINK=%LINK%"
set "VP_DEST=%LOCALAPPDATA%\ViPasAI"
set "RAW="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "$u=([string]$env:VP_LINK).Trim().TrimEnd('/'); if($u -match '^https://github\.com/([^/]+)/([^/]+)/blob/(.+)$'){ 'https://raw.githubusercontent.com/'+$matches[1]+'/'+$matches[2]+'/'+$matches[3] } elseif($u -match '^https://github\.com/([^/]+)/([^/]+?)(\.git)?$'){ 'https://raw.githubusercontent.com/'+$matches[1]+'/'+$matches[2]+'/main/vipasai.cmd' } else { $u }"`) do set "RAW=%%i"
if not defined RAW goto :nolink

if not exist "%VP_DEST%" mkdir "%VP_DEST%"

echo.
echo Descarc: %RAW%
curl.exe -fsSL --connect-timeout 30 "%RAW%" -o "%VP_DEST%\vipasai.cmd"
if errorlevel 1 goto :dlerr
findstr /c:"ViPasAI" "%VP_DEST%\vipasai.cmd" >nul
if errorlevel 1 goto :dlerr

powershell -NoProfile -Command "$d=$env:VP_DEST.TrimEnd('\'); $k=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment',$true); $p=[string]$k.GetValue('Path','',[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames); $has=@($p.Split(';') | Where-Object { $_.TrimEnd('\') -ieq $d }).Count -gt 0; if(-not $has){ $n=$p.TrimEnd(';'); if($n){$n=$n+';'}; $k.SetValue('Path',$n+$d,[Microsoft.Win32.RegistryValueKind]::ExpandString); Write-Host 'Adaugat in PATH.' } else { Write-Host 'Era deja in PATH.' }; $k.Close()"
if errorlevel 1 goto :patherr

rem setx trimite notificarea de schimbare a mediului, ca ferestrele CMD noi sa vada PATH-ul
setx VIPASAI_INSTALLED 1 >nul

echo.
echo Gata. Instalat in: %VP_DEST%
echo Deschide o fereastra CMD NOUA si scrie:
echo     vipasai "C:\cale\caiet.pdf"
goto :end

:nolink
echo.
echo Nu am primit un link valid. Exemplu: install.cmd https://github.com/USER/REPO
set "EC=1"
goto :end
:dlerr
echo.
echo Descarcarea a esuat sau fisierul nu e vipasai.cmd. Verifica linkul de mai sus.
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
