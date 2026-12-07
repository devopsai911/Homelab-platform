# homelab-platform

Home lab for practicing senior infrastructure and AI-Ops work: CI/CD, LLMOps, monitoring, security and compliance. This is a lab, not a production system. Each project has design notes, configs and evidence in this repo.

## Current lab architecture

```mermaid
flowchart TB
  Internet((Internet)) --- FG["FortiWiFi 60E firewall"]
  FG --- LAN["Wired LAN"]
  FG --- WIFI["Staff Wi-Fi: WPA2-Enterprise"]
  LAN --- ESXI["VMware ESXi host"]
  ESXI --- DC["Windows Server 2025 DC: AD DS, DNS, AD CS, NPS"]
  LAN --- K8S["Kubernetes cluster: control plane and worker"]
  LAN --- SWARM["Docker Swarm: manager and worker"]
  SWARM --- APPS["Portainer, Uptime Kuma, Nextcloud, Ollama, Open WebUI"]
  DC -.->|"LDAPS"| FG
  FG -.->|"RADIUS"| DC
  WIFI -.->|"802.1X login"| DC
```

## CI/CD and LLMOps pipeline (Project 1)

**Build and test**

```mermaid
flowchart TB
  Dev["Developer: git push"] --> Repo["Gitea repo: llm-app"]
  Repo --> L["Lint and unit tests"]
  L --> B["Build image"]
  B --> E["LLM evaluation gate: 20 prompts, 80% to pass"]
  E --> C["Non-root and import checks"]
  C --> T["Trivy scan: no critical issues"]
  T --> P["Push image to Gitea registry"]
  P --> Tag["CI commits the new image tag to deploy/staging"]
  Ollama["Ollama model server, outside the cluster"] -.-> E
```

**Deploy**

```mermaid
flowchart TB
  Tag["CI commit: new tag in deploy/staging"] --> Main["main branch of llm-app"]
  PR["Pull request: new tag in deploy/prod"] -->|"merge"| Main
  Main -->|"deploy/staging"| ArgoS["Argo CD: llm-app-staging"]
  ArgoS --> Stg["Namespace llm-staging"]
  Main -->|"deploy/prod"| ArgoP["Argo CD: llm-app-prod"]
  ArgoP --> Prod["Namespace llm-prod"]
  Ollama["Ollama model server, outside the cluster"] -.-> Stg
  Ollama -.-> Prod
```

- The app repo `llm-app` and its pipeline file (`.gitea/workflows/build.yaml`) live in the lab's own Gitea. This repo holds the platform setup around it.
- Argo CD keeps each environment matching Git. CI never talks to the cluster directly.
- Staging deploys by itself after a green build. Production changes only when a pull request is merged.
- Rolling updates start the new pod and wait until it is ready before the old one stops.

## One change from commit to production

| Step | What happened | Evidence |
|------|---------------|----------|
| 1. Commit | A small change was pushed to `main` of `llm-app` | Commit `4c8e1ab` |
| 2. CI | Lint and tests, image build, evaluation gate, Trivy scan and push all passed | Green run in Gitea Actions |
| 3. Tag written | CI committed the new image tag to `deploy/staging` | Commit `98ad1bd`, "Deploy 4c8e1ab to staging" |
| 4. Staging | Argo CD synced and the new pod became ready | `/version` on staging showed `4c8e1ab` |
| 5. Promotion | A pull request changed the tag in `deploy/prod` and was merged | Pull request #1, merge commit `c58213b` |
| 6. Production | Argo CD synced the prod app | `/version` on production showed `4c8e1ab` |

## Screenshots

**1. A green pipeline run**

![Green pipeline run in Gitea Actions](docs/screenshots/01-green-run.png)

**2. A run blocked by the evaluation gate.** This was a deliberate test: 19 of 20 prompts passed against a 100% threshold, so the step failed and the later steps were skipped.

![Evaluation gate failing the pipeline](docs/screenshots/02-eval-gate-failed.png)

**3. Argo CD showing staging and production both Synced and Healthy.** The repository address is hidden on purpose.

![Argo CD applications for staging and production](docs/screenshots/03-argocd-synced.png)

**4. The production promotion pull request, merged**

![Merged pull request promoting 4c8e1ab to production](docs/screenshots/04-pull-request.png)
## Safety checks and rollback

- **Evaluation gate:** 20 test prompts are sent to the model, and at least 80% must pass. A deliberate test at a 100% threshold failed at 19 of 20, and the pipeline skipped every later step.
- **Image checks:** the container must run as a non-root user and import cleanly. Trivy fails the build on critical vulnerabilities.
- **Rollback:** reverting a deploy commit in Git sends the environment back to the previous version. This was demonstrated on staging.

## Projects

| # | Project | Main folders | Status |
|---|---------|--------------|--------|
| 1 | CI/CD and LLMOps pipeline | pipelines, k8s, iac | Working end to end |
| 2 | Design docs, ADRs and mentoring material | docs/design, docs/adr | Not started |
| 3 | Monitoring and staged incidents | monitoring, docs/incidents | Not started |
| 4 | LLM gateway and agent security | docs/security | Not started |
| 5 | Compliance as code | docs/security, k8s | Not started |
| 6 | Platform roadmap | docs/roadmap | Not started |
| 7 | On-call simulation | docs/runbooks | Not started |

Already built outside this repo: Active Directory with LDAPS, an Enterprise CA, NPS (RADIUS) and WPA2-Enterprise Wi-Fi on a FortiWiFi.

## Repo layout

- docs/design, docs/adr, docs/runbooks, docs/incidents, docs/security, docs/roadmap
- iac/terraform: namespaces and storage volumes described as code
- k8s/metallb, k8s/gitea, k8s/cicd, k8s/argocd: platform configs
- pipelines/build.yaml: the CI workflow (lint, tests, model gate, image scan, push, tag write-back)
- monitoring: Prometheus and Grafana values

## Security practices

- No secrets in Git. A .gitignore blocks common secret files, and gitleaks scans the repo.
- Internal addresses and credentials are never published. Hostnames and address ranges in this repo are placeholders (example.com and 192.0.2.x). The real values stay on the lab machines.
- Gitleaks runs as a pre-commit hook on every commit.