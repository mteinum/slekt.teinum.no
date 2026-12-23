#!/usr/bin/env bash
# Gjentar en kommando ved forbigående nettverksfeil mot serveren.
#
# Bruk (i et bash-steg):
#   source .github/scripts/retry.sh
#   retry kommando [argumenter ...]      # også shell-funksjoner
#
# Bare tilkoblingsfeil gir nytt forsøk:
#   255  ssh: tilkobling feilet (timeout, avvist, brutt)
#   5    rsync: feil ved oppstart av protokollen
#   10   rsync: feil i socket-I/O
#   12   rsync: feil i datastrømmen
#   30   rsync: tidsavbrudd ved sending/mottak
#   35   rsync: tidsavbrudd ved venting på daemon
# Alle andre feil, for eksempel avvist preflight eller slettevakt, stopper med en gang.
#
# RETRY_ATTEMPTS (standard 4) og RETRY_DELAY (standard 10 s, dobles per forsøk).

retry() {
	local attempts="${RETRY_ATTEMPTS:-4}" delay="${RETRY_DELAY:-10}" n=1 rc
	while true; do
		"$@" && return 0
		rc=$?
		case "$rc" in
			255|5|10|12|30|35) ;;
			*) return "$rc" ;;
		esac
		if (( n >= attempts )); then
			echo "::error::Ga opp etter $n forsøk (exit $rc): $1"
			return "$rc"
		fi
		echo "::warning::Forsøk $n/$attempts feilet med exit $rc (nettverk). Prøver igjen om ${delay}s."
		sleep "$delay"
		n=$((n + 1))
		delay=$((delay * 2))
	done
}
