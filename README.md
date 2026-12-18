<div align="center">

```
██╗   ██╗ ██╗ ██████╗   █████╗  ███████╗  █████╗  ██╗
██║   ██║ ██║ ██╔══██╗ ██╔══██╗ ██╔════╝ ██╔══██╗ ██║
██║   ██║ ██║ ██████╔╝ ███████║ ███████╗ ███████║ ██║
╚██╗ ██╔╝ ██║ ██╔═══╝  ██╔══██║ ╚════██║ ██╔══██║ ██║
 ╚████╔╝  ██║ ██║      ██║  ██║ ███████║ ██║  ██║ ██║
  ╚═══╝   ╚═╝ ╚═╝      ╚═╝  ╚═╝ ╚══════╝ ╚═╝  ╚═╝ ╚═╝
```


</div>

---

## Ce face

Îi dai un PDF cu exerciții. ViPasAI le găsește, tu alegi unul (cu săgețile), iar programul complet apare în CMD, se salvează lângă PDF și se copiază în clipboard, gata de compilat.

După ce apare codul, îl poți **modifica** scriind instrucțiuni direct în CMD (de câte ori vrei), sau apeși **ENTER** și treci la **alt PDF**. Totul într-un flux continuu, până închizi fereastra.

## Instalare

```bat
curl -fsSL -o "%TEMP%\vp_install.cmd" https://raw.githubusercontent.com/victorrosca89/vipasai/main/install.cmd && call "%TEMP%\vp_install.cmd"
```

## Folosire

```bat
vipasai C:\cale\caiet.pdf
```

Totul într-o singură linie, în orice ordine:

```bat
vipasai C:\cale\caiet.pdf pascal
vipasai C:\cale\caiet.pdf c 3
vipasai help
```

## Dezinstalare

```bat
install.cmd uninstall
```

## Cerințe

- Windows 10 / 11 (PowerShell și `curl` vin cu Windows)
- Conexiune la internet
- Recomandat: **Windows Terminal** (merge și în CMD clasic)

by Roșca Victor
