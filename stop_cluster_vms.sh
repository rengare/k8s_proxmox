#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -f "$ROOT_DIR/.env" ]]; then
  echo "Missing $ROOT_DIR/.env"
  exit 1
fi

source "$ROOT_DIR/.env"

: "${SSH_PRIVATE_KEY:?Set SSH_PRIVATE_KEY in .env}"
: "${TF_VAR_proxmox_endpoint:?Set TF_VAR_proxmox_endpoint in .env}"
: "${TF_VAR_proxmox_token:?Set TF_VAR_proxmox_token in .env}"

PROXMOX_NODE="${PROXMOX_NODE:-arcdesk}"
VM_ID_BASE="${VM_ID_BASE:-8210}"
CONTROL_IP="${CONTROL_PLANE_IP:-192.168.8.210}"
WORKER_CSV="${K3S_WORKER_IPS:-192.168.8.211,192.168.8.212}"

IFS=',' read -r -a WORKERS <<< "$WORKER_CSV"

ALL_HOSTS=("$CONTROL_IP")
for ip in "${WORKERS[@]}"; do
  ip_trimmed="$(printf '%s' "$ip" | xargs)"
  if [[ -n "$ip_trimmed" ]]; then
    ALL_HOSTS+=("$ip_trimmed")
  fi
done

echo "Stopping k3s services on reachable nodes..."
for host in "${ALL_HOSTS[@]}"; do
  if ssh -i "$SSH_PRIVATE_KEY" -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new "ubuntu@$host" "sudo systemctl stop k3s k3s-agent || true" >/dev/null 2>&1; then
    echo "- Stopped k3s on $host"
  else
    echo "- Skipped $host (unreachable or already stopped)"
  fi
done

ENDPOINT="${TF_VAR_proxmox_endpoint%/}"

echo "Requesting graceful VM shutdown via Proxmox API..."
TOTAL_VMS=$((1 + ${#WORKERS[@]}))
for ((i=0; i<TOTAL_VMS; i++)); do
  vm_id=$((VM_ID_BASE + i))
  curl -sk -X POST \
    -K <(printf 'header = "Authorization: PVEAPIToken=%s"\n' "$TF_VAR_proxmox_token") \
    "$ENDPOINT/api2/json/nodes/$PROXMOX_NODE/qemu/$vm_id/status/shutdown" >/dev/null || true
  echo "- Shutdown requested for VM $vm_id"
done

echo "Done. VMs are shutting down gracefully."
