@echo off
setlocal EnableExtensions
title ViPasAI - Instalare
rem ================================================================
rem  ViPasAI - installer
rem  Instaleaza comanda "vipasai" pentru utilizatorul curent (fara admin):
rem    - copiaza vipasai.cmd in %LOCALAPPDATA%\ViPasAI
rem    - adauga folderul in PATH (utilizator)
rem  Folosire:   install-vipasai              (meniu)
rem              install-vipasai install      (instalare directa)
rem              install-vipasai uninstall    (dezinstalare)
rem  vipasai.cmd: se ia de langa installer; daca lipseste, se descarca singur
rem  de pe GitHub (victorrosca89/vipasai). Fortat online: install-vipasai install online
rem  Fara culori/animatii: set VIPASAI_PLAIN=1
rem ================================================================
set "VP_SELF=%~f0"
set "VP_HOME=%~dp0"
set "VP_ARGS=%*"
set "VP_DBL="
echo %cmdcmdline% | find /i " /c " >nul && set "VP_DBL=1"
where powershell.exe >nul 2>nul || (echo PowerShell lipseste - vine cu Windows 10/11. & (if defined VP_DBL pause) & exit /b 1)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:VP_SELF); $m='#'+'PS-BEGIN'; $i=$s.IndexOf($m); if($i -lt 0){exit 9}; & ([scriptblock]::Create($s.Substring($i)))"
exit /b %errorlevel%
#PS-BEGIN
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
try { Add-Type -AssemblyName System.Net.Http } catch {}

$script:ec = 0
$script:dlErr = ''
$ESC = [string][char]27
$Version = 'v1.0'

# ---------------------------------------------------------------- argumente
$raw = ([string]$env:VP_ARGS).Trim().ToLower()
$argPlain = $false; $action = ''; $badArg = ''; $argYes = $false; $argOnline = $false
foreach ($t in ($raw -split '\s+')) {
  if (-not $t) { continue }
  $l = $t.TrimStart('-', '/')
  if ($l -match '^(install|instalare|instaleaza|i)$') { $action = 'install' }
  elseif ($l -match '^(uninstall|dezinstalare|dezinstaleaza|remove|u)$') { $action = 'uninstall' }
  elseif ($l -match '^(help|h|\?)$') { $action = 'help' }
  elseif ($l -match '^(y|yes|da)$') { $argYes = $true }
  elseif ($l -match '^(online|github|web)$') { $argOnline = $true }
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
  $sb = New-Object System.Text.StringBuilder
  foreach ($c in $s.ToCharArray()) {
    $i = [int]$c
    if ($i -lt 128) { [void]$sb.Append($c); continue }
    $d = ''
    try { $d = ([string]$c).Normalize([Text.NormalizationForm]::FormD) } catch { $d = '' }
    $ok = $false
    foreach ($x in $d.ToCharArray()) { if ([int]$x -lt 128) { [void]$sb.Append($x); $ok = $true; break } }
    if (-not $ok) { [void]$sb.Append('?') }
  }
  return $sb.ToString()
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
  if ($null -eq $s) { Fail 'Nu pot citi de la tastatura.' 'Foloseste: install-vipasai install   sau   install-vipasai uninstall' }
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
  Say ('  ' + $INV + ' ViPasAI ' + $BASE + $DIM + '  ' + $WHITE + 'installer ' + $Version)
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
      elseif ($t -match '^\s*(vipasai|install-vipasai)\b') { $t = $ACC2 + $t }
    }
    Say ('  ' + $BRD + $gV + ' ' + $col + $t + $BRD + ' ' + $gV)
  }
  Say ('  ' + $BRD + $gBL + ($gH * ($PW - 2)) + $gBR)
}
function Wait-Spin($task, [string[]]$verbs) {
  $t0 = [DateTime]::UtcNow
  if (-not $interactive -and -not $env:VIPASAI_ANSI) { while (-not $task.IsCompleted) { Start-Sleep -Milliseconds 50 }; return }
  $plain = @('|', '/', '-', '\'); $f = 0
  $pulse = @(33, 39, 45, 75, 111, 75, 45, 39)
  if ($ansi) { [Console]::Write($ESC + '[?25l') }
  try {
    while (-not $task.IsCompleted) {
      $el = [int]([DateTime]::UtcNow - $t0).TotalSeconds
      $verb = $verbs[([int][Math]::Floor($el / 3)) % $verbs.Count]
      if ($ansi) {
        $line = '  ' + $ESC + '[1;38;5;' + $pulse[$f % $pulse.Count] + 'm' + $gSpin[$f % $gSpin.Count] + ' ' + (Shimmer ($verb + '...') $f) + $ESC + '[22m'
        [Console]::Write("`r" + $BASE + $line + $BASE + $EOL + $RST)
      } else { [Console]::Write("`r  " + $plain[$f % 4] + ' ' + $verb + '...   ') }
      $f++
      Start-Sleep -Milliseconds 70
    }
  } finally {
    if ($ansi) { [Console]::Write("`r" + $ESC + '[2K' + $ESC + '[?25h') } else { [Console]::Write("`r" + (' ' * 60) + "`r") }
  }
}
function Work([string[]]$verbs, [int]$ms = 550) { Wait-Spin ([Threading.Tasks.Task]::Delay($ms)) $verbs }
function Bar([string]$label) {
  if (-not ($ansi -and $interactive)) { return }
  for ($b = 0; $b -le 12; $b++) {
    $bar = ''
    for ($j = 0; $j -lt $b; $j++) { $bar += (Gray $blues[$j]) + $gFull }
    [Console]::Write("`r" + $BASE + '  ' + $DIM + $gSub + ' ' + $WHITE + '[' + $bar + $LNO + ($gEmpty * (12 - $b)) + $WHITE + '] ' + $label + $BASE + $EOL + $RST)
    Start-Sleep -Milliseconds 35
  }
  [Console]::Write("`r" + $ESC + '[2K')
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
        'Enter'     { [Console]::Write($ESC + '[' + ($vis + 2) + 'A' + "`r" + $ESC + '[J'); return $sel }
        'Escape'    { [Console]::Write($ESC + '[' + ($vis + 2) + 'A' + "`r" + $ESC + '[J'); Fail 'Anulat.' }
      }
      if ($sel -lt $top) { $top = $sel }
      if ($sel -ge $top + $vis) { $top = $sel - $vis + 1 }
    }
  } finally { [Console]::Write($ESC + '[?25h') }
}

# ---------------------------------------------------------------- PATH (utilizator, fara admin)
function Norm-Dir([string]$p) { return ([Environment]::ExpandEnvironmentVariables($p.Trim().Trim('"'))).TrimEnd('\').ToLowerInvariant() }
function Get-UserPath {
  $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment')
  if (-not $k) { return '' }
  try { return [string]$k.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) } finally { $k.Close() }
}
function Set-UserPath([string]$value) {
  $k = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
  try {
    if ($value) { $k.SetValue('Path', $value, [Microsoft.Win32.RegistryValueKind]::ExpandString) }
    else { $k.DeleteValue('Path', $false) }
  } finally { $k.Close() }
  try {
    Add-Type -Namespace VPI -Name Win -MemberDefinition @'
[DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)] public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
'@
    $res = [UIntPtr]::Zero
    [void][VPI.Win]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 3000, [ref]$res)
  } catch {}
}
function Path-Has([string]$dir) {
  $nd = Norm-Dir $dir
  foreach ($p in ((Get-UserPath) -split ';')) { if ($p.Trim() -and (Norm-Dir $p) -eq $nd) { return $true } }
  return $false
}

# ---------------------------------------------------------------- locatii
$baseDir = $env:LOCALAPPDATA
if (-not $baseDir) { $baseDir = Join-Path $env:USERPROFILE 'AppData\Local' }
$InstDir = Join-Path $baseDir 'ViPasAI'
$InstFile = Join-Path $InstDir 'vipasai.cmd'
$SrcFile = Join-Path ([string]$env:VP_HOME) 'vipasai.cmd'

# ---------------------------------------------------------------- descarcare de pe GitHub
function Download-Bytes([string]$name) {
  $bases = @()
  if ($env:VIPASAI_RAW) { $bases += ([string]$env:VIPASAI_RAW).TrimEnd('/') }
  $bases += 'https://raw.githubusercontent.com/victorrosca89/vipasai/main'
  $bases += 'https://raw.githubusercontent.com/victorrosca89/vipasai/master'
  $script:dlErr = 'fara raspuns'
  foreach ($b in $bases) {
    $url = $b + '/' + $name + '?cb=' + [DateTime]::UtcNow.Ticks
    $client = New-Object System.Net.Http.HttpClient
    $client.Timeout = [TimeSpan]::FromSeconds(40)
    [void]$client.DefaultRequestHeaders.TryAddWithoutValidation('User-Agent', 'ViPasAI-installer')
    try {
      $task = $client.GetAsync($url)
      Wait-Spin $task @(('Descarc ' + $name + ' de pe GitHub'))
      if ($task.IsFaulted -or $task.IsCanceled) {
        $script:dlErr = 'fara conexiune sau timeout'
        if ($task.Exception) { $script:dlErr = To-Ascii ($task.Exception.GetBaseException().Message) }
        continue
      }
      $resp = $task.Result
      if ([int]$resp.StatusCode -ne 200) { $script:dlErr = 'HTTP ' + [int]$resp.StatusCode; continue }
      $bytes = $resp.Content.ReadAsByteArrayAsync().Result
      return ,$bytes
    } finally { $client.Dispose() }
  }
  return $null
}
# Scrie o copie temporara cu sfarsit de linie CRLF (un .cmd cu LF poate da erori in cmd.exe).
function Stage-Script([string]$text) {
  $t = $text.TrimStart([char]0xFEFF)
  $t = [regex]::Replace($t, "\r?\n", "`r`n")
  $p = Join-Path ([IO.Path]::GetTempPath()) ('vipasai_stage_' + [Guid]::NewGuid().ToString('N') + '.cmd')
  [IO.File]::WriteAllText($p, $t, (New-Object Text.UTF8Encoding($false)))
  return $p
}

function Do-Install {
  Step 'Verific fisierul sursa'
  Work @('Caut vipasai.cmd')
  $srcTxt = ''; $where = ''
  if (-not $argOnline -and (Test-Path -LiteralPath $SrcFile -PathType Leaf)) {
    $loc = [IO.File]::ReadAllText($SrcFile)
    if ($loc.IndexOf('#PS-BEGIN') -ge 0 -and $loc.IndexOf('ViPasAI') -ge 0) { $srcTxt = $loc; $where = 'gasit langa installer' }
  }
  if (-not $srcTxt) {
    Note 'vipasai.cmd nu este langa installer - il descarc de pe GitHub'
    $bytes = Download-Bytes 'vipasai.cmd'
    if (-not $bytes) { Fail 'Nu pot descarca vipasai.cmd de pe GitHub.' ($script:dlErr + ' - verifica internetul sau pune vipasai.cmd langa installer.') }
    $dl = [Text.Encoding]::UTF8.GetString($bytes)
    if ($dl.IndexOf('#PS-BEGIN') -lt 0 -or $dl.IndexOf('ViPasAI') -lt 0) { Fail 'Fisierul descarcat nu pare scriptul ViPasAI.' 'Verifica repo-ul GitHub (ramura main) sau incearca din nou.' }
    $srcTxt = $dl; $where = 'descarcat de pe GitHub'
  }
  $staged = Stage-Script $srcTxt
  $kb = [Math]::Max(1, [int][Math]::Round((Get-Item -LiteralPath $staged).Length / 1KB))
  Res ('vipasai.cmd ' + $where + ' (' + $kb + ' KB)')

  Step 'Pregatesc folderul de instalare'
  Work @('Creez folderul')
  try { [void](New-Item -ItemType Directory -Path $InstDir -Force) } catch { Fail ('Nu pot crea folderul: ' + (To-Ascii $InstDir)) (To-Ascii $_.Exception.Message) }
  Res (To-Ascii $InstDir)

  Step 'Copiez scriptul'
  Work @('Copiez vipasai.cmd') 350
  try { Copy-Item -LiteralPath $staged -Destination $InstFile -Force } catch { Fail ('Nu pot copia scriptul in ' + (To-Ascii $InstDir)) (To-Ascii $_.Exception.Message) }
  try { Unblock-File -LiteralPath $InstFile -ErrorAction SilentlyContinue } catch {}
  Bar 'copiez si verific'
  $okHash = $true
  try { $okHash = ((Get-FileHash -LiteralPath $staged -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $InstFile -Algorithm SHA256).Hash) } catch {}
  try { Remove-Item -LiteralPath $staged -Force -ErrorAction SilentlyContinue } catch {}
  if (-not $okHash) { Fail 'Copia nu este identica cu originalul.' 'Incearca din nou.' }
  Res 'copiat si verificat (SHA-256)'

  Step 'Adaug comanda in PATH'
  Work @('Actualizez PATH-ul')
  if (Path-Has $InstDir) { Res 'folderul era deja in PATH' }
  else {
    $cur = (Get-UserPath).TrimEnd(';')
    $new = $InstDir; if ($cur) { $new = $cur + ';' + $InstDir }
    try { Set-UserPath $new } catch { Fail 'Nu pot modifica PATH-ul utilizatorului.' (To-Ascii $_.Exception.Message) }
    if (-not (Path-Has $InstDir)) { Fail 'PATH-ul nu a fost actualizat.' 'Incearca din nou.' }
    Res 'adaugat in PATH (utilizatorul curent, fara admin)'
  }

  Step 'Verific instalarea'
  Work @('Verific')
  Res 'totul este pregatit'
  Say
  Box @('* ViPasAI a fost instalat!', '',
        ('folder  : ' + $InstDir), 'comanda : vipasai', '',
        'Deschide o fereastra CMD noua si scrie:', '',
        '  vipasai help', '  vipasai C:\cale\caiet.pdf pascal')
  Say
}

function Do-Uninstall {
  if (-not (Test-Path -LiteralPath $InstFile) -and -not (Path-Has $InstDir)) {
    Res 'ViPasAI nu este instalat - nimic de sters.'
    Say
    return
  }
  if ($interactive -and -not $argYes) {
    $c = Choose '? Sigur dezinstalezi ViPasAI?' @('Da, dezinstaleaza', 'Nu, renunta')
    if ($c -ne 0) { Res 'nimic nu a fost schimbat'; Say; return }
  }
  Step 'Sterg scriptul'
  Work @('Sterg vipasai.cmd')
  if (Test-Path -LiteralPath $InstFile) {
    try { Remove-Item -LiteralPath $InstFile -Force } catch { Fail ('Nu pot sterge ' + (To-Ascii $InstFile)) 'Inchide ferestrele in care ruleaza ViPasAI si incearca din nou.' }
    Res 'vipasai.cmd sters'
  } else { Res 'scriptul nu mai exista' }
  try { if ((Test-Path -LiteralPath $InstDir) -and -not (Get-ChildItem -LiteralPath $InstDir -Force)) { Remove-Item -LiteralPath $InstDir -Force; Res 'folder sters' } } catch {}

  Step 'Scot comanda din PATH'
  Work @('Actualizez PATH-ul')
  if (Path-Has $InstDir) {
    $nd = Norm-Dir $InstDir
    $keep = @(); foreach ($p in ((Get-UserPath) -split ';')) { if ($p.Trim() -and (Norm-Dir $p) -ne $nd) { $keep += $p } }
    try { Set-UserPath ($keep -join ';') } catch { Fail 'Nu pot modifica PATH-ul utilizatorului.' (To-Ascii $_.Exception.Message) }
    Res 'scos din PATH'
  } else { Res 'nu era in PATH' }
  Say
  Box @('* ViPasAI a fost dezinstalat.', '',
        'Comanda vipasai nu mai exista in ferestrele CMD noi.',
        'Poti reinstala oricand cu install-vipasai.')
  Say
}

function Show-Help {
  Box @('* ViPasAI - installer', '',
        'install-vipasai             meniu', 'install-vipasai install     instalare', 'install-vipasai uninstall   dezinstalare', 'install-vipasai install online   descarca vipasai.cmd de pe GitHub', '',
        ('Instaleaza in: ' + $InstDir), 'Nu cere drepturi de administrator.', 'Fara vipasai.cmd langa installer, se descarca de pe GitHub.')
  Say
}

# ---------------------------------------------------------------- program
try {
  Show-Banner
  if ($badArg) { Fail ('Argument necunoscut: ' + (To-Ascii $badArg)) 'Scrie: install-vipasai help' }
  if ($action -eq 'help') { Show-Help; return }

  $installed = Test-Path -LiteralPath $InstFile
  $st = 'neinstalat'; if ($installed) { $st = 'instalat' }
  $pth = 'nu'; if (Path-Has $InstDir) { $pth = 'da' }
  if (-not $action) {
    $srcInfo = 'GitHub (se descarca automat)'
    if ((-not $argOnline) -and (Test-Path -LiteralPath $SrcFile -PathType Leaf)) { $srcInfo = $SrcFile }
    Box @('* Instalare ViPasAI', '',
          ('stare  : ' + $st), ('folder : ' + $InstDir), ('PATH   : ' + $pth), ('sursa  : ' + $srcInfo))
    Say
    if (-not $interactive) { Fail 'Nu pot afisa meniul fara tastatura.' 'Foloseste: install-vipasai install   sau   install-vipasai uninstall' }
    $first = 'Instaleaza ViPasAI'
    if ($installed) { $first = 'Reinstaleaza ViPasAI (actualizeaza scriptul)' }
    $c = Choose '? Ce vrei sa faci?' @($first, 'Dezinstaleaza ViPasAI', 'Iesire')
    if ($c -eq 0) { $action = 'install' } elseif ($c -eq 1) { $action = 'uninstall' } else { Res 'la revedere!'; Say; return }
  }
  if ($action -eq 'install') { Do-Install } else { Do-Uninstall }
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
  if ($env:VP_DBL -and $interactive) {
    Say 'Apasa orice tasta pentru a inchide...' $DIM
    try { [void][Console]::ReadKey($true) } catch {}
  }
  if ($ansi) { try { [Console]::Write($ESC + '[?25h' + $ESC + '[0m') } catch {} }
  if ($oldEnc) { try { [Console]::OutputEncoding = $oldEnc } catch {} }
}
exit $script:ec