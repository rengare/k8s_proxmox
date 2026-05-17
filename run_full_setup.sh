#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -f "$ROOT_DIR/.env" ]]; then
  echo "Missing $ROOT_DIR/.env"
  exit 1
fi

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

if ! ssh-add -l >/dev/null 2>&1; then
  eval "$(ssh-agent -s)" >/dev/null
fi

if ! ssh-add -L 2>/dev/null | grep -q "k3s-homelab-proxmox"; then
  ssh-add "$HOME/.ssh/proxmox_admin" >/dev/null
fi

echo "[1/4] Recreate VMs with OpenTofu"
(
  cd "$ROOT_DIR/tofu"
  tofu destroy -auto-approve -parallelism=1
  tofu apply -auto-approve -parallelism=1
)

echo "[2/4] Bootstrap and create k3s cluster"
(
  cd "$ROOT_DIR/ansible"
  ansible-playbook playbooks/preflight.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
  ansible-playbook playbooks/bootstrap.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
  ansible-playbook playbooks/cluster.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
)

echo "[3/4] Deploy platform (Istio + ArgoCD + Grafana + NGINX)"
(
  cd "$ROOT_DIR/ansible"
  ansible-playbook playbooks/platform.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
)

echo "[4/4] Export kubeconfig for k9s"
(
  cd "$ROOT_DIR/ansible"
  ansible-playbook playbooks/kubeconfig.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
)

echo "Done. Launch k9s with: KUBECONFIG=~/.kube/config-k3s-homelab k9s"
