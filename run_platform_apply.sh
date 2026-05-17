#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$ROOT_DIR/.env"

: "${SSH_PRIVATE_KEY:?Set SSH_PRIVATE_KEY in .env}"

if [[ -n "${CONTROL_PLANE_IP:-}" && -z "${TF_VAR_control_plane_ip:-}" ]]; then
  export TF_VAR_control_plane_ip="$CONTROL_PLANE_IP"
fi

if [[ -n "${K3S_WORKER_IPS:-}" && -z "${TF_VAR_worker_ips:-}" ]]; then
  export TF_VAR_worker_ips="$(python3 - <<'PY'
import json, os
ips = [x.strip() for x in os.environ.get('K3S_WORKER_IPS', '').split(',') if x.strip()]
print(json.dumps(ips))
PY
)"
fi

bash "$ROOT_DIR/scripts/generate-inventory.sh"

cd "$ROOT_DIR/ansible"
ansible-playbook playbooks/platform.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
