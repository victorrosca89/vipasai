@echo off
setlocal EnableExtensions
title ViPasAI

rem ================================================================
rem  ViPasAI - PDF -> cod Pascal sau C, direct din CMD (fara Python)
rem
rem  Folosire:
rem     vipasai "C:\cale\caiet.pdf"                 (te intreaba restul)
rem     vipasai "C:\cale\caiet.pdf" pascal 3        (exercitiul 3, Pascal)
rem     vipasai "C:\cale\caiet.pdf" c 3             (exercitiul 3, C)
rem  Poti trage PDF-ul peste fisierul vipasai.cmd sau da dublu-click.
rem  Necesita Windows 10/11: curl.exe si PowerShell vin cu Windows.
rem  Alt server:  set VIPASAI_SERVER=https://alt-server   (inainte de rulare)
rem ================================================================

set "SERVER=https://victorrosca89-semip2p.hf.space"
rem Token public de acces.
set "VP_TOKEN=VIPASAI-pub-7Kq92mXvR4tLw3Zd"
if defined VIPASAI_SERVER set "SERVER=%VIPASAI_SERVER%"

set "EC=0"
set "DBL="
set "T="
echo %cmdcmdline% | find /i " /c " >nul && set "DBL=1"

set "OLDCP="
for /f "tokens=2 delims=:" %%c in ('chcp') do set "OLDCP=%%c"
chcp 65001 >nul

where curl.exe >nul 2>nul
if errorlevel 1 goto :nocurl
where powershell.exe >nul 2>nul
if errorlevel 1 goto :nops

set "PDF="
set "LG="
set "NUM="
set "DONE="
rem Calea poate avea spatii, chiar si fara ghilimele: lipim bucatile pana la .pdf
for %%a in (%*) do call :tok "%%~a"

if defined LG call :normlg
if defined LG if not defined EXT goto :badlg

if defined PDF goto :havepdf
echo.
set /p "PDF=Calea catre PDF (poti trage fisierul aici): "
if not defined PDF goto :end
:havepdf
set "PDF=%PDF:"=%"
if not exist "%PDF%" goto :nofile

set "T=%TEMP%\vipasai_%RANDOM%%RANDOM%"
set "VP_UP=%T%_up.json"
set "VP_REQ=%T%_req.json"
set "VP_GEN=%T%_gen.json"
set "VP_CODEF=%T%_code.txt"

rem ---------------- 1/3: upload + detectare exercitii ----------------
echo.
echo [1/3] Incarc "%PDF%" si extrag exercitiile...
echo       (prima cerere dureaza pana la ~1 minut daca serverul era adormit)
set "CODE="
curl.exe -sS --retry 4 --retry-delay 8 --connect-timeout 30 --max-time 300 -H "X-ViPasAI-Token: %VP_TOKEN%" -F "file=@%PDF%;type=application/pdf" -o "%VP_UP%" -w "%%{http_code}" "%SERVER%/api/vipasai/upload" >"%VP_CODEF%"
if errorlevel 1 goto :neterr
set /p CODE=<"%VP_CODEF%"
if not "%CODE%"=="200" goto :uperr

set "UPID="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "(Get-Content -Raw -Encoding UTF8 $env:VP_UP | ConvertFrom-Json).upload_id"`) do set "UPID=%%i"
if not defined UPID goto :badresp

powershell -NoProfile -Command "[Console]::OutputEncoding=[Text.Encoding]::UTF8; $j=Get-Content -Raw -Encoding UTF8 $env:VP_UP | ConvertFrom-Json; $o=''; if($j.ocr_used){$o=' (OCR aplicat)'}; Write-Host ''; Write-Host ($j.filename+' - '+$j.pages+' pagini, '+@($j.exercises).Count+' exercitii'+$o); Write-Host ''; foreach($e in $j.exercises){$t=([string]$e.title).Trim(); if($t.Length -gt 70){$t=$t.Substring(0,70)}; Write-Host ('  '+$e.number+'. '+$t)}"

rem ---------------- 2/3: alegere exercitiu + limbaj ----------------
echo.
echo [2/3] Alege exercitiul si limbajul.
set "EXCOUNT="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "@((Get-Content -Raw -Encoding UTF8 $env:VP_UP | ConvertFrom-Json).exercises).Count"`) do set "EXCOUNT=%%i"
if not "%EXCOUNT%"=="1" goto :askex
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "(Get-Content -Raw -Encoding UTF8 $env:VP_UP | ConvertFrom-Json).exercises[0].number"`) do set "NUM=%%i"
echo Un singur exercitiu detectat: il aleg automat.
goto :havenum
:askex
if defined NUM goto :havenum
set /p "NUM=Numarul exercitiului: "
:havenum
if not defined NUM goto :badnum
set "BAD="
for /f "delims=0123456789" %%a in ("%NUM%") do set "BAD=1"
if defined BAD goto :badnum

if defined LG goto :havelg
set /p "LG=Limbaj - pascal sau c (Enter = pascal): "
if not defined LG set "LG=pascal"
call :normlg
if not defined EXT goto :badlg
:havelg

set "VP_NUM=%NUM%"
set "EXID="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "$n=[int]$env:VP_NUM; $e=(Get-Content -Raw -Encoding UTF8 $env:VP_UP | ConvertFrom-Json).exercises | Where-Object { $_.number -eq $n } | Select-Object -First 1; if($e){$e.id}"`) do set "EXID=%%i"
if not defined EXID goto :noex

for %%F in ("%PDF%") do set "VP_OUT=%%~dpnF_ex%NUM%.%EXT%"

rem ---------------- 3/3: generare cod ----------------
echo.
echo [3/3] Generez codul (%LG%) pentru exercitiul %NUM%... (10-40 secunde)
>"%VP_REQ%" echo {"upload_id":"%UPID%","exercise_id":"%EXID%","language":"%LG%"}
set "CODE="
curl.exe -sS --connect-timeout 30 --max-time 300 -H "Content-Type: application/json" -H "X-ViPasAI-Token: %VP_TOKEN%" --data-binary "@%VP_REQ%" -o "%VP_GEN%" -w "%%{http_code}" "%SERVER%/api/vipasai/generate" >"%VP_CODEF%"
if errorlevel 1 goto :neterr
set /p CODE=<"%VP_CODEF%"
if not "%CODE%"=="200" goto :generr

powershell -NoProfile -Command "$j=Get-Content -Raw -Encoding UTF8 $env:VP_GEN | ConvertFrom-Json; $c=[string]$j.code -replace '\r?\n',[Environment]::NewLine; [IO.File]::WriteAllText($env:VP_OUT,$c,(New-Object Text.UTF8Encoding($false)))"
if not exist "%VP_OUT%" goto :writeerr

echo.
echo ------------------------ COD (%LG%) ------------------------
type "%VP_OUT%"
echo.
echo ----------------------------------------------------------
echo Salvat in: %VP_OUT%
goto :end

rem ---------------- subrutine si erori ----------------
:tok
if defined DONE goto :tokopt
if defined PDF goto :tokcat
set "PDF=%~1"
goto :tokchk
:tokcat
set "PDF=%PDF% %~1"
:tokchk
if /i "%PDF:~-4%"==".pdf" set "DONE=1"
exit /b 0
:tokopt
if defined LG goto :tokopt2
set "LG=%~1"
exit /b 0
:tokopt2
if not defined NUM set "NUM=%~1"
exit /b 0

:normlg
set "EXT="
if /i "%LG%"=="p" set "LG=pascal"
if /i "%LG%"=="pascal" set "LG=pascal" & set "EXT=pas"
if /i "%LG%"=="c" set "LG=c" & set "EXT=c"
exit /b 0

:uperr
set "VP_ERR=%VP_UP%"
goto :apierr
:generr
set "VP_ERR=%VP_GEN%"
goto :apierr
:apierr
if "%CODE%"=="503" goto :err503
echo.
echo EROARE de la server (HTTP %CODE%):
powershell -NoProfile -Command "[Console]::OutputEncoding=[Text.Encoding]::UTF8; $t=Get-Content -Raw -Encoding UTF8 $env:VP_ERR; $d=$null; try{$d=($t | ConvertFrom-Json).detail}catch{}; if(-not $d){$d=$t}; $d=([string]$d).Trim(); if($d.Length -gt 400){$d=$d.Substring(0,400)}; Write-Host $d"
set "EC=1"
goto :end

:err503
echo.
echo Serverul nu este pregatit momentan (cod 503). Incearca din nou peste cateva secunde.
set "EC=1"
goto :end

:neterr
echo.
echo Nu ma pot conecta la %SERVER%
echo Verifica internetul. Daca serverul era oprit, incearca din nou peste un minut.
set "EC=1"
goto :end

:badresp
echo.
echo Raspuns neasteptat de la server (nu am gasit upload_id).
set "EC=1"
goto :end

:badnum
echo.
echo Numarul exercitiului trebuie sa fie un numar, ex: 3
set "EC=1"
goto :end

:badlg
echo.
echo Limbajul trebuie sa fie "pascal" sau "c".
set "EC=1"
goto :end

:noex
echo.
echo Exercitiul %NUM% nu exista in lista de mai sus.
set "EC=1"
goto :end

:nofile
echo.
echo Nu gasesc fisierul: %PDF%
set "EC=1"
goto :end

:writeerr
echo.
echo Nu am putut salva fisierul: %VP_OUT%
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
if defined T del "%T%_up.json" "%T%_req.json" "%T%_gen.json" "%T%_code.txt" >nul 2>nul
if defined OLDCP chcp %OLDCP% >nul
if defined DBL pause
exit /b %EC%
