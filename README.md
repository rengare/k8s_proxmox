# Homelab Bootstrap (OpenTofu + Ansible)

## 1) Load environment

```bash
source .env
```

Set cluster IPs in `.env`:

- `CONTROL_PLANE_IP`
- `K3S_WORKER_IPS` (comma-separated)

Setup scripts derive `TF_VAR_control_plane_ip` and `TF_VAR_worker_ips` automatically from those values, and generate inventory via `scripts/generate-inventory.sh`.

Secrets are not hardcoded in Kubernetes manifests; they are injected from `.env` during `platform.yml`.
Required secret env vars:

- `ARGOCD_ADMIN_PASSWORD`
- `GRAFANA_ADMIN_PASSWORD`
- `KEYCLOAK_ADMIN_PASSWORD`
- `KEYCLOAK_DB_PASSWORD`
- `KEYCLOAK_ADMIN` (optional, default `admin`)
- `OAUTH2_PROXY_CLIENT_ID` (optional, default `oauth2-proxy`)
- `KEYCLOAK_OAUTH2_PROXY_CLIENT_SECRET`
- `OAUTH2_PROXY_COOKIE_SECRET`

## 2) Configure OpenTofu

```bash
cp tofu/terraform.tfvars.example tofu/terraform.tfvars
# edit tofu/terraform.tfvars and set vm_template_id/proxmox_node/storage if needed
```

## 3) Provision VMs

```bash
cd tofu
tofu init
tofu plan
tofu apply
```

This creates:
- `k3s-control-1` -> `192.168.8.210`
- `k3s-worker-1` -> `192.168.8.211`
- `k3s-worker-2` -> `192.168.8.212`

With DNS `192.168.8.1`, gateway `192.168.8.1`, subnet `/24`.

## 4) Bootstrap with Ansible

```bash
cd ansible
ansible-playbook playbooks/preflight.yml
ansible-playbook playbooks/bootstrap.yml
```

This first-step playbook only prepares base packages and guest agent.

## 5) Create k3s cluster

```bash
cd ansible
ansible-playbook playbooks/preflight.yml
ansible-playbook playbooks/cluster.yml
```

## 6) Deploy platform with Kustomize

```bash
cd ansible
ansible-playbook playbooks/platform.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
```

Optional Argo CD password override:

```bash
export ARGOCD_ADMIN_PASSWORD='your-strong-password'
cd ansible
ansible-playbook playbooks/platform.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
```

If `ARGOCD_ADMIN_PASSWORD` is not set, the playbook prints a command for retrieving the generated initial admin password manually.

## 7) Export kubeconfig for k9s on laptop

```bash
cd ansible
ansible-playbook playbooks/kubeconfig.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
KUBECONFIG=~/.kube/config-k3s-homelab k9s
```

## 8) Stop cluster and VMs

```bash
./stop_cluster_vms.sh
```

This stops k3s services first (when reachable), then requests graceful VM shutdown through Proxmox API.

Exposed hostnames (point DNS to `192.168.8.210`):
- `nginx.k3s.home.arpa`
- `argocd.k3s.home.arpa`
- `grafana.k3s.home.arpa`
- `kiali.k3s.home.arpa`
- `prometheus.k3s.home.arpa`
- `alertmanager.k3s.home.arpa`
