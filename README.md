<div align="center">

#  ViPasAI

**PDF cu exerciții → cod Pascal sau C, direct din linia de comandă.**



</div>

---

## Ce face

Îi dai un PDF cu exerciții. ViPasAI le găsește, tu alegi unul, iar programul complet apare în CMD și se salvează lângă PDF, gata de compilat.

## Instalare

Deschide **CMD** și rulează (înlocuiește `USER/REPO` cu linkul acestui repo):

```
curl -L -o "%TEMP%\vp_install.cmd" https://raw.githubusercontent.com/USER/REPO/main/install.cmd && "%TEMP%\vp_install.cmd" https://github.com/USER/REPO
```

Apoi deschide o fereastră CMD **nouă**.

## Folosire

```
vipasai C:\cale\caiet.pdf
```

Scriptul îți arată exercițiile găsite și te întreabă numărul și limbajul (`pascal` sau `c`).

Totul într-o singură linie:

```
vipasai C:\cale\caiet.pdf pascal 3
vipasai C:\cale\caiet.pdf c 3
```

> Dacă în cale sunt spații, pune-o între ghilimele: `vipasai "C:\Caiete mele\ex.pdf"`

Rezultatul se salvează lângă PDF, de exemplu `caiet_ex3.pas` sau `caiet_ex3.c`.

## Cerințe

- Windows 10 / 11
- Conexiune la internet

Nu trebuie să instalezi nimic altceva.

## Fișiere

| Fișier | Rol |
|---|---|
| `vipasai.cmd` | programul |
| `install.cmd` | instalează programul și îl adaugă în PATH |
