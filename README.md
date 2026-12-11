# homelab

Kubernetes (K3s) manifests from my homelab: GitOps with Argo CD, a self-hosted Git server and CI,
single sign-on, TLS, VPN-only admin panels and a monitoring stack.

This is a cleaned copy of a private repository. Domains, IP addresses, e-mails and every secret are
placeholders (`example.com`, `203.0.113.10`, `CHANGEME`), so it needs your own values before it can run.

## How it fits together

```mermaid
flowchart LR
  Dev[git push] --> F[Forgejo + Actions runner]
  F -->|build, push image, update tag| G[(this repo)]
  G --> A[Argo CD]
  A --> K[K3s cluster]
  U[Users] --> T[Traefik + TLS] --> K
  K -->|metrics, logs, traces| M[Prometheus, Loki, Tempo, Grafana]
  M -->|alerts| Tg[Telegram]
```

## What is inside

| Path | Contents |
|---|---|
| `charts/app` | One Helm chart for my applications: deployment, service, ingress, certificate, optional PostgreSQL, Redis and volume |
| `apps/_template.yaml` | Starting point for a new application |
| `infra/` | Traefik, cert-manager (Let's Encrypt), MetalLB, Argo CD, Forgejo, Authentik, Portainer, Sealed Secrets, storage class |
| `monitoring/` | kube-prometheus-stack with alert rules, Loki, Alloy (access logs with GeoIP), Tempo, Grafana dashboards, Telegram alerts |
| `ci/` | Forgejo Actions runner and a build-and-push workflow |
| `scripts/` | Cloudflare DNS records, node sysctl settings |

## Access and secrets

- Admin panels sit behind Traefik IP allow-lists for the Tailscale range (`100.64.0.0/10`) and, in some cases, the cluster networks.
- Secrets belong in Sealed Secrets or are created by hand; the files here only carry placeholders.

## Using it

1. Install K3s, then replace the placeholders (`grep -rnE 'example\.com|CHANGEME|203\.0\.113|100\.64\.0\.1' .`).
2. Install Argo CD and apply `infra/argocd/root-infra-app.yaml`.
3. Add applications from `apps/_template.yaml`.

These steps are a guide to the layout, not a tested one-command install.

## License

MIT
