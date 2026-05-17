#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_FILE="${1:-$HOME/.k3s-home-arpa-root-ca.crt}"

source "$ROOT_DIR/.env"

: "${SSH_PRIVATE_KEY:?Set SSH_PRIVATE_KEY in .env}"

CERT_B64="$({
  ssh \
    -i "$SSH_PRIVATE_KEY" \
    -o BatchMode=yes \
    -o StrictHostKeyChecking=accept-new \
    ubuntu@192.168.8.210 \
    "sudo kubectl -n cert-manager get secret k3s-home-arpa-root-ca -o jsonpath='{.data.tls\\.crt}'"
} | tr -d '\n')"

if [[ -z "$CERT_B64" ]]; then
  echo "Failed to read root CA secret from cluster"
  exit 1
fi

printf '%s' "$CERT_B64" | base64 -d >"$OUT_FILE"

echo "Exported root CA to: $OUT_FILE"
