# Fra håndskrift til slektstre

Statisk nettsted for [slekt.teinum.no](https://slekt.teinum.no), bygget med Astro.
Begge språk bruker `src/components/Home.astro` og `src/layouts/Base.astro`.
Kystmotivet er en KI-generert illustrasjon.
Bruk bare materiale som er gjennomgått for offentlig publisering.
Ingen tilgang til private slektsrepoer er nødvendig.

## Språk

Rediger de norske tekstene i `src/i18n/nb.ts` og de engelske i `src/i18n/en.ts`.
Begge språk har de samme tekstnøklene. Bilder, kildelenker, transkripsjonen av
brevet og kommandoer ligger i de delte komponentene.

På `/` velges det første støttede språket i nettleserens prioriterte liste.
`nb`, `nn` og `no` viser bokmål. `en` og lister uten treff gir engelsk på `/en/`.
Et valg i toppmenyen lagres i `localStorage` under `slekt.language` og går foran
nettleserens innstilling. Språkbytte bevarer seksjonslenker som `#studier`.
Direktelenker til `/en/` åpner alltid på engelsk. Uten JavaScript viser `/`
den norske siden, og leseren kan fortsatt bytte språk via lenkene i menyen.

## Lokal utvikling

Krever Node.js 24 (se `.nvmrc`).

```sh
npm ci
npm run dev        # http://localhost:4321
npm run build      # produksjonsbygg i dist/
npm run preview    # server dist/ lokalt
bash .github/scripts/validate-dist.sh dist   # samme kontroll som i CI
```

Produksjonsfiler som genereres ved bygg:

| Fil | Kilde |
| --- | --- |
| `index.html`, `en/index.html`, `404.html` | `src/pages/*.astro` |
| `robots.txt`, `sitemap.xml` | `src/pages/*.ts` (bruker `site` fra `astro.config.mjs`) |
| `version.json` | commit og byggetid, brukes av smoke-testen |
| `.htaccess` | `public/.htaccess`: 404, MIME-typer, komprimering, cache- og sikkerhetsheadere |
| `_astro/.htaccess` | `public/_astro/.htaccess`: ett års `immutable`-cache for hash-baserte filer |

## CI/CD-arkitektur

```
PR mot main ──► build (npm ci, build, validering, artefakt)
push til main ─► build ──► deploy (GitHub-miljø "production")
manuell kjøring fra main ─┘     │
                                ├─ valider dist/, CPANEL_HOST og deploy-sti
                                ├─ SSH: pinnet hostnøkkel, ssh-agent
                                ├─ preflight på serveren (ekte katalog, ikke public_html)
                                ├─ rsync --dry-run + kontroll av alle slettinger
                                ├─ rsync over SSH til dokumentroten
                                └─ smoke-test via Cloudflare
```

Workflowen ligger i `.github/workflows/build.yml`. Skriptene ligger i `.github/scripts/`.

- **Pull requests** bygger og validerer, men har aldri tilgang til deploy.
- **Push til main** bygger, validerer og publiserer.
- **workflow_dispatch** fra main publiserer på nytt. Valget `dry_run` viser bare
  hva rsync ville gjort.
- **Concurrency** sørger for at bare én produksjonsdeploy kjører om gangen.
- **Rettigheter:** `permissions: {}` på toppnivå og kun `contents: read` per jobb.
  Actions er pinnet til commit-SHA.

### Sikkerhetsvern ved deploy

1. `validate-deploy-path.sh` godtar bare `/home<N>/<CPANEL_USERNAME>/slekt.teinum.no`.
   Den avviser blant annet tom sti, `/`, hjemmekatalogen, alt med `public_html` eller
   `www`, `..` og spesialtegn. Skal dokumentroten flyttes, må skriptet endres via PR.
2. `remote-preflight.sh` kjører på serveren og bekrefter at målet er en ekte katalog
   direkte i hjemmekatalogen. Den sjekker at målet ikke er en symlenke, ikke ligger
   i `public_html` og ikke inneholder tegn på et annet nettsted.
3. Hostnøkkelen hentes fra `CPANEL_KNOWN_HOSTS` og må stemme med fingerprintene i
   workflowen. Det er ingen `ssh-keyscan` eller `StrictHostKeyChecking=no` ved deploy.
4. rsync kjøres alltid først som dry-run. Deploy stopper hvis det planlegges sletting
   av filer som ikke ser ut som Astro-output, eller av flere enn `max_deletions`
   (standard 25) filer.
5. `.well-known/`, `cgi-bin/`, `.user.ini`, `php.ini`, `error_log`, `.htpasswd`,
   `.ftpquota`, `.cpanel*` og `.cagefs/` sendes aldri og slettes aldri.
6. `CPANEL_HOST` kan ikke være et `teinum.no`-navn. SSH går direkte til serveren,
   ikke via Cloudflare.
7. Forbigående nettverksfeil gir nye forsøk. SSH prøver selv å koble til tre
   ganger (`ConnectionAttempts`). I tillegg kjøres preflight, dry-run og rsync
   gjennom `.github/scripts/retry.sh`: opptil fire forsøk med 10, 20 og 40 sekunders
   pause. Det gjelder bare tilkoblingsfeil (ssh 255 og rsync 5, 10, 12, 30, 35).
   En avvist preflight eller slettevakt stopper deployen med en gang.
8. rsync bruker `--checksum`, så bare filer med endret innhold overføres.

## Secrets og variables

Settes under *Settings → Secrets and variables → Actions* i `mteinum/slekt.teinum.no`.

| Type | Navn | Verdi |
| --- | --- | --- |
| Variable | `CPANEL_HOST` | `backend08.cpanel.center` (direkte SSH-adresse) |
| Variable | `CPANEL_USERNAME` | cPanel-brukeren (`web6178`) |
| Variable | `CPANEL_DEPLOY_PATH` | bekreftet dokumentrot, f.eks. `/home/web6178/slekt.teinum.no` |
| Secret | `CPANEL_SSH_KEY` | privat deploy-nøkkel (OpenSSH-format) |
| Secret | `CPANEL_KNOWN_HOSTS` | `known_hosts`-linjer for `CPANEL_HOST` |
| Secret | `CPANEL_PASSWORD` | valgfri, kun passphrase for nøkkelen |

Alt kan settes i én operasjon uten å vise hemmeligheter:

```sh
gh auth login
.github/scripts/configure-github.sh /home/web6178/slekt.teinum.no
```

Skriptet leser deploy-nøkkelen fra `~/.ssh/slekt_teinum_deploy_ed25519` og
hostnøklene fra `~/.ssh/slekt_teinum_known_hosts`. Den offentlige delen av
deploy-nøkkelen må være importert og autorisert i cPanel under *SSH Access*.

## Produksjonsdeploy

Merge til `main` utløser bygg, deploy og smoke-test automatisk. Følg kjøringen under
*Actions*. Sammendraget for deploy-jobben viser rsync-planen og eventuelle slettinger.

Smoke-testen kontrollerer blant annet:

- at `version.json` viser riktig commit og `/` gir 200 via Cloudflare (`CF-Ray`);
- gyldig TLS, HTTP→HTTPS og ingen redirect-loop;
- at alle filer i bygget lastes med riktig MIME-type;
- `immutable`-cache for `_astro/` og at `.htaccess` ikke er lesbar;
- egen 404-side og at `teinum.no` fortsatt svarer 200.

## Manuell redeploy

*Actions → Bygg og publiser slekt.teinum.no → Run workflow* med branch `main`.
Kryss av for `dry_run` for å se planen uten å endre noe. Med CLI:

```sh
gh workflow run build.yml --ref main                  # publiser
gh workflow run build.yml --ref main -f dry_run=true  # kun plan
```

## Rollback

- **Anbefalt:** `git revert <commit>` på main via PR. Merge utløser ny deploy av
  forrige innhold.
- **Raskt:** åpne en tidligere vellykket kjøring på main under *Actions* og velg
  *Re-run all jobs*. Den bygger og publiserer den gamle commiten på nytt. Neste push
  til main overskriver igjen.
- **Nødstopp:** deaktiver workflowen (*Actions → … → Disable workflow*). Den
  publiserte versjonen ligger da uendret på serveren.

## Feilsøking

| Symptom | Årsak og tiltak |
| --- | --- |
| `Ugyldig CPANEL_DEPLOY_PATH` | Variabelen mangler eller er ikke `/home<N>/web6178/slekt.teinum.no`. Kontroller dokumentroten i cPanel → *Domains*. |
| `Ukjent hostnøkkel` / `Host key verification failed` | Serverens nøkkel er endret. Kontroller den nye nøkkelen mot leverandøren før `CPANEL_KNOWN_HOSTS` og fingerprintene i workflowen oppdateres. |
| `connect to host … port 22: Connection timed out` | Forbigående nettverksfeil mellom GitHub og webhotellet. Workflowen prøver selv inntil fire ganger. Feiler alle, kjør jobben på nytt med *Re-run failed jobs*. |
| `Permission denied (publickey)` | Deploy-nøkkelen er ikke autorisert i cPanel → *SSH Access*, eller `CPANEL_SSH_KEY` er feil. |
| `PREFLIGHT FEIL` | Målkatalogen finnes ikke, er en symlenke eller ligger feil. Ikke tving deploy. Undersøk dokumentroten først. |
| `rsync vil slette uventede filer` | Noen har lagt filer i dokumentroten. Se listen i jobbsammendraget og flytt filene ut, eller legg dem til som `--exclude`. |
| Smoke-test: `CF-Ray-header mangler` | DNS-recorden for `slekt` er ikke proxiet (oransje sky) i Cloudflare. |
| Smoke-test: gammel commit i `version.json` | Cache eller feil dokumentrot. Sjekk `curl -s https://slekt.teinum.no/version.json`. |
| 404 eller katalogvisning | `.htaccess` mangler i dokumentroten. Den kommer fra `public/.htaccess`, og artefakten må lastes opp med `include-hidden-files`. |

> **Merk:** teinum.no publiserer til `~/public_html/` med `rsync --delete`. Derfor må
> slekt.teinum.no aldri ha dokumentrot i `public_html/`.
