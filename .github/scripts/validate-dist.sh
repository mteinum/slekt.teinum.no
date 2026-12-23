#!/usr/bin/env bash
# Kontrollerer at produksjonsbygget i dist/ er komplett før det lastes opp og publiseres.
set -euo pipefail

DIST="${1:-dist}"
fail=0
err() { echo "::error::$*"; fail=1; }

for f in index.html 404.html robots.txt sitemap.xml version.json .htaccess _astro/.htaccess tre.svg kyst.webp; do
	[[ -s "$DIST/$f" ]] || err "Mangler eller tom fil: $DIST/$f"
done

ls "$DIST"/_astro/*.css >/dev/null 2>&1 || err "Ingen CSS i $DIST/_astro/"
ls "$DIST"/_astro/*.woff2 >/dev/null 2>&1 || err "Ingen fonter (woff2) i $DIST/_astro/"

# Alle lokale ressurser som HTML-sidene refererer til må finnes i bygget.
for html in "$DIST"/index.html "$DIST"/404.html; do
	while IFS= read -r ref; do
		path="${ref%%[?#]*}"
		[[ "$path" == "/" || -z "$path" ]] && continue
		[[ -e "$DIST$path" ]] || err "$(basename "$html") refererer til manglende fil: $path"
	done < <(grep -oE '(src|href)="/[^"/][^"]*"' "$html" | sed -E 's/^(src|href)="//; s/"$//' | sort -u)
done

# Fonter refereres fra CSS.
for css in "$DIST"/_astro/*.css; do
	while IFS= read -r ref; do
		[[ -e "$DIST$ref" ]] || err "$(basename "$css") refererer til manglende fil: $ref"
	done < <(grep -oE 'url\(/_astro/[^)]+\)' "$css" | sed -E 's/^url\(//; s/\)$//' | sort -u)
done

grep -q '<link rel="canonical" href="https://slekt.teinum.no/"' "$DIST/index.html" || err "Feil eller manglende canonical-URL i index.html"
grep -q 'Sitemap: https://slekt.teinum.no/sitemap.xml' "$DIST/robots.txt" || err "robots.txt peker ikke til sitemap"

# Ingen filer som ikke skal publiseres.
if find "$DIST" \( -name '*.map' -o -name '.env*' -o -name '.DS_Store' \) | grep -q .; then
	err "dist/ inneholder filer som ikke skal publiseres:"; find "$DIST" \( -name '*.map' -o -name '.env*' -o -name '.DS_Store' \)
fi

if (( fail )); then exit 1; fi
echo "dist/ er komplett: $(find "$DIST" -type f | wc -l | tr -d ' ') filer, $(du -sh "$DIST" | cut -f1)"
