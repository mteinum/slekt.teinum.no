#!/usr/bin/env bash
# Smoke-test av publisert nettsted mot bygget som nettopp ble deployet.
#
# Bruk: smoke-test.sh [dist-katalog] [forventet commit]
#   BASE_URL           standard https://slekt.teinum.no
#   REQUIRE_CLOUDFLARE 1 (standard) krever CF-Ray og server: cloudflare
#   WAIT_SECONDS       hvor lenge vi venter på at nytt bygg er synlig (standard 120)
set -uo pipefail

DIST="${1:-dist}"
EXPECTED_COMMIT="${2:-}"
BASE_URL="${BASE_URL:-https://slekt.teinum.no}"
HOST="${BASE_URL#https://}"
REQUIRE_CLOUDFLARE="${REQUIRE_CLOUDFLARE:-1}"
WAIT_SECONDS="${WAIT_SECONDS:-120}"
UA="slekt-teinum-smoke-test/1.0"
fail=0

ok()   { echo "  ok   $*"; }
bad()  { echo "::error::$*"; echo "  FEIL $*"; fail=1; }
hdr()  { curl -sS -A "$UA" -o /dev/null -D - --max-time 20 "$@" | tr -d '\r'; }
code() { curl -sS -A "$UA" -o /dev/null -w '%{http_code}' --max-time 20 "$@"; }

echo "Smoke-test av $BASE_URL"

# 1. Vent til nytt bygg er synlig (version.json caches ikke).
if [[ -n "$EXPECTED_COMMIT" ]]; then
	deadline=$((SECONDS + WAIT_SECONDS)); live=""
	while (( SECONDS < deadline )); do
		live="$(curl -sS -A "$UA" --max-time 15 "$BASE_URL/version.json?t=$(date +%s)" | sed -nE 's/.*"commit":"([^"]+)".*/\1/p')"
		[[ "$live" == "$EXPECTED_COMMIT" ]] && break
		sleep 5
	done
	[[ "$live" == "$EXPECTED_COMMIT" ]] && ok "version.json viser commit $EXPECTED_COMMIT" \
		|| bad "version.json viser '$live', forventet $EXPECTED_COMMIT"
fi

# 2. Forside, TLS, Cloudflare.
h="$(hdr "$BASE_URL/")"
status="$(head -1 <<<"$h" | awk '{print $2}')"
[[ "$status" == 200 ]] && ok "GET / gir 200" || bad "GET / gir $status"
if [[ "$REQUIRE_CLOUDFLARE" == 1 ]]; then
	grep -qi '^cf-ray:' <<<"$h" && ok "CF-Ray-header finnes" || bad "CF-Ray-header mangler (Cloudflare-proxy ikke aktiv?)"
	grep -qi '^server: cloudflare' <<<"$h" && ok "server: cloudflare" || bad "Svar kommer ikke via Cloudflare"
fi
grep -qi '^content-type: text/html' <<<"$h" && ok "HTML har riktig Content-Type" || bad "Feil Content-Type for /"
grep -qiE '^cache-control:.*(no-cache|no-store|max-age=0)' <<<"$h" && ok "HTML caches ikke aggressivt" || bad "HTML mangler no-cache"

# curl verifiserer sertifikatkjeden som standard. Sjekk også gjenværende levetid.
not_after="$(echo | openssl s_client -connect "$HOST:443" -servername "$HOST" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)"
if [[ -n "$not_after" ]]; then
	days=$(( ($(date -d "$not_after" +%s) - $(date +%s)) / 86400 ))
	(( days > 7 )) && ok "TLS-sertifikat gyldig ($days dager igjen)" || bad "TLS-sertifikat utløper om $days dager"
else
	bad "Kunne ikke lese TLS-sertifikat"
fi

# 3. HTTP -> HTTPS og ingen redirect-looper.
loc="$(hdr "http://$HOST/" | grep -i '^location:' | awk '{print $2}')"
[[ "$loc" == "https://$HOST/" ]] && ok "HTTP videresendes til HTTPS" || bad "HTTP videresendes til '$loc'"
final="$(curl -sS -A "$UA" -o /dev/null -L --max-redirs 5 -w '%{http_code} %{num_redirects}' --max-time 30 "http://$HOST/")"
[[ "${final%% *}" == 200 ]] && ok "Ingen redirect-loop (${final##* } redirect)" || bad "Redirect-kjede ender med $final"

# 4. Live HTML samsvarer med bygget: alle hash-baserte ressurser i bygget skal være referert.
live_html="$(curl -sS -A "$UA" --max-time 20 "$BASE_URL/?t=$(date +%s)")"
while IFS= read -r ref; do
	grep -qF "$ref" <<<"$live_html" || bad "Live HTML mangler referanse til $ref (gammelt bygg?)"
done < <(grep -oE '/_astro/[^"]+' "$DIST/index.html" | sort -u)
grep -qF '<link rel="canonical" href="https://slekt.teinum.no/"' <<<"$live_html" && ok "Canonical-URL korrekt" || bad "Canonical-URL mangler"

# 5. Alle publiserte filer lastes med riktig MIME-type.
expect_type() {
	case "$1" in
		*.css) echo text/css ;; *.js) echo javascript ;; *.woff2) echo font/woff2 ;;
		*.svg) echo image/svg+xml ;; *.webp) echo image/webp ;; *.xml) echo xml ;;
		*.txt) echo text/plain ;; *.json) echo application/json ;; *.html) echo text/html ;;
		*) echo "" ;;
	esac
}
checked=0
while IFS= read -r file; do
	rel="${file#"$DIST"}"
	[[ "$(basename "$rel")" == .htaccess ]] && continue
	[[ "$rel" == /404.html ]] && continue
	url="$BASE_URL$rel"
	out="$(curl -sS -A "$UA" -o /dev/null -w '%{http_code} %{content_type}' --max-time 20 "$url")"
	want="$(expect_type "$rel")"
	if [[ "${out%% *}" != 200 ]]; then bad "$rel gir ${out%% *}"
	elif [[ -n "$want" && "${out#* }" != *"$want"* ]]; then bad "$rel har Content-Type '${out#* }', forventet $want"
	fi
	checked=$((checked + 1))
done < <(find "$DIST" -type f | sort)
ok "$checked publiserte filer kontrollert (status og MIME-type)"

# 6. Langtidscache for hash-baserte ressurser, ingen tilgang til .htaccess.
css="$(cd "$DIST" && ls _astro/*.css | head -1)"
grep -qi '^cache-control:.*immutable' <<<"$(hdr "$BASE_URL/$css")" && ok "_astro/ caches langsiktig (immutable)" || bad "_astro/ mangler immutable Cache-Control"
c="$(code "$BASE_URL/.htaccess")"; [[ "$c" == 403 || "$c" == 404 ]] && ok ".htaccess er ikke tilgjengelig ($c)" || bad ".htaccess gir $c"

# 7. 404-side.
c="$(code "$BASE_URL/finnes-ikke-$(date +%s)")"
[[ "$c" == 404 ]] && ok "Ukjent side gir 404" || bad "Ukjent side gir $c"
curl -sS -A "$UA" --max-time 20 "$BASE_URL/finnes-ikke" | grep -q 'hull i kildene' && ok "Egen 404-side vises" || bad "Egen 404-side vises ikke"

# 8. Hovednettstedet er upåvirket.
c="$(code -L --max-redirs 5 https://teinum.no/)"
[[ "$c" == 200 ]] && ok "teinum.no svarer 200" || bad "teinum.no svarer $c"

if (( fail )); then echo "Smoke-test FEILET"; exit 1; fi
echo "Smoke-test OK"
