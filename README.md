<div align="center">

#  ViPasAI

**PDF cu exerciții → cod Pascal sau C, direct din linia de comandă.**



</div>

---

## Ce face

Îi dai un PDF cu exerciții. ViPasAI le găsește, tu alegi unul, iar programul complet apare în CMD și se salvează lângă PDF, gata de compilat.

## Instalare

Deschide **CMD** și rulează:

```
curl -fsSL -o "%TEMP%\vp_install.cmd" https://raw.githubusercontent.com/victorrosca89/vipasai/main/install.cmd && call "%TEMP%\vp_install.cmd"
```

Installer-ul descarcă singur `vipasai.cmd` de pe GitHub (dacă nu este lângă el) și îl adaugă în PATH. Apoi deschide o fereastră CMD **nouă**.

## Folosire

```
vipasai C:\cale\caiet.pdf
```

Scriptul citește PDF-ul, îți arată exercițiile (alegi cu săgețile) și te întreabă limbajul (`pascal` sau `c`). Cât timp gândește, vezi o animație, apoi codul apare direct în CMD.

Totul într-o singură linie, în orice ordine:

```
vipasai C:\cale\caiet.pdf pascal
vipasai C:\cale\caiet.pdf c 3
```

- `pascal` / `c` - limbajul
- un număr - exercițiul (dacă PDF-ul are unul singur, se alege automat)
- `nocopy` - oprește copierea automată (altfel, la final, tot codul se copiază singur în clipboard, gata de lipit cu `Ctrl+V`)

> Calea poate avea spații și paranteze, nu ai nevoie de ghilimele.

Rezultatul se salvează lângă PDF, de exemplu `caiet_ex3.pas` sau `caiet_ex3.c`.

## Cerințe

- Windows 10 / 11
- Conexiune la internet
- Recomandat: Windows Terminal (merge și în CMD clasic; `set VIPASAI_PLAIN=1` oprește culorile)

Nu trebuie să instalezi nimic altceva.

## Fișiere

| Fișier | Rol |
|---|---|
| `vipasai.cmd` | programul |
| `install.cmd` | instalează programul și îl adaugă în PATH |
