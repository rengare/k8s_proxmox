# Homelab Architecture

## Overview

This repository provisions and configures a 3-node homelab Kubernetes platform on Proxmox using:

- OpenTofu for VM lifecycle
- Ansible for node/bootstrap/platform orchestration
- k3s as Kubernetes distribution
- Istio as ingress and service mesh edge
- cert-manager for wildcard TLS lifecycle
- Keycloak + oauth2-proxy for SSO protection of platform UIs

Target topology:

- `k3s-control-1` (`192.168.8.210`) control-plane
- `k3s-worker-1` (`192.168.8.211`) worker
- `k3s-worker-2` (`192.168.8.212`) worker

## Mermaid Diagram

```mermaid
flowchart TD
    U[User Browser] --> DNS[DNS: *.k3s.home.arpa -> 192.168.8.210]
    DNS --> IGW[Istio Ingress Gateway]

    IGW -->|auth.k3s.home.arpa| KC[Keycloak Service]

    IGW -->|argocd/grafana/kiali/prometheus/alertmanager| OP[oauth2-proxy Services]
    OP -->|OIDC Redirect| KC
    OP --> ARGO[Argo CD]
    OP --> GRAF[Grafana]
    OP --> KIALI[Kiali]
    OP --> PROM[Prometheus]
    OP --> ALRT[Alertmanager]

    IGW -->|nginx.k3s.home.arpa| NGINX[NGINX Service]

    CM[cert-manager] --> TLS[Wildcard TLS Secret
    wildcard-k3s-home-arpa-tls]
    TLS --> IGW

    KF[Keycloak Realm Import ConfigMap] --> KC
    PG[(Postgres PVC)] --> PGDB[Postgres Stateful Workload]
    PGDB --> KC

    subgraph Proxmox
      CP[k3s-control-1 192.168.8.210]
      W1[k3s-worker-1 192.168.8.211]
      W2[k3s-worker-2 192.168.8.212]
    end

    CP --> IGW
    W1 --> IGW
    W2 --> IGW
```

## Layered Architecture

### 1) Infrastructure Layer (Proxmox + OpenTofu)

Defined under `tofu/`:

- Provider: Proxmox (`bpg/proxmox`)
- VM template bootstrap (cloud-init image/template creation when absent)
- Cluster VM provisioning (static networking, disk, CPU, memory)
- Output of node names/IPs

Key behavior:

- `vm_storage` defaults to `data_pool`
- `default_disk_gb` defaults to `60`
- Supports template auto-creation and reuse

### 2) Node Configuration Layer (Ansible)

Defined under `ansible/playbooks/`:

- `preflight.yml`: connection/apt lock/DNS readiness
- `bootstrap.yml`: base OS packages and guest-agent prep
- `cluster.yml`: installs k3s server/agents (Traefik disabled)
- `platform.yml`: applies Kubernetes platform manifests and rollout checks
- `kubeconfig.yml`: exports local kubeconfig for k9s

Execution wrappers:

- `run_full_setup.sh`: full rebuild from infra to platform
- `run_platform_apply.sh`: platform-only apply with `.env`

### 3) Kubernetes Platform Layer (Kustomize)

Entry point:

- `k8s/platform/kustomization.yaml`

Installed platform components:

- Istio control plane + ingress gateway
- cert-manager
- Argo CD
- Keycloak
- oauth2-proxy (one per protected UI)
- Kiali
- Prometheus
- Alertmanager
- Grafana
- NGINX demo workload

## Networking and Traffic Flow

### DNS and Hostnames

Expected DNS points all UI hostnames to `192.168.8.210`.

Primary hostnames:

- `auth.k3s.home.arpa` (Keycloak)
- `argocd.k3s.home.arpa`
- `grafana.k3s.home.arpa`
- `kiali.k3s.home.arpa`
- `prometheus.k3s.home.arpa`
- `alertmanager.k3s.home.arpa`
- `nginx.k3s.home.arpa`

### Ingress Path

- Istio `Gateway` resources terminate TLS at ingress (`credentialName: wildcard-k3s-home-arpa-tls`)
- `VirtualService` routes hostnames to backend services
- Protected UIs route to namespace `auth` oauth2-proxy services first

Flow for protected services:

1. Browser requests service host (e.g. `kiali.k3s.home.arpa`)
2. Istio routes to corresponding oauth2-proxy upstream
3. oauth2-proxy redirects to Keycloak OIDC if no session
4. Keycloak authenticates user and returns callback
5. oauth2-proxy sets session cookie and forwards to upstream app

## TLS Model

### Certificate Management

cert-manager manages wildcard cert issuance and renewal:

- `Certificate`: `wildcard-k3s-home-arpa`
- SANs:
  - `k3s.home.arpa`
  - `*.k3s.home.arpa`

Issuer chain:

- self-signed root issuer
- CA issuer based on generated root CA

Resulting TLS secret:

- `istio-system/wildcard-k3s-home-arpa-tls`

### Root CA Trust

Because this is internal CA, clients must trust the root CA locally.

Export helper:

- `scripts/export-root-ca.sh`

## Identity and Access

### Keycloak

- Namespace: `auth`
- Keycloak + Postgres deployed in-cluster
- Realm import includes `homelab` realm bootstrap definition

### oauth2-proxy

- Namespace: `auth`
- Separate deployments/services for each protected UI:
  - `oauth2-proxy-argocd`
  - `oauth2-proxy-grafana`
  - `oauth2-proxy-kiali`
  - `oauth2-proxy-prometheus`
  - `oauth2-proxy-alertmanager`

## Data Persistence

- Keycloak backend database uses Postgres with persistent storage
- Realm/auth data durability depends on persistent volume retention

## Configuration and Secrets

Runtime variables are sourced from `.env`.

Core variables:

- Proxmox credentials and endpoint
- SSH private key path (`SSH_PRIVATE_KEY`)
- App admin passwords (ArgoCD/Grafana/Keycloak)
- oauth2-proxy OIDC client secret and cookie secret

Reference template:

- `.env.example`

## Operational Runbooks

### Full rebuild

```bash
./run_full_setup.sh
```

### Platform re-apply

```bash
./run_platform_apply.sh
```

### k9s access

```bash
cd ansible
ansible-playbook playbooks/kubeconfig.yml -i inventory/hosts.yml -u ubuntu --private-key "$SSH_PRIVATE_KEY"
KUBECONFIG=~/.kube/config-k3s-homelab k9s
```

### Root CA export

```bash
./scripts/export-root-ca.sh
```

## Failure Domains and Recovery Notes

- Recreating cluster VMs destroys in-cluster workloads unless backed by persistent volumes.
- Keycloak realm/client continuity requires Postgres persistence and stable credentials.
- If OIDC redirects fail, verify:
  - issuer URL (`/realms/<realm>/.well-known/openid-configuration`)
  - oauth2-proxy client secret
  - Keycloak client redirect URIs
  - Istio VirtualService routing to oauth2-proxy services

## Repository Map

- `tofu/` infrastructure provisioning
- `ansible/` orchestration playbooks
- `k8s/platform/` top-level platform composition
- `k8s/workloads/` workload modules
- `scripts/` helper utilities
- `run_full_setup.sh` full lifecycle orchestration
- `run_platform_apply.sh` platform-only orchestration
