# Fra håndskrift til slektstre

Statisk nettsted for slekt.teinum.no. Innhold og metodevisning ligger i
`src/pages/index.astro`. Kystmotivet er en KI-generert illustrasjon.
Bruk bare materiale som er gjennomgått for offentlig publisering. Ingen
tilgang til private slektsrepoer er nødvendig.

## Lokal utvikling

Bruk Node.js 24. Kjør `npm ci` og `npm run dev`. For å teste produksjonsbygget,
kjør `npm run build` og deretter `npm run preview`.

## Publisering på cPanel

1. Kjør `npm run build` eller hent artefakten slekt-cpanel fra et vellykket
   bygg på main under Actions.
2. Finn dokumentroten for akkurat slekt.teinum.no under Domains i cPanel.
   Ta vare på eventuelle eksisterende filer.
3. Last opp innholdet i dist/ eller pakk ut artefakten i dokumentroten
   via File Manager. index.html, _astro/, tre.svg og kyst.webp skal ligge
   direkte der. Fjern eventuell opplastet ZIP etter utpakking.
4. Kontroller HTTPS, illustrasjon, meny, metodevalg og kildelenker på mobil og PC.

Arbeidsflyten bygger kun en ZIP. Den endrer ingenting på webhotellet.
