#!/usr/bin/env bash
# Avviser alle deploy-stier som ikke er den bekreftede dokumentroten for slekt.teinum.no.
#
# Bruk: validate-deploy-path.sh <deploy-path> <cpanel-username>
#
# Eneste godkjente form er /home<N>/<bruker>/slekt.teinum.no (cPanels standard for
# nye domener, utenfor public_html). Alt i eller under public_html avvises, fordi
# teinum.no publiserer til public_html/ med rsync --delete. Skal dokumentroten endres,
# må denne filen endres i en pull request, ikke bare GitHub-variabelen.
set -euo pipefail

path="${1-}"
user="${2-}"
die() { echo "::error::Ugyldig CPANEL_DEPLOY_PATH: $*"; exit 1; }

[[ -n "$user" ]] || die "CPANEL_USERNAME mangler"
[[ "$user" =~ ^[a-z][a-z0-9_]{0,31}$ ]] || die "CPANEL_USERNAME har uventet format"
[[ -n "$path" ]] || die "stien er tom"
[[ "$path" =~ ^[A-Za-z0-9._/-]+$ ]] || die "stien inneholder ulovlige tegn"
[[ "$path" == /* ]] || die "stien må være absolutt"
[[ "$path" != */ ]] || die "stien skal ikke slutte med /"
[[ "$path" != *//* ]] || die "stien inneholder //"
case "/$path/" in */./*|*/../*) die "stien inneholder . eller .." ;; esac
[[ "$path" != "/" ]] || die "/ er ikke tillatt"
[[ ! "$path" =~ ^/home[0-9]*/[^/]+$ ]] || die "hjemmekatalogen er ikke tillatt"
[[ "$path" != *public_html* ]] || die "stier i eller under public_html er ikke tillatt"
[[ "$path" != *www* ]] || die "stier i eller under www er ikke tillatt"
[[ "$path" =~ ^/home[0-9]*/${user}/slekt\.teinum\.no$ ]] \
	|| die "stien er ikke bekreftet dokumentrot for slekt.teinum.no (forventet /home<N>/${user}/slekt.teinum.no)"

echo "Deploy-sti godkjent: $path"
