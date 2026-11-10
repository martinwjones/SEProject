# Deployment Architecture & CI/CD — Awesome Job Board

This document defines how the Awesome Job Board is built, tested, promoted, and run in production. It complements [architecture.md](architecture.md) (what the system is) and [requirements.md](requirements.md) (what it must do).

## 1. Deployment Targets

The training brief needs two deployment tracks. Both are built from the **same source repositories and the same container images**. Only the platform layer differs.

| Track | Milestone | Purpose | Platform |
| --- | --- | --- | --- |
| **A. WSO2 SaaS** | M4 | Managed production-style deployment | Asgardeo (IAM), Bijira (API management), Choreo (apps & services), Devant (integrations) |
| **B. Self-managed Kubernetes** | M5 | On-prem / private cloud production pattern | **OpenChoreo** (app platform) + WSO2 API Manager (Pattern 3) + WSO2 Identity Server, all on Kubernetes via Helm |

**Reference production target:** Track B runs on **AWS EKS**. The architecture already uses S3, so AWS is the natural fit. Minikube/Kind/k3d (see architecture.md §3) is the **local development and demo** environment only. It is not production.

**Why OpenChoreo on Track B:** OpenChoreo is the open-source platform behind Choreo, and it also underpins the WSO2 Developer Platform and WSO2 Agent Manager. Using it on Track B means both tracks follow the same model: projects, components, environments, and promotion of the same build. Track A uses the SaaS version (M4), and Track B uses the self-hosted version (M5). OpenChoreo **does not replace** API Manager or Identity Server:

* **API management:** OpenChoreo's default gateway (kgateway) handles routing. It doesn't provide subscriptions, per-subscription throttling, a Developer Portal or API lifecycle, and M5 explicitly requires APIM Pattern 3.
* **Identity:** OpenChoreo's bundled IdP, ThunderID, is **not deployed**. OpenChoreo's docs say it is for development and testing only, and it doesn't document LDAP/AD user stores, SAML or LinkedIn login. **Identity Server** (Asgardeo on Track A) is the single IdP for the job board *and* for OpenChoreo's console, CLI and service accounts, configured through OpenChoreo's `security.oidc.*` Helm values.

### 1.1 Environments

| Environment | Purpose | Track A | Track B | Data |
| --- | --- | --- | --- | --- |
| `local` | Development, demos, peer review | — | VS Code Dev Container + Docker Compose (see §1.2); optional k3d profile for OpenChoreo/Helm work | Synthetic seed data |
| `dev` | Integration of `main` branch | Choreo/Bijira **Development** env, Asgardeo dev root org | EKS `dev` namespace set (shared small cluster) | Synthetic |
| `staging` | Release candidate, E2E, performance & security tests | — (Choreo promotes Dev → Prod directly) | EKS `staging` cluster (prod-like topology, smaller sizing) | Synthetic, prod-scale volume (10k CVs) |
| `prod` | Live | Choreo/Bijira **Production** env, Asgardeo prod root org | EKS `prod` cluster, multi-AZ | Real |

Rules:

* **Build once, deploy many.** An image is built once and promoted by **immutable digest**, never rebuilt per environment.
* Configuration and secrets are injected per environment. Nothing environment-specific is baked into images.
* Production IAM is a **separate Asgardeo organization / IS deployment** from dev/staging. Real partner IdPs and LDAP connections exist only in prod. Lower environments use test IdPs (e.g., an Okta developer tenant and an OpenLDAP container).

### 1.2 Local Development Environment (VS Code Dev Containers)

**Goal:** a colleague clones the GitHub repo, picks **"Reopen in Container"** in VS Code, and gets the whole working system for peer review. No local installs beyond Docker and VS Code. The same definition works in GitHub Codespaces.

#### Profiles

The repo ships two Dev Container configurations, picked when the container is opened:

| Profile | Use | What runs | Host resources |
| --- | --- | --- | --- |
| **`app`** (default) | Feature development, demos, peer review | Dev tools container + Docker Compose stack (below) with **APIM all-in-one** and **IS** as single containers | ~8 CPU / 12 GB given to Docker |
| **`k8s`** | Milestone 5 Helm work (OpenChoreo, APIM Pattern 3, IS charts) | Dev tools container + **k3d** cluster (OpenChoreo's documented local setup, via Docker-outside-of-Docker) | 6+ CPU / 16 GB+ given to Docker (validate; skip OpenChoreo's observability plane locally if memory is tight) |

Pattern 3 is a deployment-topology exercise. Running it for everyday app development would starve a laptop, so the `app` profile uses the all-in-one API Manager and runs services directly, without OpenChoreo. Both profiles use the same API definitions and IAM config, so behaviour is identical. The `k8s` profile installs OpenChoreo **without ThunderID**, pointing it at the in-cluster IS instead.

#### `app` profile: Compose services

| Service | Image (indicative) | Purpose | Host port |
| --- | --- | --- | --- |
| `dev` | Dev Container base + Ballerina, Node LTS, Java 21, `apictl`, `kubectl`, `helm`, `k3d`, OpenChoreo CLI, Flyway | Workspace / toolchain | — |
| `postgres` | `pgvector/pgvector` (PostgreSQL 15+) | App DB with pgvector | 5432 |
| `rabbitmq` | `rabbitmq:3-management` | CV ingestion queue | 5672 / 15672 |
| `minio` | `minio/minio` | S3-compatible CV/logo storage | 9000 / 9001 |
| `mailpit` | `axllent/mailpit` | Captures all outbound email (confirmations, digests, magic links) | 8025 |
| `openldap` | `osixia/openldap` | Simulated partner LDAP/AD user store | 389 |
| `wso2is` | `wso2/wso2is` | IAM (social login, B2B orgs, MFA) | **9444** (port offset, avoids clashing with APIM) |
| `wso2am` | `wso2/wso2am` | API Manager all-in-one (gateway, publisher, dev portal) | 9443 / 8243 |
| `mock-oidc` | Lightweight OIDC test IdP | Simulated partner enterprise IdP (Azure AD / Okta stand-in) | 8090 |

The Ballerina services and React SPAs run **inside the `dev` container** (`bal run`, `npm run dev`) for hot reload. They are also built as images by `make up-all` for an end-to-end run.

#### Repository additions

```text
.devcontainer/
├── app/devcontainer.json        # default profile
├── k8s/devcontainer.json        # k3d / OpenChoreo / Helm profile
├── docker-compose.yml           # infra services above
├── Dockerfile                   # dev toolchain image (pinned versions)
└── post-create.sh               # migrations, seed data, IAM + API bootstrap
.env.example                     # every variable needed; real .env is git-ignored
Makefile                         # up, down, reset, seed, test, up-all
```

#### First-run bootstrap (`post-create.sh`)

1. Wait for health checks (Postgres, RabbitMQ, IS, APIM).
2. Run Flyway migrations, then load **seed data**: 2 partner companies (one federated via `mock-oidc`, one via `openldap`), ~50 jobs across all tags, test seekers with sample CVs, and one platform admin with TOTP pre-enrolled for demo.
3. Apply IAM config (apps, scopes, roles, partner organizations) to `wso2is` from `iam/`.
4. Import and deploy APIs into `wso2am` with `apictl` from `apis/`, using IS as the Key Manager.
5. Print a **reviewer cheat-sheet**: URLs and test credentials for each persona.

The whole stack must come up with **`make reset && make up`** and no manual console clicks. This is also the acceptance test for the peer-review setup.

#### Constraints & guidance

* **Social login needs real OAuth apps.** Google, LinkedIn and Microsoft require registered client IDs, and their redirect URIs must point to `https://localhost:9444/...`. Credentials go in `.env` (never committed) or Codespaces secrets. So a reviewer isn't blocked, the local IS also lets seeded **local test seekers** log in, while social login works whenever credentials are supplied.
* **Secrets:** Only `.env.example` is committed. gitleaks runs in CI (§3.3) and as a pre-commit hook in the container.
* **Apple Silicon:** confirm that each image (especially `wso2/wso2am` and `wso2/wso2is` versions) has an `arm64` build. If not, set `platform: linux/amd64` for that service, which is slower but works.
* **Docker Desktop memory:** the `app` profile needs at least 12 GB. Document this at the top of the README with a "Getting started" checklist.
* **Pin versions:** pin the image tags and tool versions in the Dockerfile and Compose file, so a review run months later behaves the same.
* **TLS:** WSO2 products use self-signed certs locally. The bootstrap imports them into the dev container's trust store, so services and `apictl` work without `-k` flags.

---

## 2. Source Layout & Deployable Units

```text
awesome-job-board/
├── .devcontainer/             VS Code Dev Container profiles + local Compose stack (§1.2)
├── apps/
│   ├── public-portal/         React SPA  (job seekers)
│   ├── partner-portal/        React SPA  (partner admins & recruiters)
│   └── admin-portal/          React SPA  (platform admins — deployed separately, internal only)
├── services/                  Ballerina
│   ├── job-service/           jobs, tags, lifecycle
│   ├── application-service/   applications, status, notes, CV download/ZIP
│   ├── company-service/       company profiles, partner onboarding hooks
│   ├── seeker-service/        profile, bookmarks, alerts, RTBF requests
│   ├── ai-search-service/     guardrail classifier + semantic search
│   └── admin-api/             admin-only aggregate endpoints (separate backend per brief)
├── workers/                   Ballerina
│   ├── cv-ingestion-worker/   UC-SYS-001 (queue consumer)
│   └── jobs/                  UC-SYS-002..005 (scheduled tasks)
├── apis/                      OpenAPI 3 definitions + APIM/Bijira API projects (apictl format)
├── db/migrations/             Flyway SQL migrations (PostgreSQL + pgvector)
├── iam/                       IAM-as-code: apps, scopes, roles, organizations config
├── deploy/
│   ├── openchoreo/            Project, Component, Workload & ReleaseBinding manifests per service/app
│   ├── platform/              values overrides for OpenChoreo planes (OIDC → IS, no ThunderID)
│   ├── wso2/                  values overrides for APIM Pattern 3 & IS Helm charts
│   └── argocd/                Argo CD Applications (platform Helm releases + OpenChoreo manifests)
└── infra/terraform/           AWS: VPC, EKS, RDS, S3, MQ, KMS, WAF, Route 53
```

A monorepo with path-filtered pipelines keeps API contracts, migrations, and services versioned together. It also lets one pull request change an endpoint end to end.

---

## 3. CI/CD Pipeline

**Tooling:** GitHub Actions for CI. Track B delivery is split into two layers:

* **OpenChoreo** deploys app workloads and promotes them between environments (dev → staging → prod).
* **Argo CD** (GitOps) applies the platform layer, meaning the OpenChoreo, APIM and IS Helm releases, along with the OpenChoreo resource manifests from `deploy/openchoreo/`.

Images are built and signed once in GitHub Actions and handed to OpenChoreo as prebuilt images. OpenChoreo's own build plane isn't used, so the §3.3 supply-chain gates stay in one place. Track A uses Choreo/Devant/Bijira's built-in build & deploy pipelines, triggered from the same repo.

### 3.1 Pipeline Overview

```text
 Pull Request                     Merge to main                    Release tag (vX.Y.Z)
 ────────────                     ─────────────                    ────────────────────
 ┌────────────────────┐           ┌────────────────────┐           ┌───────────────────────┐
 │ Lint & unit tests  │           │ Build images once  │           │ Promote same digests  │
 │ OpenAPI lint/diff  │           │ SBOM + sign images │           │ to staging            │
 │ SAST, secrets,     │──merge──▶ │ Push to ECR        │──tag───▶  │ E2E + perf + DAST     │
 │ dependency scan    │           │ Deploy to dev      │           │ Manual approval gate  │
 │ Migration dry-run  │           │ Smoke tests        │           │ Deploy to prod        │
 └────────────────────┘           └────────────────────┘           │ Post-deploy smoke     │
                                                                   └───────────────────────┘
```

### 3.2 Stage Detail by Component

| Component | CI (PR) | Build artifact | Deploy (Track B) | Deploy (Track A) |
| --- | --- | --- | --- | --- |
| **React SPAs** | ESLint, type-check, Vitest unit tests, Lighthouse budget (mobile perf) | Static bundle in an NGINX container image | S3 + CloudFront (decision 5), or OpenChoreo **Web Application** component | Choreo **Web Application** component |
| **Ballerina services** | `bal build`, `bal test` (with coverage threshold), contract tests vs OpenAPI | Container image (`bal build --cloud=docker`) | OpenChoreo **Service** component (internal endpoints only) | Choreo **Service** component |
| **Ballerina workers & jobs** | as above + idempotency tests | Container image | OpenChoreo worker / **Scheduled Task** components (exact component types to confirm in v1.3) | Devant **Event-triggered** / **Scheduled** integrations |
| **API definitions** | Spectral lint, breaking-change diff (`oasdiff`), scope coverage check | API project archive (`apictl`) | `apictl import` to APIM dev → staging → prod | Bijira API proxy, promoted Dev → Prod |
| **IAM configuration** | Schema validation, diff against target env | Config bundle | WSO2 IAM-CTL / IS management REST APIs | Asgardeo management APIs |
| **DB migrations** | Flyway `validate` + dry-run on ephemeral PostgreSQL+pgvector container | Versioned migration set | Pre-deploy K8s Job (Argo CD sync hook) | Same Flyway job run against the managed DB |
| **Helm / IaC** | `helm lint`, `kubeconform`, `terraform validate/plan`, Checkov | Chart version / TF plan | Argo CD sync (OpenChoreo, APIM, IS charts) / `terraform apply` (approval) | n/a |

### 3.3 Quality & Security Gates

A pipeline fails if any gate fails.

| Gate | Tool (proposed) | Stage |
| --- | --- | --- |
| Unit test coverage ≥ 80% on services | `bal test --code-coverage`, Vitest | PR |
| SAST | CodeQL / Semgrep | PR |
| Secret scanning | gitleaks + GitHub push protection | PR |
| Dependency vulnerabilities (no Critical/High unfixed) | Dependabot, Trivy fs | PR |
| Container image scan | Trivy image | Build |
| SBOM generation & image signing | Syft + cosign (keyless) | Build |
| Signed-image admission policy | Kyverno (verify cosign signature) | Cluster |
| **Tenant isolation regression suite** (cross-tenant read/write attempts must return 404/403) | API test suite (Postman/Newman or k6) | dev & staging |
| **AI guardrail regression suite** (allowed/blocked query corpus incl. proxy terms) | Ballerina test harness | PR (mocked) & staging (live model) |
| Performance SLAs: search < 2 s p95; AI search < 3 s p95 @ 10k CVs; CV indexed < 60 s | k6 | staging |
| DAST | OWASP ZAP baseline against staging gateway | staging |
| E2E user journeys (public, partner, admin) | Playwright | staging |
| Production change approval | GitHub Environments required reviewers | before prod |

### 3.4 Release & Rollback Strategy

* **Application services:** Rolling update with readiness probes and `maxUnavailable: 0`. Canary releases (Argo Rollouts) are optional for `ai-search-service`, where model/prompt changes are the riskiest.
* **Rollback:** Point the environment's OpenChoreo release binding back to the previous (immutable) component release. Platform-layer rollback reverts the chart values in Git, and Argo CD syncs. Track A rollback uses the previous Choreo deployment.
* **Database:** Migrations follow **expand → migrate → contract**. Every release must run against both the old and new schema, so an app rollback never needs a DB rollback.
* **APIs:** Breaking changes ship as a new API version (`/v2`) in APIM/Bijira. The old version is deprecated, then retired. Gateway deployments are revision-based, so you can roll back to a previous API revision.
* **IAM changes:** Applied to staging first. Production changes need an approval. Partner IdP/LDAP connections are partner-managed and never overwritten by the pipeline.
* **Feature flags:** Gate risky features (AI search, new IdP types) per partner organization.

---

## 4. Production Deployment — Track B (AWS EKS)

### 4.1 Topology

```text
                         Internet
                            │
                ┌───────────┴────────────┐
                │ Route 53  +  AWS WAF   │
                │ CloudFront (SPA assets)│
                └───────────┬────────────┘
                            │ HTTPS
                ┌───────────┴────────────┐
                │ AWS ALB / NLB (public) │──── Admin portal, APIM Publisher, OpenChoreo
                └───────────┬────────────┘     console: internal ALB, VPN / IP allow-list
   ┌────────────────────────┼─────────────────────────────────────────────────────────┐
   │ EKS cluster (3 AZs, private subnets)                                             │
   │                        │                                                         │
   │  ns: wso2-gw ┌─────────┴─────────┐   ns: wso2-tm ┌───────────────┐              │
   │              │ APIM Universal    │◀─────────────▶│ Traffic       │              │
   │              │ Gateway (HPA 2-6) │   throttling  │ Manager (x2)  │              │
   │              └─────────┬─────────┘               └───────────────┘              │
   │                        │ backend JWT / mTLS   ns: wso2-acp ┌─────────────────┐   │
   │                        │                                    │ APIM Control    │   │
   │                        │                                    │ Plane (x2)      │   │
   │                        │                                    │ Publisher/Dev   │   │
   │                        │                                    │ Portal/Key Mgr  │   │
   │                        │                                    └─────────────────┘   │
   │  OpenChoreo data plane ▼                         ns: wso2-is ┌─────────────────┐   │
   │  ┌──────────────┐ ┌──────────────┐ ┌──────────┐            │ Identity Server │   │
   │  │ job-service  │ │ application- │ │ ai-search│            │ (x2)            │   │
   │  │ company-svc  │ │ service      │ │ -service │            └────────┬────────┘   │
   │  │ seeker-svc   │ │ admin-api    │ └────┬─────┘                     │            │
   │  └──────┬───────┘ └──────┬───────┘      │        ns: workers        │            │
   │         │                │              │        ┌────────────────┐ │            │
   │         │                │              │        │ cv-ingestion   │ │            │
   │         │                │              │        │ (KEDA scaled)  │ │            │
   │         │                │              │        │ CronJobs x4    │ │            │
   │         │                │              │        └───────┬────────┘ │            │
   │  ns: openchoreo-*: control plane (console/API, OIDC → IS) · observability plane  │
   │  (Fluent Bit, OpenSearch, Prometheus, OTel) · Datadog Agent (APIM analytics)     │
   └─────────┼────────────────┼──────────────┼────────────────┼──────────┼────────────┘
             ▼                ▼              ▼                ▼          ▼
     ┌──────────────────────────────┐  ┌───────────┐  ┌────────────┐  ┌──────────────┐
     │ RDS PostgreSQL 15+ Multi-AZ  │  │ S3 (CVs,  │  │ Amazon MQ  │  │ RDS (WSO2    │
     │ + pgvector (app DB)          │  │ logos)    │  │ (RabbitMQ) │  │ APIM/IS DBs) │
     └──────────────────────────────┘  │ SSE-KMS   │  └────────────┘  └──────────────┘
                                       └───────────┘
   External: Moesif (API analytics) · Datadog (APIM analytics) · CloudWatch (AWS-managed
   services) · Email provider (SES) · LLM/embedding API
```

### 4.2 Platform & WSO2 Product Deployment

* **OpenChoreo v1.3.x** (pin the exact version) is installed via its Helm charts:
  * **Control plane:** OpenChoreo API, Backstage console, and controllers.
  * **Data plane:** runs the app workloads. Each environment (`dev`, `staging`, `prod`) is an OpenChoreo Environment bound to that environment's EKS cluster as its data plane.
  * **Observability plane:** collects workload logs, metrics and traces.
  * **ThunderID is not installed.** The control plane and observability plane trust **IS** as their OIDC provider (`security.oidc.issuer`, `jwksUrl`, `authorizationUrl`, `tokenUrl`, plus `security.jwt.audience`). OpenChoreo's authorisation subjects map IS group/role claims to the platform roles `admins`, `platform-engineers`, `developers` and `sres`. The OpenChoreo CLI and CI service accounts use OAuth clients registered in IS.
  * **Endpoint visibility:** service endpoints are `project` / `internal` only. **No component endpoint is `external`.** All internet traffic enters through the APIM Gateway.
* **API Manager — Pattern 3** (per the [official Helm guide](https://apim.docs.wso2.com/en/latest/install-and-setup/setup/kubernetes-deployment/kubernetes/am-pattern-3-acp-tm-gw/)). This has three independently scaled components:
  * **API Control Plane (ACP):** Publisher, Developer Portal, Key Manager. Internal ingress only, apart from the Developer Portal if it's exposed.
  * **Traffic Manager (TM):** Distributed throttling and rate limits.
  * **Universal Gateway:** The only internet-facing APIM component. Horizontally autoscaled. Response caching is enabled for public discovery APIs.
* **Identity Server** deployed via the [official IS Helm chart](https://is.docs.wso2.com/en/latest/deploy/deploy-is-on-kubernetes/), 2+ replicas behind its own ingress (`login.<domain>`). IS is configured as the APIM **external Key Manager**, so tokens are issued by IS and validated by the Gateway. IS is also the OIDC provider for OpenChoreo (above). Platform-operator users live in a **separate IS organization** from job-board users.
* **WSO2 databases** (APIM shared/apim DBs, IS identity/shared DBs) run on a **separate RDS instance** from the application database. This isolates blast radius and lets each have its own backup policy.
* **Secrets** (keystores, DB passwords, client secrets) come from AWS Secrets Manager via the External Secrets Operator. WSO2 Secure Vault is used for product config files.

### 4.3 Workload Sizing (initial — validate with staging load tests)

| Workload | Replicas (min–max) | CPU req / limit | Memory req / limit | Scaling signal |
| --- | --- | --- | --- | --- |
| APIM Universal Gateway | 2–6 | 1 / 2 | 2Gi / 3Gi | CPU 70% (HPA) |
| APIM Traffic Manager | 2 | 1 / 2 | 2Gi / 2Gi | fixed |
| APIM Control Plane | 2 | 1 / 2 | 3Gi / 4Gi | fixed |
| Identity Server | 2–4 | 1 / 2 | 2Gi / 4Gi | CPU 70% (HPA) |
| OpenChoreo control plane | per chart defaults, 2 for HA | — | — | fixed |
| OpenChoreo observability plane (OpenSearch, Prometheus) | per chart defaults; OpenSearch 3 nodes in prod | — | — | storage / retention-driven |
| Ballerina API services (each) | 2–6 | 250m / 1 | 256Mi / 512Mi | CPU 70% (HPA) |
| ai-search-service | 2–4 | 500m / 1 | 512Mi / 1Gi | CPU / p95 latency |
| cv-ingestion-worker | 1–10 | 500m / 1 | 512Mi / 1Gi | Queue depth (KEDA) |
| Scheduled jobs (CronJobs) | 1 per run | 250m / 500m | 256Mi / 512Mi | schedule |
| RDS app DB | `db.r6g.large` Multi-AZ | — | — | vertical; read replica if needed |

`PodDisruptionBudget` (minAvailable 1) and topology spread across AZs apply to every multi-replica workload.

### 4.4 Scheduled Jobs

| Job | Use case | Schedule | Notes |
| --- | --- | --- | --- |
| `job-auto-expiry` | UC-SYS-002 | every 15 min | Invalidates gateway cache for listing APIs |
| `vector-grace-purge` | UC-SYS-003 | daily 02:00 UTC | Deletes vectors for jobs > 30 days dormant |
| `alert-digest-daily` / `-weekly` | UC-SYS-004 | daily 06:00 / Mon 06:00 (recipient TZ batches) | Skips empty digests |
| `rtbf-purge` | UC-SYS-005 | hourly | Alerts if any request > 20 h old (24 h SLA) |

All jobs use `concurrencyPolicy: Forbid`. They are idempotent and safe to re-run.

### 4.5 Network & Security Controls

* All workloads run in private subnets. Only the ALB/NLB is public. The admin portal, APIM Publisher and OpenChoreo console sit behind an **internal** load balancer reachable only via VPN/IP allow-list.
* TLS 1.2+ at the edge (ACM certificates). Inside the cluster, gateway → backend uses **mTLS** or backend-JWT verification, so services reject traffic that bypasses the gateway. Kubernetes `NetworkPolicy` defaults to deny and allows only gateway → app namespace.
* AWS WAF applies managed rule sets plus rate rules in front of the gateway. Application-level throttling happens in APIM (per-subscription/per-user tiers).
* S3: block public access, SSE-KMS, access only via IRSA-scoped roles, and pre-signed URLs with ≤ 5 min TTL. **If versioning is enabled, the RTBF purge must delete all object versions.**
* RDS: encryption at rest (KMS), IAM/Secrets-Manager-rotated credentials, no public endpoint. Tenant isolation can optionally be reinforced with PostgreSQL Row-Level Security on `company_id`.
* Pods run as non-root with read-only root filesystems. Images come from ECR only and must be signed (Kyverno).

### 4.6 Observability

| Signal | Source | Destination | Brief |
| --- | --- | --- | --- |
| API analytics (usage, latency, errors per API/app/tenant) | APIM Gateway analytics publisher | **Moesif** | M5 required |
| APIM analytics (performance & usage dashboards) | APIM → Datadog per the [WSO2 Datadog guide](https://apim.docs.wso2.com/en/latest/monitoring/api-analytics/on-prem/datadog-installation-guide/) (Datadog Agent scoped to APIM only) | **Datadog** | M5 "Additional" |
| Workload metrics, logs, traces (Ballerina services, workers, jobs) | Ballerina observability (metrics + OpenTelemetry traces) → OpenChoreo observability plane | **OpenChoreo** (OpenSearch, Prometheus), viewed per component/environment in the console | — |
| AWS-managed services (RDS, Amazon MQ, S3, ALB) | CloudWatch metrics | **CloudWatch** (or a Prometheus exporter into OpenChoreo) | — |
| Audit logs (status changes, downloads, AI queries) | Application DB (append-only table) + log stream | S3 with Object Lock (immutable), exported from the observability plane's log pipeline (to verify) | — |

**Alerts:** gateway 5xx rate, p95 latency vs SLA, queue depth / DLQ > 0, CronJob failures, RTBF SLA risk, IS login failure spikes, and cert expiry < 21 days.

* Workload alerts come from OpenChoreo's alerting.
* AWS-service alerts come from CloudWatch alarms.
* Gateway alerts can come from Moesif or Datadog.
* All alerts go to one on-call channel.

### 4.7 Backup, DR & Availability

| Item | Target (proposed) |
| --- | --- |
| Availability | 99.9% monthly for public portal & APIs |
| RPO | ≤ 15 min (RDS point-in-time recovery) |
| RTO | ≤ 4 h (restore into standby region via Terraform + Argo CD, which re-applies the platform charts and OpenChoreo manifests) |
| RDS backups | Automated, 14-day PITR; daily snapshot copied cross-region |
| S3 | Cross-region replication **with delete-marker replication** (so RTBF deletes propagate) |
| Cluster state | Fully reproducible from Git (Terraform + Helm + Argo CD + `deploy/openchoreo/` manifests); no manual console changes in OpenChoreo, APIM or IS |
| DR drill | Restore test each quarter in staging |

---

## 5. Production Deployment — Track A (WSO2 SaaS)

| Architecture element | SaaS mapping |
| --- | --- |
| IAM (social login, B2B partner organizations, enterprise IdP, MFA, magic link) | **Asgardeo**: root org for the platform, one **sub-organization per partner**, email-domain organization discovery for partner login |
| API Gateway, scopes, throttling, Developer Portal | **Bijira**: API proxies over Choreo services, OAuth2 scopes bound to Asgardeo |
| React SPAs (public, partner, admin) | **Choreo** Web Application components (admin portal as a separate component/project) |
| Ballerina API services | **Choreo** Service components (internal visibility, exposed only via Bijira) |
| CV ingestion worker, scheduled jobs, email digests | **Devant** integrations (event-triggered & scheduled) |
| PostgreSQL + pgvector | Managed PostgreSQL (AWS RDS, or Choreo-managed DB if it supports the `pgvector` extension; to be verified) |
| Object storage | AWS S3 (connected via Choreo connection / secrets) |
| Message broker | Managed RabbitMQ (Amazon MQ or CloudAMQP) |
| Observability | Choreo built-in observability + Moesif (via Bijira analytics) |

**Track A ↔ Track B parity:** Choreo (Track A) and OpenChoreo (Track B) share the same model of projects, components, endpoint visibility, environments, and promotion of the same build. Each Choreo component in M4 maps to an OpenChoreo component in M5. Their descriptor formats differ: Choreo uses its component config file, and OpenChoreo uses Kubernetes resources. Keep both under the same service folders. Bijira ↔ APIM and Asgardeo ↔ IS follow the same pairing.

**CI/CD on Track A:** Choreo/Devant components are linked to the same GitHub repo paths. A commit to `main` triggers the platform build and deploys to **Development**. Promotion to **Production** is a manual, approved promotion of the *same* build. The GitHub Actions PR gates in §3.3 still apply before merge. API and IAM configuration are applied through the Bijira/Asgardeo management APIs from the pipeline, so they stay in version control.

---

## 6. Open Decisions

| # | Decision | Recommendation | Owner |
| --- | --- | --- | --- |
| 1 | Message broker: RabbitMQ vs Kafka | **Decided: RabbitMQ.** Volume is low, it has native dead-letter/retry semantics, it supports queue-depth autoscaling (KEDA), and Ballerina has connector support. Kafka is not needed: there are no replay, multi-consumer stream or high-throughput requirements. | Architecture |
| 2 | LLM / embedding provider and data-residency constraints | Choose a provider with no-training/zero-retention terms; never send CV text to the guardrail classifier (query only) | Architecture / Legal |
| 3 | Track B primary region & DR region | e.g., `ap-southeast-1` primary, `eu-west-2` DR (partners in UK & SG) | Stakeholders |
| 4 | Partner LDAP connectivity in SaaS (Asgardeo remote user store agent vs IS secondary user store per sub-organization) | Validate sub-organization user-store support in target versions during M2 | IAM |
| 5 | SPA hosting on Track B: OpenChoreo Web Application component vs S3 + CloudFront | **S3 + CloudFront** (cheaper, global, offloads cluster); use OpenChoreo Web Application if demoing parity with Choreo matters more | Platform |
| 6 | OpenChoreo ↔ IS integration | **Proof of concept first:** OpenChoreo docs don't name a supported IdP, so verify IS as the OIDC provider for console, CLI and Observer login, and the group/role claim → subject mapping | Platform / IAM |
| 7 | APIM Gateway → service routing on Track B | **Direct to cluster-internal Service** (with mTLS/backend JWT) rather than via OpenChoreo's internal gateway, to avoid an extra hop. Confirm NetworkPolicy compatibility with OpenChoreo's data-plane networking | Platform |
| 8 | ThunderID as IdP | **Not used.** OpenChoreo v1.3.3 pins ThunderID 1.0.1; docs mark it dev/test only, with no documented LDAP/AD, SAML or LinkedIn support. Revisit when ThunderID v2 is GA | IAM |
| 9 | WSO2 API Platform gateway module for OpenChoreo | **Not for M5.** Its `api-management` trait needs OpenChoreo ≥ 1.4 and connects to APIM 4.7+ rather than replacing it. Revisit after upgrading OpenChoreo | Platform |
| 10 | Worker autoscaling on OpenChoreo | Confirm KEDA is available (OpenChoreo community module) for queue-depth scaling of `cv-ingestion-worker` | Platform |
