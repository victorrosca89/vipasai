@echo off
setlocal EnableExtensions
title ViPasAI
rem ================================================================
rem  ViPasAI - PDF -> cod Pascal sau C, direct din CMD.
rem  Folosire:   vipasai C:\cale\caiet.pdf [pascal|c] [numar] [nocopy]
rem  Ajutor:     vipasai help
rem  Dupa generare: scrie modificari pentru cod (repetat) sau Enter = alt PDF.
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

# Nivel de simboluri: 2 = complet (Windows Terminal / VS Code), 1 = chenare simple Unicode (CMD clasic cu font Consolas etc.), 0 = ASCII.
$uni = 0
if ($ansi -and -not $env:VIPASAI_ASCII) {
  if ($env:VIPASAI_UNICODE -or $env:WT_SESSION -or $env:TERM_PROGRAM) { $uni = 2 }
  elseif ($interactive) {
    try {
      Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace VPF {
  public static class Font {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct CFI { public uint cbSize; public uint nFont; public short X; public short Y; public uint FontFamily; public uint FontWeight; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string FaceName; }
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool GetCurrentConsoleFontEx(IntPtr h, bool max, ref CFI f);
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
    public static string Face() { CFI f = new CFI(); f.cbSize = (uint)Marshal.SizeOf(typeof(CFI)); if (GetCurrentConsoleFontEx(GetStdHandle(-11), false, ref f)) { return f.FaceName; } return ""; }
  }
}
'@
      if ([VPF.Font]::Face() -match 'Consolas|Cascadia|Lucida Console|JetBrains|Fira|Hack|DejaVu|Source Code|Ubuntu Mono|Nerd') { $uni = 1 }
    } catch {}
  }
}
$oldEnc = $null
if ($uni -gt 0) {
  try { $oldEnc = [Console]::OutputEncoding; [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false) } catch { $uni = 0; $oldEnc = $null }
}

if ($ansi) {
  $BASE = $ESC + '[0;40;97m'; $DIM = $ESC + '[38;5;245m'; $WHITE = $ESC + '[97m'
  $BOLD = $ESC + '[1;97m'; $INV = $ESC + '[1;48;5;25;97m'; $RST = $ESC + '[0m'; $EOL = $ESC + '[K'
  $NORM = $ESC + '[22;97m'; $ACC = $ESC + '[38;5;39m'; $ACCB = $ESC + '[1;38;5;39m'; $ACC2 = $ESC + '[38;5;117m'
  $BRD = $ESC + '[38;5;32m'; $LNO = $ESC + '[38;5;240m'; $OKC = $ESC + '[1;38;5;117m'; $ERRC = $ESC + '[1;38;5;210m'
  $SELB = $ESC + '[1;48;5;24;97m'; $SELG = $ESC + '[38;5;153m'; $SELT = $ESC + '[97m'
} else {
  $BASE = ''; $DIM = ''; $WHITE = ''; $BOLD = ''; $INV = ''; $RST = ''; $EOL = ''
  $NORM = ''; $ACC = ''; $ACCB = ''; $ACC2 = ''; $BRD = ''; $LNO = ''; $OKC = ''; $ERRC = ''; $SELB = ''; $SELG = ''; $SELT = ''
}

function U([int]$c) { return [string][char]$c }
if ($uni -eq 2) {
  $gTL = U 0x256D; $gTR = U 0x256E; $gBL = U 0x2570; $gBR = U 0x256F; $gH = U 0x2500; $gV = U 0x2502
  $gBul = U 0x25CF; $gSub = U 0x23BF; $gPr = U 0x276F; $gStar = U 0x273B; $gFull = U 0x2588; $gEmpty = U 0x2591
  $gSpin = @((U 0xB7), (U 0x2722), (U 0x2733), (U 0x2736), (U 0x273B), (U 0x273D), (U 0x273B), (U 0x2736), (U 0x2733), (U 0x2722))
} elseif ($uni -eq 1) {
  $gTL = U 0x250C; $gTR = U 0x2510; $gBL = U 0x2514; $gBR = U 0x2518; $gH = U 0x2500; $gV = U 0x2502
  $gBul = U 0x25CF; $gSub = U 0x2514; $gPr = '>'; $gStar = '*'; $gFull = U 0x2588; $gEmpty = U 0x2591
  $gSpin = @((U 0xB7), (U 0x2022), (U 0x25CF), (U 0x2022))
} else {
  $gTL = '+'; $gTR = '+'; $gBL = '+'; $gBR = '+'; $gH = '-'; $gV = '|'
  $gBul = '*'; $gSub = 'L'; $gPr = '>'; $gStar = '*'; $gFull = '#'; $gEmpty = '.'
  $gSpin = @('.', '+', '*', '#', '*', '+')
}
$blues = @(26, 27, 32, 33, 38, 39, 45, 75, 81, 111, 117, 153)

function Gray([int]$n) { if ($ansi) { return $ESC + '[38;5;' + $n + 'm' }; return '' }
function Rgb([int]$r, [int]$g, [int]$b) { return $ESC + '[38;2;' + $r + ';' + $g + ';' + $b + 'm' }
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
  Say ($ERRC + '[!!] ' + $BOLD + $msg)
  if ($hint) { Say ('     ' + $hint) $DIM }
  $script:ec = 1
  throw 'VPEXIT'
}
function Note([string]$text) { Say ('  ' + $DIM + $gSub + ' ' + $ACC2 + '[..] ' + $DIM + $text) }
function Step([string]$title) { Say ($ACCB + $gBul + ' ' + $BOLD + $title) }
function Res([string]$text, [bool]$ok = $true) {
  $tag = '[ok]'; $tc = $OKC; if (-not $ok) { $tag = '[!!]'; $tc = $ERRC }
  Say ('  ' + $DIM + $gSub + ' ' + $tc + $tag + ' ' + $NORM + $text)
}
function Shimmer([string]$text, [int]$f) {
  $n = $text.Length
  $p = ([int][Math]::Floor($f / 2)) % ($n + 8) - 3
  $sb = ''
  for ($i = 0; $i -lt $n; $i++) {
    $d = [Math]::Abs($i - $p)
    if ($d -lt 1) { $c = $BOLD } elseif ($d -lt 2) { $c = $ESC + '[22;38;5;195m' } elseif ($d -lt 4) { $c = $ESC + '[22;38;5;117m' } else { $c = $ESC + '[22;38;5;33m' }
    $sb += $c + [string]$text[$i]
  }
  return $sb
}
function Ask([string]$label) {
  Say $label $DIM
  [Console]::Write($BASE + $ACCB + $gPr + ' ' + $WHITE + $EOL)
  $s = [Console]::ReadLine()
  [Console]::Write($RST)
  if ($null -eq $s) { Fail 'Nu pot citi de la tastatura.' 'Da argumentele in linia de comanda: vipasai fisier.pdf pascal' }
  return $s.Trim()
}

# ---------------------------------------------------------------- UI
function Logo-Rows {
  $V = @('##7   ##7', '##|   ##|', '##|   ##|', 'L##7 ##rj', ' L####rj ', '  L===j  ')
  $I = @('##7', '##|', '##|', '##|', '##|', 'L=j')
  $P = @('######7 ', '##r==##7', '######rj', '##r===j ', '##|     ', 'L=j     ')
  $A = @(' #####7 ', '##r==##7', '#######|', '##r==##|', '##|  ##|', 'L=j  L=j')
  $S = @('#######7', '##r====j', '#######7', 'L====##|', '#######|', 'L======j')
  $rows = @()
  for ($r = 0; $r -lt 6; $r++) { $rows += (@($V[$r], $I[$r], $P[$r], $A[$r], $S[$r], $A[$r], $I[$r]) -join ' ') }
  return $rows
}
function Logo-Line([string]$row, [int]$ri, [int]$hl) {
  $sb = New-Object System.Text.StringBuilder
  $n = $row.Length
  for ($i = 0; $i -lt $n; $i++) {
    $ch = [string]$row[$i]
    if ($ch -eq ' ') { [void]$sb.Append(' '); continue }
    $t = ($i + $ri * 2) / [double]($n + 10)
    $r = 30 + (125 - 30) * $t; $g = 64 + (211 - 64) * $t; $b = 175 + (252 - 175) * $t
    $d = [Math]::Abs(($i + $ri * 2) - $hl)
    if ($d -lt 7) { $k = (7 - $d) / 7.0 * 0.9; $r += (255 - $r) * $k; $g += (255 - $g) * $k; $b += (255 - $b) * $k }
    switch -CaseSensitive ($ch) {
      '#' { $gl = U 0x2588 }
      '7' { $gl = U 0x2557 }
      '|' { $gl = U 0x2551 }
      'r' { $gl = U 0x2554 }
      'j' { $gl = U 0x255D }
      'L' { $gl = U 0x255A }
      default { $gl = U 0x2550 }
    }
    if ($ch -ne '#') { $r *= 0.5; $g *= 0.5; $b *= 0.62 }
    [void]$sb.Append((Rgb ([int]$r) ([int]$g) ([int]$b)) + $gl)
  }
  return $sb.ToString()
}
function Show-Logo {
  $rows = Logo-Rows
  for ($r = 0; $r -lt $rows.Count; $r++) { Say ('  ' + (Logo-Line $rows[$r] $r -99)); Pause-Ms 55 }
  if ($interactive) {
    [Console]::Write($ESC + '[?25l')
    try {
      for ($hl = -8; $hl -le 72; $hl += 5) {
        [Console]::Write($ESC + '[' + $rows.Count + 'A' + "`r")
        for ($r = 0; $r -lt $rows.Count; $r++) { Say ('  ' + (Logo-Line $rows[$r] $r $hl)) }
        Start-Sleep -Milliseconds 10
      }
      [Console]::Write($ESC + '[' + $rows.Count + 'A' + "`r")
      for ($r = 0; $r -lt $rows.Count; $r++) { Say ('  ' + (Logo-Line $rows[$r] $r -99)) }
    } finally { [Console]::Write($ESC + '[?25h') }
  }
}
function Show-Banner {
  $logo = @(
    '__     ___ ____              _    ___',
    '\ \   / (_)  _ \ __ _ ___   / \  |_ _|',
    ' \ \ / /| | |_) / _` / __| / _ \  | |',
    '  \ V / | |  __/ (_| \__ \/ ___ \ | |',
    '   \_/  |_|_|   \__,_|___/_/   \_\___|'
  )
  Say
  if ($uni -gt 0 -and $W -ge 58) { Show-Logo }
  elseif ($W -ge 44) {
    $shade = 25, 26, 33, 39, 117
    for ($i = 0; $i -lt $logo.Count; $i++) { Say ('  ' + (Gray $shade[$i]) + $logo[$i]); Pause-Ms 45 }
  } else { Say '  ViPasAI' $BOLD }
  Say
  Say ('  ' + $INV + ' ViPasAI ' + $BASE + $DIM + '  ' + $WHITE + 'v1.0')
  Say
}
function Box([string[]]$lines) {
  $inner = $PW - 4
  Say ('  ' + $BRD + $gTL + ($gH * ($PW - 2)) + $gTR)
  $first = $true
  foreach ($l in $lines) {
    $t = (Fit (To-Ascii $l) $inner).PadRight($inner)
    $col = $WHITE
    if ($first) {
      $col = $BOLD; $first = $false
      if ($ansi -and $t.StartsWith('* ')) { $t = $ACC2 + $gStar + $BOLD + $t.Substring(1) }
    } elseif ($ansi) {
      if ($t -match '^(\w+\s*: )(.*)$') { $t = $DIM + $Matches[1] + $WHITE + $Matches[2] }
      elseif ($t.StartsWith('vipasai')) { $t = $ACC2 + $t }
    }
    Say ('  ' + $BRD + $gV + ' ' + $col + $t + $BRD + ' ' + $gV)
  }
  Say ('  ' + $BRD + $gBL + ($gH * ($PW - 2)) + $gBR)
}
function Show-Help {
  Box @('* ViPasAI - ajutor', '', 'vipasai <fisier.pdf> [pascal|c] [numar] [nocopy]', '',
        'vipasai C:\cale\caiet.pdf', 'vipasai C:\cale\caiet.pdf pascal', 'vipasai "C:\cale\caiet.pdf" c 3', '',
        'Un singur exercitiu in PDF = ales automat.', 'Codul se copiaza singur in clipboard (nocopy = oprit).', 'Dupa cod: scrie modificari (de oricate ori) sau Enter = alt PDF.', 'Mod simplu (fara culori): set VIPASAI_PLAIN=1')
  Say
}
function Wait-Spin($task, [string[]]$verbs) {
  $t0 = [DateTime]::UtcNow
  if (-not $interactive -and -not $env:VIPASAI_ANSI) { while (-not $task.IsCompleted) { Start-Sleep -Milliseconds 200 }; return }
  $plain = @('|', '/', '-', '\'); $f = 0
  $pulse = @(33, 39, 45, 75, 111, 75, 45, 39)
  if ($ansi) { [Console]::Write($ESC + '[?25l') }
  try {
    while (-not $task.IsCompleted) {
      $el = [int]([DateTime]::UtcNow - $t0).TotalSeconds
      $verb = $verbs[([int][Math]::Floor($el / 3)) % $verbs.Count]
      if ($ansi) {
        $line = '  ' + $ESC + '[1;38;5;' + $pulse[$f % $pulse.Count] + 'm' + $gSpin[$f % $gSpin.Count] + ' ' + (Shimmer ($verb + '...') $f) + $ESC + '[22m' + $DIM + ' (' + $el + 's - Ctrl+C = anulare)'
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
  if ($title.StartsWith('? ')) { Say ($ACCB + '?' + $BOLD + $title.Substring(1)) } else { Say $title $BOLD }
  Say '  sus/jos = muta   Enter = alege   Esc = anuleaza' $DIM
  [Console]::Write($ESC + '[?25l')
  try {
    while ($true) {
      if (-not $first) { [Console]::Write($ESC + '[' + $vis + 'A' + "`r") }
      $first = $false
      for ($r = 0; $r -lt $vis; $r++) {
        $i = $top + $r
        $t = Fit $items[$i] ($PW - 8)
        if ($i -eq $sel) { Say ('  ' + $SELB + ' ' + $SELG + $gPr + ' ' + $SELT + $t.PadRight($PW - 7) + $BASE) }
        else { Say ('     ' + (Gray 250) + $t) }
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
function Api-Info($r, [string]$what) {
  if ($r.Code -eq 0) { return @(('Nu ma pot conecta la server (' + $r.Err + ').'), 'Verifica internetul si incearca din nou.') }
  if ($r.Code -eq 401) { return @('Serverul a respins tokenul.', 'Verifica tokenul din backend/token.txt.') }
  $d = Detail $r
  if ($d) { return @($d, ('(cod ' + $r.Code + ')')) }
  if ($r.Code -eq 503 -or $r.Code -eq 502 -or $r.Code -eq 504) { return @(('Serverul sau modelul AI este temporar indisponibil (cod ' + $r.Code + ').'), 'Incearca din nou peste cateva secunde.') }
  return @(($what + ' a esuat'), ('(cod ' + $r.Code + ')'))
}
function Api-Fail($r, [string]$what) {
  $i = Api-Info $r $what
  Fail $i[0] $i[1]
}
# Eroare care NU opreste aplicatia (folosita la "Modificari": codul anterior ramane).
function Soft-Err([string]$msg, [string]$hint = '') {
  Say
  Say ($ERRC + '[!!] ' + $BOLD + $msg)
  if ($hint) { Say ('     ' + $hint) $DIM }
}
# Ca Ask, dar intoarce $null la sfarsit de intrare (in loc sa opreasca aplicatia).
function Ask-Soft([string]$label) {
  if ($label) { Say $label $DIM }
  [Console]::Write($BASE + $ACCB + $gPr + ' ' + $WHITE + $EOL)
  $s = [Console]::ReadLine()
  [Console]::Write($RST)
  if ($null -eq $s) { return $null }
  return $s.Trim()
}

# ---------------------------------------------------------------- cod: salvare / afisare
$q = [string][char]39
$kwPas = 'program|var|const|type|begin|end|if|then|else|while|do|for|to|downto|repeat|until|function|procedure|of|array|record|and|or|not|xor|div|mod|uses|case|integer|real|boolean|char|string|longint|byte|word|true|false|readln|writeln|read|write|exit|break|continue|in|nil|with|text|assign|reset|rewrite|close|eof'
$kwC = 'int|float|double|char|void|long|short|unsigned|signed|const|if|else|while|for|do|return|break|continue|switch|case|default|struct|typedef|sizeof|main|printf|scanf|bool|true|false|NULL|static|FILE|fopen|fclose|fprintf|fscanf'
$hlPas = '(?<s>' + $q + '[^' + $q + ']*' + $q + '?)|(?<c>\{[^}]*\}?|\(\*.*?(?:\*\)|$)|//.*$)|(?<n>\b\d+(?:\.\d+)?\b)|(?<k>\b(?:' + $kwPas + ')\b)'
$hlC = '(?<s>"(?:\\.|[^"\\])*"?|' + $q + '(?:\\.|[^' + $q + '\\])*' + $q + '?)|(?<c>//.*$|/\*.*?(?:\*/|$))|(?<p>^\s*#\s*\w+(?:\s*<[^>]*>)?)|(?<n>\b\d+(?:\.\d+)?\b)|(?<k>\b(?:' + $kwC + ')\b)'
function Hl([string]$s) {
  if (-not $ansi) { return $s }
  try {
    if ($lang -eq 'pascal') { $ms = [regex]::Matches($s, $hlPas, 'IgnoreCase') } else { $ms = [regex]::Matches($s, $hlC) }
    $sb = New-Object System.Text.StringBuilder; $pos = 0
    foreach ($m in $ms) {
      if ($m.Length -eq 0) { continue }
      [void]$sb.Append($s.Substring($pos, $m.Index - $pos))
      $c = $ESC + '[38;5;75m'
      if ($m.Groups['s'].Success) { $c = $ESC + '[38;5;153m' }
      elseif ($m.Groups['c'].Success) { $c = $ESC + '[38;5;242m' }
      elseif ($m.Groups['p'].Success) { $c = $ESC + '[38;5;111m' }
      elseif ($m.Groups['n'].Success) { $c = $ESC + '[38;5;117m' }
      [void]$sb.Append($c + $m.Value + $WHITE)
      $pos = $m.Index + $m.Length
    }
    [void]$sb.Append($s.Substring($pos))
    return $sb.ToString()
  } catch { return $s }
}
function Save-Code([string]$code, [string]$dir, [string]$fname, $num, [string]$ext) {
  $lines = @($code -split "\r?\n")
  $out = Join-Path $dir ($fname + '_ex' + $num + '.' + $ext)
  $n = 2
  while (Test-Path -LiteralPath $out) { $out = Join-Path $dir ($fname + '_ex' + $num + '_' + $n + '.' + $ext); $n++ }
  $crlf = ($lines -join "`r`n")
  $path = $out
  try { [IO.File]::WriteAllText($out, $crlf, (New-Object Text.UTF8Encoding($false))) } catch { $path = '' }
  return [pscustomobject]@{ Path = $path; Target = $out; Crlf = $crlf; Lines = $lines }
}
function Present-Code($s) {
  $lines = $s.Lines
  $name = 'cod (nesalvat)'; if ($s.Path) { $name = [IO.Path]::GetFileName($s.Path) }
  Say
  $title = ' ' + $name + ' '
  Say ('  ' + $BRD + $gTL + ($gH * 2) + $BOLD + (To-Ascii $title) + $BRD + ($gH * [Math]::Max(2, $PW - 5 - $title.Length)))
  $d = 0; if ($interactive) { $d = [Math]::Min(25, [int](1500 / [Math]::Max(1, $lines.Count))) }
  $wrap = [Math]::Max(20, $W - 12); $no = 0
  foreach ($ln in $lines) {
    $no++
    $t = To-Ascii $ln
    if ($t.Length -eq 0) { $t = ' ' }
    $first = $true
    for ($p = 0; $p -lt $t.Length; $p += $wrap) {
      $piece = $t.Substring($p, [Math]::Min($wrap, $t.Length - $p))
      $gut = '    '; if ($first) { $gut = ('{0,3} ' -f $no) }
      $first = $false
      Say ('  ' + $LNO + $gut + $BRD + $gV + ' ' + $WHITE + (Hl $piece))
    }
    if ($d -gt 0) {
      if ([Console]::KeyAvailable) { [void][Console]::ReadKey($true); $d = 0 } else { Start-Sleep -Milliseconds $d }
    }
  }
  Say ('  ' + $BRD + $gBL + ($gH * ($PW - 3)))
  Say
  if ($s.Path) { Res ('salvat: ' + (To-Ascii $s.Path)) } else { Res ('nu am putut salva fisierul: ' + (To-Ascii $s.Target)) $false }
  if ($argCopy) {
    $copied = $false
    try { Set-Clipboard -Value $s.Crlf; $copied = $true } catch {}
    if (-not $copied) { try { $s.Crlf | & clip.exe; $copied = $true } catch {} }
    if ($copied -and $ansi -and $interactive) {
      for ($b = 0; $b -le 12; $b++) {
        $bar = ''
        for ($j = 0; $j -lt $b; $j++) { $bar += (Gray $blues[$j]) + $gFull }
        [Console]::Write("`r" + $BASE + '  ' + $DIM + $gSub + ' ' + $WHITE + '[' + $bar + $LNO + ($gEmpty * (12 - $b)) + $WHITE + '] copiez in clipboard' + $BASE + $EOL + $RST)
        Start-Sleep -Milliseconds 30
      }
      [Console]::Write("`r" + $ESC + '[2K')
    }
    if (-not $copied) { Res 'nu am putut copia in clipboard' $false }
  }
}

# ---------------------------------------------------------------- program
$sw = [Diagnostics.Stopwatch]::StartNew()
try {
  Show-Banner
  if ($wantHelp) { Show-Help; return }
  if ($badArg) { Fail ('Argument necunoscut: ' + (To-Ascii $badArg)) 'Scrie: vipasai help' }

  $round = 0
  while ($true) {
  try {
  # Stare noua pentru fiecare PDF: nimic din documentul/modificarile anterioare nu se propaga.
  $curCode = ''; $history = @(); $upId = ''; $exId = ''; $up = $null; $chosen = $null
  if (-not $pdf) {
    if ($round -eq 0) { $pdf = Ask 'Trage fisierul PDF aici (sau scrie calea) si apasa Enter:' }
    else { $pdf = Ask-Soft '' }
    $pdf = ([string]$pdf).Trim().Trim('"').Trim()
    if (-not $pdf) { if ($round -gt 0) { break }; Fail 'Nu ai dat niciun fisier.' }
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

  Box @('* Bun venit in ViPasAI!', '',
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
  $saved = Save-Code $code $dir $fname $chosen.number $ext
  if (-not $saved.Path) { Fail ('Nu pot salva fisierul: ' + (To-Ascii $saved.Target)) }
  $curCode = $code
  $upId = [string]$up.upload_id; $exId = [string]$chosen.id

  # 7) afisare cod
  Present-Code $saved

  # 8) modificari (se pot cere de mai multe ori; Enter gol = alt PDF)
  while ($interactive) {
    Say
    Say 'Doresti sa modifici codul generat?' $BOLD
    $mod = Ask-Soft ''
    if ([string]::IsNullOrWhiteSpace($mod)) { break }
    if ($mod.Length -gt 2000) { Soft-Err 'Instructiunile sunt prea lungi (maxim 2000 de caractere).' 'Codul anterior a ramas neschimbat. Scrie-le mai scurt.'; continue }

    Say
    Step 'Modific codul'
    $t2 = $sw.Elapsed.TotalSeconds
    $mjson = (@{ language = $lang; code = $curCode; instructions = $mod; upload_id = $upId; exercise_id = $exId; history = @($history) } | ConvertTo-Json -Compress -Depth 4)
    $r = Call-Api 'POST' '/api/vipasai/modify' $mjson '' @('Citesc instructiunile', 'Modific codul', 'Verific logica', 'Finalizez') @(429, 502, 504) 2
    if ($r.Code -ne 200) {
      $inf = Api-Info $r 'Modificarea'
      Soft-Err $inf[0] $inf[1]
      Say '     Codul anterior a ramas neschimbat - poti incerca din nou.' $DIM
      continue
    }
    $mres = Json $r.Text
    $newCode = ''; if ($mres) { $newCode = [string]$mres.code }
    if (-not $newCode.Trim()) {
      Soft-Err 'Serverul a returnat cod gol pentru modificare.' 'Codul anterior a ramas neschimbat - poti incerca din nou.'
      continue
    }
    $curCode = $newCode
    $history = @($history) + $mod
    $saved = Save-Code $curCode $dir $fname $chosen.number $ext
    Res ('cod modificat in ' + [int][Math]::Round($sw.Elapsed.TotalSeconds - $t2) + 's (' + $saved.Lines.Count + ' linii)')
    Present-Code $saved
  }
  if (-not $interactive) { break }

  # alt PDF: se revine la inceputul buclei, cu stare curata
  $pdf = ''; $argNum = 0; $round++
  $sw = [Diagnostics.Stopwatch]::StartNew()
  Say
  }
  catch {
    $em = [string]$_.Exception.Message
    if (-not $interactive) { throw }
    if ($em -ne 'VPEXIT') { Say; Say ($ERRC + '[!!] ' + $BOLD + 'Eroare neasteptata: ' + (To-Ascii $em)) }
    # eroarea a fost afisata; aplicatia ramane deschisa pentru alt PDF
    $script:ec = 0; $pdf = ''; $argNum = 0; $round++
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Say
  }
}
}
catch {
  $msg = [string]$_.Exception.Message
  if ($msg -ne 'VPEXIT') {
    $script:ec = 1
    Say
    Say ($ERRC + '[!!] ' + $BOLD + 'Eroare neasteptata: ' + (To-Ascii $msg))
    Say
  }
}
finally {
  if ($ansi) { try { [Console]::Write($ESC + '[?25h' + $ESC + '[0m') } catch {} }
  if ($oldEnc) { try { [Console]::OutputEncoding = $oldEnc } catch {} }
}
exit $script:ec