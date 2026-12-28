# ElectroRank – starter projektu

Pierwsza wersja portalu rankingowego zbudowana w Astro, z własnym responsywnym CSS.

## Wymagania
- Node.js w wersji LTS
- npm

## Uruchomienie lokalne
1. Rozpakuj ZIP.
2. Otwórz folder projektu w Visual Studio Code.
3. W terminalu wykonaj:

```bash
npm install
npm run dev
```

4. Otwórz adres pokazany w terminalu (zwykle http://localhost:4321).

## Budowanie wersji produkcyjnej
```bash
npm run build
npm run preview
```

Gotowa strona zostanie wygenerowana do folderu `dist/`.

## Ważne przed publikacją
- Zmień `site` w `astro.config.mjs` na docelowy adres domeny.
- Dodaj prawdziwe dane kontaktowe i politykę prywatności.
- Uzupełnij rankingi rzetelnymi kryteriami i źródłami.
- Wstaw wyłącznie wygenerowane dla Twojego konta linki afiliacyjne Media Expert.
- Sprawdź aktualny regulamin programu partnerskiego, zasady oznaczania reklam i zasady wykorzystania zdjęć oraz opisów produktów.
- Nie publikuj przykładowych cen ani nieaktualnych informacji o dostępności.

## Struktura
- `src/pages/index.astro` – strona główna
- `src/layouts/BaseLayout.astro` – wspólny układ strony
- `src/styles/global.css` – wygląd i responsywność
- `public/` – miejsce na własne grafiki i favicony
