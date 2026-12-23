#!/usr/bin/env bash
# Setter GitHub Actions-variabler og -secrets for deploy av slekt.teinum.no.
# Ingen hemmeligheter skrives til terminalen: verdiene leses fra filer og sendes via stdin.
#
# Bruk:
#   gh auth login            # om nødvendig
#   .github/scripts/configure-github.sh /home/web6178/slekt.teinum.no
#
# Miljøvariabler (valgfrie):
#   DEPLOY_KEY   privat deploy-nøkkel (standard ~/.ssh/slekt_teinum_deploy_ed25519)
#   KNOWN_HOSTS  fil med serverens hostnøkler (standard ~/.ssh/slekt_teinum_known_hosts)
set -euo pipefail

REPO="mteinum/slekt.teinum.no"
DEPLOY_PATH="${1:-}"
DEPLOY_KEY="${DEPLOY_KEY:-$HOME/.ssh/slekt_teinum_deploy_ed25519}"
KNOWN_HOSTS="${KNOWN_HOSTS:-$HOME/.ssh/slekt_teinum_known_hosts}"
here="$(cd "$(dirname "$0")" && pwd)"

[[ -n "$DEPLOY_PATH" ]] || { echo "Oppgi bekreftet dokumentrot som første argument." >&2; exit 1; }
bash "$here/validate-deploy-path.sh" "$DEPLOY_PATH" web6178
[[ -r "$DEPLOY_KEY" ]] || { echo "Finner ikke $DEPLOY_KEY" >&2; exit 1; }
[[ -r "$KNOWN_HOSTS" ]] || { echo "Finner ikke $KNOWN_HOSTS" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "gh er ikke innlogget. Kjør: gh auth login" >&2; exit 1; }

gh variable set CPANEL_HOST --repo "$REPO" --body backend08.cpanel.center
gh variable set CPANEL_USERNAME --repo "$REPO" --body web6178
gh variable set CPANEL_DEPLOY_PATH --repo "$REPO" --body "$DEPLOY_PATH"

gh secret set CPANEL_SSH_KEY --repo "$REPO" < "$DEPLOY_KEY"
gh secret set CPANEL_KNOWN_HOSTS --repo "$REPO" < "$KNOWN_HOSTS"
# Den dedikerte deploy-nøkkelen har ikke passphrase, så CPANEL_PASSWORD trengs ikke.
# Bruker du en nøkkel med passphrase: gh secret set CPANEL_PASSWORD --repo "$REPO"

echo
gh variable list --repo "$REPO"
gh secret list --repo "$REPO"
