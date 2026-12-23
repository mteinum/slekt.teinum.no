#!/usr/bin/env bash
# Kjøres på serveren via `ssh ... bash -s -- <deploy-path> < remote-preflight.sh`.
# Bekrefter at målkatalogen er en ekte katalog i hjemmeområdet og ikke peker inn i
# hovednettstedet eller andre kataloger via symlenker.
set -euo pipefail

target="${1-}"
fail() { echo "PREFLIGHT FEIL: $*" >&2; exit 1; }

[[ -n "$target" ]] || fail "ingen sti oppgitt"
[[ -d "$target" ]] || fail "$target finnes ikke eller er ikke en katalog"
[[ ! -L "$target" ]] || fail "$target er en symlenke"

real="$(cd "$target" && pwd -P)"
home_real="$(cd "$HOME" && pwd -P)"
[[ "$real" == "$target" ]] || fail "$target løses til $real"
[[ "$(dirname "$real")" == "$home_real" ]] || fail "$real ligger ikke direkte i hjemmekatalogen"

if [[ -d "$HOME/public_html" ]]; then
	ph="$(cd "$HOME/public_html" && pwd -P)"
	case "$real/" in "$ph"/*) fail "$real ligger i public_html" ;; esac
	case "$ph/" in "$real"/*) fail "public_html ligger i $real" ;; esac
fi

[[ -w "$real" ]] || fail "$real er ikke skrivbar"
[[ "$(stat -c %U "$real" 2>/dev/null || stat -f %Su "$real")" == "$(id -un)" ]] || fail "$real eies ikke av $(id -un)"

# Innholdet skal se ut som slekt.teinum.no eller være tomt (første deploy).
for marker in wp-config.php configuration.php artisan; do
	[[ ! -e "$real/$marker" ]] || fail "$real inneholder $marker, som tyder på et annet nettsted"
done

echo "Preflight OK: $real ($(find "$real" -mindepth 1 -maxdepth 1 | wc -l) elementer på toppnivå)"
