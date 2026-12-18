@echo off
setlocal EnableExtensions
title ViPasAI
rem ================================================================
rem  ViPasAI - PDF -> cod Pascal sau C, direct din CMD.
rem  Folosire:   vipasai C:\cale\caiet.pdf [pascal|c] [numar] [nocopy]
rem  Ajutor:     vipasai help
rem  Necesita Windows 10/11 (curl/PowerShell vin cu Windows).
rem  Alt server: set VIPASAI_SERVER=https://alt-server
rem  Fara culori/animatii: set VIPASAI_PLAIN=1
rem ================================================================
set "VP_SELF=%~f0"
set "VP_ARGS=%*"
set "VP_DBL="
echo %cmdcmdline% | find /i " /c " >nul && set "VP_DBL=1"
where powershell.exe >nul 2>nul
if errorlevel 1 goto :nops
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:VP_SELF); $m='#'+'PS-BEGIN'; $i=$s.IndexOf($m); if($i -lt 0){exit 9}; & ([scriptblock]::Create($s.Substring($i)))"
exit /b %errorlevel%
:nops
echo PowerShell lipseste (vine cu Windows 10/11).
if defined VP_DBL pause
exit /b 1
#PS-BEGIN
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
try { Add-Type -AssemblyName System.Net.Http } catch {}

$script:ec = 0
$ESC = [string][char]27
$Server = 'https://victorrosca89-semip2p.hf.space'
if ($env:VIPASAI_SERVER) { $Server = ([string]$env:VIPASAI_SERVER).TrimEnd('/') }
$Token = 'VIPASAI-pub-7Kq92mXvR4tLw3Zd'
$MaxBytes = 25MB

# ---------------------------------------------------------------- argumente
$raw = ([string]$env:VP_ARGS).Trim()
$pdf = ''; $rest = ''; $wantHelp = $false
if ($raw -match '^(-h|--help|-\?|/\?|help)$') { $wantHelp = $true }
elseif ($raw -match '^"([^"]+)"\s*(.*)$') { $pdf = $Matches[1]; $rest = $Matches[2] }
elseif ($raw -match '^(.+?\.pdf)(?:\s+(.*))?$') { $pdf = $Matches[1]; $rest = [string]$Matches[2] }
elseif ($raw) { $pdf = $raw }
$argLang = ''; $argNum = 0; $argCopy = $true; $argPlain = $false; $badArg = ''
foreach ($t in ($rest -split '\s+')) {
  if (-not $t) { continue }
  $l = $t.ToLower().TrimStart('-')
  if ($l -match '^(pascal|pas|p)$') { $argLang = 'pascal' }
  elseif ($l -eq 'c') { $argLang = 'c' }
  elseif ($l -match '^\d{1,3}$') { $argNum = [int]$l }
  elseif ($l -match '^(copy|copiaza)$') { $argCopy = $true }
  elseif ($l -match '^(nocopy|fara-?copy)$') { $argCopy = $false }
  elseif ($l -eq 'plain') { $argPlain = $true }
  elseif (-not $badArg) { $badArg = $t }
}

# ---------------------------------------------------------------- terminal
$interactive = $true
try { if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { $interactive = $false } } catch { $interactive = $false }
$ansi = $false
if ($env:VIPASAI_ANSI) { $ansi = $true }
elseif ($interactive -and -not $env:VIPASAI_PLAIN -and -not $env:NO_COLOR -and -not $argPlain) {
  if ($env:WT_SESSION) { $ansi = $true }
  else {
    try {
      Add-Type -Namespace VP -Name Con -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n);
[DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m);
[DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);
'@
      $hnd = [VP.Con]::GetStdHandle(-11); $m = [uint32]0
      if ([VP.Con]::GetConsoleMode($hnd, [ref]$m)) { if ([VP.Con]::SetConsoleMode($hnd, [uint32]($m -bor 4))) { $ansi = $true } }
    } catch {}
  }
}
$W = 80; $H = 30
try { $W = [Console]::WindowWidth; $H = [Console]::WindowHeight } catch {}
if ($W -lt 24) { $W = 80 }; if ($H -lt 12) { $H = 30 }
$PW = [Math]::Min(62, $W - 2)

if ($ansi) {
  $BASE = $ESC + '[0;40;97m'; $DIM = $ESC + '[38;5;245m'; $WHITE = $ESC + '[97m'
  $BOLD = $ESC + '[1;97m'; $INV = $ESC + '[107;30m'; $RST = $ESC + '[0m'; $EOL = $ESC + '[K'
} else { $BASE = ''; $DIM = ''; $WHITE = ''; $BOLD = ''; $INV = ''; $RST = ''; $EOL = '' }

function Gray([int]$n) { if ($ansi) { return $ESC + '[38;5;' + $n + 'm' }; return '' }
function Pause-Ms([int]$ms) { if ($interactive -and $ms -gt 0) { Start-Sleep -Milliseconds $ms } }

# ---------------------------------------------------------------- text
function To-Ascii([string]$s) {
  if (-not $s) { return '' }
  $map = @{ 0x103='a'; 0xE2='a'; 0xEE='i'; 0x219='s'; 0x15F='s'; 0x21B='t'; 0x163='t'; 0x102='A'; 0xC2='A'; 0xCE='I'; 0x218='S'; 0x15E='S'; 0x21A='T'; 0x162='T'
            0x201E='"'; 0x201C='"'; 0x201D='"'; 0x2018="'"; 0x2019="'"; 0x2013='-'; 0x2014='-'; 0x2026='...'; 0xA0=' '; 0x9='    ' }
  $sb = New-Object System.Text.StringBuilder
  foreach ($c in $s.ToCharArray()) {
    $i = [int]$c
    if ($i -lt 128) { [void]$sb.Append($c) }
    elseif ($map.ContainsKey($i)) { [void]$sb.Append($map[$i]) }
    else {
      $d = ''
      try { $d = ([string]$c).Normalize([Text.NormalizationForm]::FormD) } catch { $d = '' }
      $ok = $false
      foreach ($x in $d.ToCharArray()) { if ([int]$x -lt 128) { [void]$sb.Append($x); $ok = $true; break } }
      if (-not $ok) { [void]$sb.Append('?') }
    }
  }
  return $sb.ToString().Replace("`t", '    ')
}
function Fit([string]$s, [int]$n) { if ($n -lt 2) { $n = 2 }; if ($s.Length -gt $n) { return $s.Substring(0, $n - 1) + '~' }; return $s }
function Say([string]$text = '', [string]$style = '') {
  if ($ansi) { [Console]::Write($BASE + $style + $text + $BASE + $EOL + $RST + "`n") }
  else { [Console]::WriteLine($text) }
}
function Fail([string]$msg, [string]$hint = '') {
  Say
  Say ('[!!] ' + $msg) $BOLD
  if ($hint) { Say ('     ' + $hint) $DIM }
  $script:ec = 1
  throw 'VPEXIT'
}
function Note([string]$text) { Say ('  ' + $DIM + 'L ' + $WHITE + '[..] ' + $DIM + $text) }
function Step([string]$title) { Say ('* ' + $title) $BOLD }
function Res([string]$text, [bool]$ok = $true) {
  $tag = '[ok]'; if (-not $ok) { $tag = '[!!]' }
  Say ('  ' + $DIM + 'L ' + $BOLD + $tag + ' ' + $WHITE + $text)
}
function Shimmer([string]$text, [int]$f) {
  $n = $text.Length
  $p = ([int][Math]::Floor($f / 2)) % ($n + 8) - 3
  $sb = ''
  for ($i = 0; $i -lt $n; $i++) {
    $d = [Math]::Abs($i - $p)
    if ($d -lt 1) { $c = $BOLD } elseif ($d -lt 3) { $c = $WHITE } else { $c = (Gray 243) }
    $sb += $c + [string]$text[$i]
  }
  return $sb
}
function Ask([string]$label) {
  Say $label $DIM
  [Console]::Write($BASE + $BOLD + '> ' + $WHITE + $EOL)
  $s = [Console]::ReadLine()
  [Console]::Write($RST)
  if ($null -eq $s) { Fail 'Nu pot citi de la tastatura.' 'Da argumentele in linia de comanda: vipasai fisier.pdf pascal' }
  return $s.Trim()
}

# ---------------------------------------------------------------- UI
function Show-Banner {
  $logo = @(
    '__     ___ ____              _    ___',
    '\ \   / (_)  _ \ __ _ ___   / \  |_ _|',
    ' \ \ / /| | |_) / _` / __| / _ \  | |',
    '  \ V / | |  __/ (_| \__ \/ ___ \ | |',
    '   \_/  |_|_|   \__,_|___/_/   \_\___|'
  )
  Say
  if ($W -ge 44) {
    $shade = 240, 243, 247, 251, 255
    for ($i = 0; $i -lt $logo.Count; $i++) { Say ('  ' + (Gray $shade[$i]) + $logo[$i]); Pause-Ms 45 }
  } else { Say '  ViPasAI' $BOLD }
  Say
  Say ('  ' + $INV + ' ViPasAI ' + $BASE + $DIM + '  PDF -> Pascal / C   ' + $WHITE + 'v1.0')
  Say
}
function Box([string[]]$lines) {
  $inner = $PW - 4
  Say ('  ' + $DIM + '+' + ('-' * ($PW - 2)) + '+')
  $first = $true
  foreach ($l in $lines) {
    $t = (Fit (To-Ascii $l) $inner).PadRight($inner)
    $col = $WHITE; if ($first) { $col = $BOLD; $first = $false }
    Say ('  ' + $DIM + '| ' + $col + $t + $DIM + ' |')
  }
  Say ('  ' + $DIM + '+' + ('-' * ($PW - 2)) + '+')
}
function Show-Help {
  Box @('* ViPasAI - ajutor', '', 'vipasai <fisier.pdf> [pascal|c] [numar] [nocopy]', '',
        'vipasai C:\cale\caiet.pdf', 'vipasai C:\cale\caiet.pdf pascal', 'vipasai "C:\cale\caiet.pdf" c 3', '',
        'Un singur exercitiu in PDF = ales automat.', 'Codul se copiaza singur in clipboard (nocopy = oprit).', 'Mod simplu (fara culori): set VIPASAI_PLAIN=1')
  Say
}
function Wait-Spin($task, [string[]]$verbs) {
  $t0 = [DateTime]::UtcNow
  if (-not $interactive -and -not $env:VIPASAI_ANSI) { while (-not $task.IsCompleted) { Start-Sleep -Milliseconds 200 }; return }
  $frames = @('.', '+', '*', '#', '*', '+'); $plain = @('|', '/', '-', '\'); $f = 0
  if ($ansi) { [Console]::Write($ESC + '[?25l') }
  try {
    while (-not $task.IsCompleted) {
      $el = [int]([DateTime]::UtcNow - $t0).TotalSeconds
      $verb = $verbs[([int][Math]::Floor($el / 3)) % $verbs.Count]
      if ($ansi) {
        $line = '  ' + $BOLD + $frames[$f % $frames.Count] + ' ' + (Shimmer ($verb + '...') $f) + $DIM + ' (' + $el + 's - Ctrl+C = anulare)'
        [Console]::Write("`r" + $BASE + $line + $BASE + $EOL + $RST)
      } else { [Console]::Write("`r  " + $plain[$f % 4] + ' ' + $verb + '... (' + $el + 's)   ') }
      $f++
      Start-Sleep -Milliseconds 80
    }
  } finally {
    if ($ansi) { [Console]::Write("`r" + $ESC + '[2K' + $ESC + '[?25h') } else { [Console]::Write("`r" + (' ' * 60) + "`r") }
  }
}
function Choose([string]$title, [string[]]$items) {
  $n = $items.Count
  if (-not ($ansi -and $interactive)) {
    Say $title $BOLD
    for ($i = 0; $i -lt $n; $i++) { Say ('  ' + ($i + 1) + '. ' + (Fit $items[$i] ($PW - 8))) }
    while ($true) {
      $s = Ask 'Alege numarul'
      $k = 0
      if ([int]::TryParse($s, [ref]$k) -and $k -ge 1 -and $k -le $n) { return ($k - 1) }
    }
  }
  $vis = [Math]::Min($n, [Math]::Max(3, $H - 12)); $sel = 0; $top = 0; $first = $true
  Say $title $BOLD
  Say '  sus/jos = muta   Enter = alege   Esc = anuleaza' $DIM
  [Console]::Write($ESC + '[?25l')
  try {
    while ($true) {
      if (-not $first) { [Console]::Write($ESC + '[' + $vis + 'A' + "`r") }
      $first = $false
      for ($r = 0; $r -lt $vis; $r++) {
        $i = $top + $r
        $t = Fit $items[$i] ($PW - 8)
        if ($i -eq $sel) { Say ('  ' + $INV + (' > ' + $t).PadRight($PW - 4) + $BASE) }
        else { Say ('     ' + $t) }
      }
      $k = [Console]::ReadKey($true)
      switch ($k.Key.ToString()) {
        'UpArrow'   { if ($sel -gt 0) { $sel-- } else { $sel = $n - 1 } }
        'DownArrow' { if ($sel -lt $n - 1) { $sel++ } else { $sel = 0 } }
        'Home'      { $sel = 0 }
        'End'       { $sel = $n - 1 }
        'PageUp'    { $sel = [Math]::Max(0, $sel - $vis) }
        'PageDown'  { $sel = [Math]::Min($n - 1, $sel + $vis) }
        'Enter'     { [Console]::Write($ESC + '[' + ($vis + 2) + 'A' + "`r" + $ESC + '[J'); return $sel }
        'Escape'    { [Console]::Write($ESC + '[' + ($vis + 2) + 'A' + "`r" + $ESC + '[J'); Fail 'Anulat.' }
      }
      if ($sel -lt $top) { $top = $sel }
      if ($sel -ge $top + $vis) { $top = $sel - $vis + 1 }
    }
  } finally { [Console]::Write($ESC + '[?25h') }
}

# ---------------------------------------------------------------- retea
function Json($t) { try { return ($t | ConvertFrom-Json) } catch { return $null } }
function Detail($r) {
  $j = Json $r.Text
  if ($j -and $j.detail) {
    if ($j.detail -is [string]) { return (To-Ascii $j.detail) }
    return (To-Ascii (($j.detail | ConvertTo-Json -Compress -Depth 4)))
  }
  return ''
}
function Call-Api([string]$Method, [string]$Path, [string]$Json, [string]$PdfPath, [string[]]$Verbs, [int[]]$RetryOn, [int]$MaxTry) {
  $url = $Server + $Path
  $r = $null
  for ($try = 1; $try -le $MaxTry; $try++) {
    $client = New-Object System.Net.Http.HttpClient
    $client.Timeout = [TimeSpan]::FromSeconds(300)
    [void]$client.DefaultRequestHeaders.TryAddWithoutValidation('X-ViPasAI-Token', $Token)
    $fs = $null; $code = 0; $text = ''; $err = ''
    try {
      if ($Method -eq 'GET') { $task = $client.GetAsync($url) }
      elseif ($PdfPath) {
        $mp = New-Object System.Net.Http.MultipartFormDataContent
        $fs = [IO.File]::OpenRead($PdfPath)
        $sc = New-Object System.Net.Http.StreamContent($fs)
        $sc.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse('application/pdf')
        $mp.Add($sc, 'file', 'document.pdf')
        $task = $client.PostAsync($url, $mp)
      } else {
        $body = New-Object System.Net.Http.StringContent($Json, [Text.Encoding]::UTF8, 'application/json')
        $task = $client.PostAsync($url, $body)
      }
      Wait-Spin $task $Verbs
      if ($task.IsFaulted -or $task.IsCanceled) {
        $err = 'timeout sau fara conexiune'
        if ($task.Exception) { $err = To-Ascii ($task.Exception.GetBaseException().Message) }
      } else {
        $resp = $task.Result
        $code = [int]$resp.StatusCode
        $text = [Text.Encoding]::UTF8.GetString($resp.Content.ReadAsByteArrayAsync().Result)
      }
    } finally { if ($fs) { $fs.Dispose() }; $client.Dispose() }
    $r = [pscustomobject]@{ Code = $code; Text = $text; Err = $err }
    if (($code -eq 0 -or ($RetryOn -contains $code)) -and $try -lt $MaxTry) {
      $why = 'fara raspuns'; if ($code -ne 0) { $why = 'cod ' + $code }
      Note ('serverul se trezeste (' + $why + '), reincerc ' + ($try + 1) + '/' + $MaxTry)
      Wait-Spin ([Threading.Tasks.Task]::Delay(6000)) @('Astept serverul')
      continue
    }
    break
  }
  return $r
}
function Api-Fail($r, [string]$what) {
  if ($r.Code -eq 0) { Fail ('Nu ma pot conecta la server (' + $r.Err + ').') 'Verifica internetul si incearca din nou.' }
  if ($r.Code -eq 401) { Fail 'Serverul a respins tokenul.' 'Actualizeaza ViPasAI (reinstaleaza).' }
  if ($r.Code -eq 503 -or $r.Code -eq 502 -or $r.Code -eq 504) { Fail ('Serverul nu este pregatit momentan (cod ' + $r.Code + ').') 'Incearca din nou peste cateva secunde.' }
  $d = Detail $r
  if (-not $d) { $d = $what + ' a esuat' }
  Fail $d ('(cod ' + $r.Code + ')')
}

# ---------------------------------------------------------------- program
$sw = [Diagnostics.Stopwatch]::StartNew()
try {
  Show-Banner
  if ($wantHelp) { Show-Help; return }
  if ($badArg) { Fail ('Argument necunoscut: ' + (To-Ascii $badArg)) 'Scrie: vipasai help' }

  if (-not $pdf) {
    $pdf = Ask 'Trage fisierul PDF aici (sau scrie calea) si apasa Enter:'
    $pdf = $pdf.Trim().Trim('"').Trim()
    if (-not $pdf) { Fail 'Nu ai dat niciun fisier.' }
  }
  $pdf = $pdf.Trim('"')
  if (-not (Test-Path -LiteralPath $pdf -PathType Leaf)) { Fail ('Nu gasesc fisierul: ' + (To-Ascii $pdf)) 'Daca in cale sunt caractere speciale (& ^), pune-o intre ghilimele.' }
  $pdf = (Resolve-Path -LiteralPath $pdf).Path
  $fi = Get-Item -LiteralPath $pdf
  if ($fi.Length -gt $MaxBytes) { Fail 'PDF-ul este prea mare (maxim 25 MB).' }
  $head = New-Object byte[] 4
  $fsr = [IO.File]::OpenRead($pdf); try { [void]$fsr.Read($head, 0, 4) } finally { $fsr.Dispose() }
  if ([Text.Encoding]::ASCII.GetString($head) -ne '%PDF') { Fail 'Fisierul nu pare un PDF valid.' }
  $kb = [Math]::Max(1, [int][Math]::Round($fi.Length / 1KB))
  $dir = $fi.DirectoryName; $fname = [IO.Path]::GetFileNameWithoutExtension($fi.Name)

  Box @('* Bun venit in ViPasAI!', 'PDF cu exercitii -> cod Pascal sau C', '',
        ('fisier : ' + $fi.Name + ' (' + $kb + ' KB)'), ('folder : ' + $dir))
  Say

  # 1) conectare
  Step 'Conectare la server'
  $r = Call-Api 'GET' '/api/vipasai/config' '' '' @('Ma conectez', 'Trezesc serverul') @(502, 503, 504) 4
  if ($r.Code -ne 200) { Api-Fail $r 'Conectarea' }
  $cfg = Json $r.Text
  Res 'server pregatit'
  if ($cfg -and ($cfg.ai_ready -eq $false)) { Res 'atentie: generarea de cod nu este activa pe server' $false }

  # 2) citire PDF
  Step ('Citire PDF (' + (To-Ascii $fi.Name) + ')')
  $r = Call-Api 'POST' '/api/vipasai/upload' '' $pdf @('Citesc PDF-ul', 'Extrag textul', 'Detectez exercitiile') @(502, 503, 504) 3
  if ($r.Code -ne 200) { Api-Fail $r 'Citirea PDF-ului' }
  $up = Json $r.Text
  if (-not $up -or -not $up.upload_id) { Fail 'Raspuns neasteptat de la server.' }
  $ex = @($up.exercises)
  $ocr = ''; if ($up.ocr_used) { $ocr = ', OCR aplicat' }
  $pg = ' pagini'; if ([int]$up.pages -eq 1) { $pg = ' pagina' }
  $ee = ' exercitii'; if ($ex.Count -eq 1) { $ee = ' exercitiu' }
  Res ($up.pages.ToString() + $pg + ', ' + $ex.Count + $ee + $ocr)

  # 3) alegere exercitiu
  $idx = 0
  if ($ex.Count -eq 1) { $idx = 0 }
  elseif ($argNum -gt 0) {
    $idx = -1
    for ($i = 0; $i -lt $ex.Count; $i++) { if ([int]$ex[$i].number -eq $argNum) { $idx = $i } }
    if ($idx -lt 0) {
      $avail = (@($ex | ForEach-Object { $_.number }) -join ', ')
      Fail ('Exercitiul ' + $argNum + ' nu exista in PDF.') ('Disponibile: ' + $avail)
    }
  } else {
    Say
    $items = @(); foreach ($e in $ex) { $items += ('{0}. {1}' -f $e.number, (To-Ascii ([string]$e.title).Trim())) }
    $idx = Choose '? Alege exercitiul' $items
  }
  $chosen = $ex[$idx]
  Step ('Exercitiul ' + $chosen.number)
  $why = ''; if ($ex.Count -eq 1) { $why = ' (singurul din PDF, ales automat)' }
  Res ((Fit (To-Ascii ([string]$chosen.title).Trim()) ($PW - 12 - $why.Length)) + $why)

  # 4) limbaj
  $lang = $argLang
  if (-not $lang) {
    Say
    $li = Choose '? Alege limbajul' @('Pascal  (.pas)', 'C       (.c)')
    if ($li -eq 0) { $lang = 'pascal' } else { $lang = 'c' }
  }
  $ext = 'c'; $langName = 'C'; if ($lang -eq 'pascal') { $ext = 'pas'; $langName = 'Pascal' }

  # 5) generare
  Say
  Step ('Generare cod ' + $langName)
  $t1 = $sw.Elapsed.TotalSeconds
  $json = (@{ upload_id = [string]$up.upload_id; exercise_id = [string]$chosen.id; language = $lang } | ConvertTo-Json -Compress)
  $r = Call-Api 'POST' '/api/vipasai/generate' $json '' @('Ma gandesc', 'Analizez problema', 'Rationez', 'Scriu codul', 'Verific logica', 'Finalizez') @(429, 502, 504) 2
  if ($r.Code -ne 200) { Api-Fail $r 'Generarea' }
  $g = Json $r.Text
  $code = ''; if ($g) { $code = [string]$g.code }
  if (-not $code.Trim()) { Fail 'Serverul a returnat cod gol.' 'Incearca din nou.' }
  $lines = @($code -split "\r?\n")
  $took = [int][Math]::Round($sw.Elapsed.TotalSeconds - $t1)
  Res ('cod gata in ' + $took + 's (' + $lines.Count + ' linii)')

  # 6) salvare
  $out = Join-Path $dir ($fname + '_ex' + $chosen.number + '.' + $ext)
  $n = 2
  while (Test-Path -LiteralPath $out) { $out = Join-Path $dir ($fname + '_ex' + $chosen.number + '_' + $n + '.' + $ext); $n++ }
  $crlf = ($lines -join "`r`n")
  try { [IO.File]::WriteAllText($out, $crlf, (New-Object Text.UTF8Encoding($false))) } catch { Fail ('Nu pot salva fisierul: ' + (To-Ascii $out)) }

  # 7) afisare cod
  Say
  $title = ' ' + [IO.Path]::GetFileName($out) + ' '
  Say ('  ' + $DIM + '+--' + $BOLD + (To-Ascii $title) + $DIM + ('-' * [Math]::Max(2, $PW - 5 - $title.Length)))
  $d = 0; if ($interactive) { $d = [Math]::Min(25, [int](1500 / [Math]::Max(1, $lines.Count))) }
  $wrap = [Math]::Max(20, $W - 12); $no = 0
  foreach ($ln in $lines) {
    $no++
    $s = To-Ascii $ln
    if ($s.Length -eq 0) { $s = ' ' }
    $first = $true
    for ($p = 0; $p -lt $s.Length; $p += $wrap) {
      $piece = $s.Substring($p, [Math]::Min($wrap, $s.Length - $p))
      $gut = '    '; if ($first) { $gut = ('{0,3} ' -f $no) }
      $first = $false
      Say ('  ' + $DIM + $gut + '| ' + $WHITE + $piece)
    }
    if ($d -gt 0) {
      if ([Console]::KeyAvailable) { [void][Console]::ReadKey($true); $d = 0 } else { Start-Sleep -Milliseconds $d }
    }
  }
  Say ('  ' + $DIM + '+' + ('-' * ($PW - 3)))
  Say
  Res ('salvat: ' + (To-Ascii $out))
  if ($argCopy) {
    $copied = $false
    try { Set-Clipboard -Value $crlf; $copied = $true } catch {}
    if (-not $copied) { try { $crlf | & clip.exe; $copied = $true } catch {} }
    if ($copied -and $ansi -and $interactive) {
      for ($b = 0; $b -le 12; $b++) {
        [Console]::Write("`r" + $BASE + '  ' + $DIM + 'L ' + $WHITE + '[' + $BOLD + ('#' * $b) + $DIM + ('.' * (12 - $b)) + $WHITE + '] copiez in clipboard' + $BASE + $EOL + $RST)
        Start-Sleep -Milliseconds 30
      }
      [Console]::Write("`r" + $ESC + '[2K')
    }
    if ($copied) { Res 'tot codul a fost copiat in clipboard - lipeste cu Ctrl+V' } else { Res 'nu am putut copia in clipboard' $false }
  }
  Say ('  ' + $DIM + 'gata in ' + [int][Math]::Round($sw.Elapsed.TotalSeconds) + 's')
  Say
}
catch {
  $msg = [string]$_.Exception.Message
  if ($msg -ne 'VPEXIT') {
    $script:ec = 1
    Say
    Say ('[!!] Eroare neasteptata: ' + (To-Ascii $msg)) $BOLD
    Say
  }
}
finally {
  if ($ansi) { try { [Console]::Write($ESC + '[?25h' + $ESC + '[0m') } catch {} }
  if ($env:VP_DBL -and $interactive) {
    try { Say 'Apasa orice tasta pentru a inchide...' $DIM; [void][Console]::ReadKey($true) } catch {}
  }
}
exit $script:ec
