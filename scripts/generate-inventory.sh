#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/.env"

CONTROL_IP="${CONTROL_PLANE_IP:-${TF_VAR_control_plane_ip:-192.168.8.210}}"
WORKER_CSV="${K3S_WORKER_IPS:-}"
WORKER_JSON="${TF_VAR_worker_ips:-}"
SSH_KEY="${SSH_PRIVATE_KEY:-$HOME/.ssh/k3s_homelab}"
VM_USER="${VM_USER:-ubuntu}"

python3 - "$ROOT_DIR/ansible/inventory/hosts.yml" "$CONTROL_IP" "$WORKER_CSV" "$WORKER_JSON" "$SSH_KEY" "$VM_USER" <<'PY'
import json
import sys

out, control_ip, worker_csv, worker_json, ssh_key, vm_user = sys.argv[1:7]

workers = []
if worker_csv.strip():
    workers = [x.strip() for x in worker_csv.split(",") if x.strip()]
elif worker_json.strip():
    workers = json.loads(worker_json)
else:
    workers = ["192.168.8.211", "192.168.8.212"]

lines = [
    "all:",
    "  vars:",
    f"    ansible_user: {vm_user}",
    f"    ansible_ssh_private_key_file: \"{ssh_key}\"",
    "  children:",
    "    k3s_control:",
    "      hosts:",
    "        k3s-control-1:",
    f"          ansible_host: {control_ip}",
    "    k3s_workers:",
    "      hosts:",
]

for idx, ip in enumerate(workers, start=1):
    lines.extend([
        f"        k3s-worker-{idx}:",
        f"          ansible_host: {ip}",
    ])

lines.extend([
    "    k3s_cluster:",
    "      children:",
    "        k3s_control:",
    "        k3s_workers:",
])

with open(out, "w", encoding="ascii") as f:
    f.write("\n".join(lines) + "\n")
PY

echo "Generated ansible inventory at $ROOT_DIR/ansible/inventory/hosts.yml"
