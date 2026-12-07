# API Design — Awesome Job Board

**Milestone 2 deliverable.** This document defines the external API contracts that the three React SPAs use. Each API is published through WSO2 API Manager (Bijira on SaaS) and secured with OAuth 2.0 scopes issued by WSO2 Identity Server (Asgardeo on SaaS). The machine-readable contracts are:

| API | OpenAPI file | Gateway context | Consumers |
| --- | --- | --- | --- |
| **Jobs Public API** | [apis/public-api.yaml](../apis/public-api.yaml) | `/public/v1` | Public portal (anonymous + job seekers) |
| **Partner API** | [apis/partner-api.yaml](../apis/partner-api.yaml) | `/partner/v1` | Partner portal (Partner Admin, Partner Recruiter) |
| **Admin API** | [apis/admin-api.yaml](../apis/admin-api.yaml) | `/admin/v1` | Admin portal (Platform Admin), internal gateway only |

The data model behind these APIs is in [database-design.md](database-design.md). Use-case IDs (`UC-*`) refer to [requirements.md](requirements.md).

---

## 1. Why Three APIs

| Option | Verdict |
| --- | --- |
| One API with role checks everywhere | Rejected. A single scope or route mistake could expose admin operations to the internet, and it can't be deployed on a separate gateway. |
| **One API per audience (chosen)** | Each portal gets a contract shaped for its screens. Admin routes are published **only on the internal gateway** (deployment.md §4.5), as the brief requires ("separate API backend"). Partner and admin APIs can share the same Ballerina services, but tenant scoping is forced on the partner side. |
| One API per microservice | Rejected for external use. It would leak internal service boundaries to the SPAs. Services stay internal; APIM exposes the audience APIs and routes each resource to the owning service. |

```text
Public SPA ──▶ APIM (public GW) ──▶ /public/v1  ──▶ job-service, seeker-service, application-service
Partner SPA ─▶ APIM (public GW) ──▶ /partner/v1 ──▶ job-, application-, company-, ai-search-service
Admin SPA ───▶ APIM (internal GW) ▶ /admin/v1   ──▶ admin-api (+ the same services, unscoped)
```

---

## 2. Conventions

| Topic | Rule |
| --- | --- |
| Style | REST, resource-oriented, JSON (`application/json`). Field names in `camelCase`. |
| IDs | UUIDv7 strings. Reference values (category, type, level) use stable **codes** (`engineering`, `full-time`, `mid-level`), never numeric ids. |
| Timestamps | RFC 3339 UTC (`2026-12-07T09:30:00Z`). |
| Versioning | Major version in the gateway context (`/public/v1`). Changes that add fields are non-breaking. Breaking changes ship as `/v2`, and the old version is deprecated with a `Sunset` header. |
| Pagination | **Cursor-based** for feeds (`?limit=20&cursor=…` → `nextCursor`). Admin and partner tables may also use `?page=&pageSize=` with `total`. Maximum `limit` is 100. |
| Sorting | `?sort=appliedAt:desc` (field + direction). Only listed fields can be used. |
| Filtering | Repeated query params for multi-select: `?category=engineering&category=design`. The same params appear in the SPA URL, which keeps shared links working. |
| Errors | **RFC 9457 Problem Details** (`application/problem+json`) with `type`, `title`, `status`, `detail`, `instance`, plus `code` (machine-readable) and `errors[]` for field validation. |
| Concurrency | Job and company resources return an `ETag` (row `version`). `PATCH` requires `If-Match`. A stale write returns **412**, so a recruiter and an admin editing the same job never overwrite each other silently. |
| Idempotency | `POST /jobs/{id}/applications` and `POST /me/cvs` accept an `Idempotency-Key` header. A retry of the same request returns the original result. |
| Correlation | The gateway adds `X-Request-Id`. Services log it and store it in `audit_events.request_id`. |
| Files | Uploads are `multipart/form-data`. Downloads return `{ url, expiresAt }`, a pre-signed URL valid ≤ 5 minutes. The S3 object key is never exposed. ZIPs are streamed (`application/zip`, chunked). |
| Locations & money | Countries are ISO 3166-1 alpha-2 (`SG`), currencies ISO 4217 (`USD`). The SPAs render country names with `Intl.DisplayNames` and amounts with `Intl.NumberFormat`. A published job always has a country, and a city unless remote. Remote jobs carry `remoteEligibility` (`country` / `countries` / `worldwide`). |
| Rich text | Job descriptions and notes are **Editor.js JSON** (`{ time, blocks[], version }`). The server checks block types and counts (job ≤ 500 blocks; note ≤ 20 blocks, types paragraph/header/list/code/quote). |
| Privacy | Public responses never include `createdByPartnerUserId`, notes, applicant data or object keys. |

### 2.1 Standard error codes

| HTTP | `code` | When |
| --- | --- | --- |
| 400 | `VALIDATION_FAILED` | Field errors in `errors[]` (`{ field, message }`) |
| 401 | `UNAUTHENTICATED` | Token missing or expired. The SPA starts sign-in and keeps the `returnTo` URL |
| 403 | `FORBIDDEN_SCOPE` | Token is valid but lacks the scope (e.g. recruiter tries take-down) |
| 404 | `NOT_FOUND` | Doesn't exist **or belongs to another tenant** (no existence leak) |
| 409 | `ALREADY_APPLIED`, `PARTNER_USER_EXISTS`, `LAST_PARTNER_ADMIN` | Conflicts |
| 410 | `JOB_CLOSED` | Job expired or taken down between viewing and applying |
| 412 | `PRECONDITION_FAILED` | `If-Match` doesn't match the current `ETag` |
| 413 | `FILE_TOO_LARGE` | CV > 5 MB, logo > 1 MB |
| 415 | `UNSUPPORTED_FILE_TYPE` | Extension, MIME type or magic bytes don't match PDF/DOCX/DOC (CV) or PNG/JPEG/SVG/WebP (logo) |
| 422 | `PUBLISH_REQUIREMENTS_NOT_MET`, `QUERY_BLOCKED`, `FILE_REJECTED` | Business rule failed (missing tags, AI guardrail, malware or timeout) |
| 429 | `RATE_LIMITED` | APIM throttling tier exceeded (`Retry-After`) |

Example: an AI search query blocked by the guardrail (UC-PARTNER-012):

```json
HTTP/1.1 422 Unprocessable Content
Content-Type: application/problem+json

{
  "type": "https://api.awesomejobs.example/problems/query-blocked",
  "title": "This search can't be run",
  "status": 422,
  "code": "QUERY_BLOCKED",
  "detail": "Searches can't filter on age or gender. These are protected characteristics under employment law.",
  "blockedCategories": ["age", "gender"],
  "suggestion": "UX designer with 3+ years of Figma and user research experience",
  "auditId": "01JEXK7Q9V7R5V1W9C2M4B6N8P"
}
```

---

## 3. Security Model

### 3.1 OAuth clients and flows

| SPA | IAM application | Grant | Login options | Session |
| --- | --- | --- | --- | --- |
| Public portal | `ajb-public-spa` (root org) | Authorization Code + PKCE | LinkedIn, Google, Microsoft (federated, JIT-provisioned, account-linked on verified email) | 30-day refresh token (rotated) |
| Partner portal | `ajb-partner-spa` (shared to partner sub-organizations) | Authorization Code + PKCE, `organization` login via email-domain discovery | Partner's enterprise IdP (OIDC/SAML) or LDAP/AD user store | 8 h access, 30-day refresh |
| Admin portal | `ajb-admin-spa` (root org, admins group only) | Authorization Code + PKCE | Username + password **then** TOTP / SMS OTP, **or** magic link | 30-day refresh, re-auth for sensitive ops |

Access tokens are JWTs signed by IS. APIM validates them (IS is APIM's Key Manager). The Gateway forwards a **backend JWT** to services. It carries `sub`, `roles`, `organization_id` (partner), and `scope`. Services re-check the scopes and never trust tenant values in the request body.

### 3.2 Scopes

Scope names are `resource:action`. They are bound to API resources in APIM and to roles in IS.

| Scope | Description | API |
| --- | --- | --- |
| *(none)* | Browse jobs, job detail, company profile, facets | Public |
| `seeker:profile` | Read the profile, delete the account (RTBF) | Public |
| `seeker:cv` | List, upload and remove own CVs | Public |
| `seeker:apply` | Apply to jobs, list own applications | Public |
| `seeker:bookmark` | Manage saved jobs | Public |
| `seeker:alert` | Manage email alerts | Public |
| `dashboard:read` | Dashboard metrics | Partner, Admin |
| `job:read` | List and view jobs in any status | Partner, Admin |
| `job:write` | Create and edit jobs, set tags and expiry, publish | Partner, Admin |
| `job:takedown` | Take down a job | Partner, Admin |
| `job:reinstate` | Reinstate an expired or taken-down job | Partner, Admin |
| `application:read` | View applicants, applicant detail, CV history | Partner, Admin |
| `application:status` | Change application status | Partner, Admin |
| `note:read` / `note:write` | Read and add application and applicant notes | Partner, Admin |
| `cv:download` | Download a single CV | Partner, Admin |
| `cv:download-all` | Download all CVs for a job as ZIP | Partner, Admin |
| `applicant:search` | AI natural-language applicant search | Partner only |
| `company:read` / `company:write` | View and edit the company profile | Partner (own), Admin (any) |
| `partner-user:manage` | Invite, change role, revoke partner users | Partner (own org), Admin (any) |
| `company:onboard` | Create companies, link IAM organizations | Admin only |
| `audit:read` | Read the audit trail | Admin only |

### 3.3 Role → scope matrix

| Scope | Job Seeker | Partner Recruiter | Partner Admin | Platform Admin |
| --- | :-: | :-: | :-: | :-: |
| `seeker:*` | ✅ | — | — | — |
| `dashboard:read`, `job:read`, `job:write` | — | ✅ | ✅ | ✅ |
| `job:takedown`, `job:reinstate` | — | ❌ | ✅ | ✅ |
| `application:read`, `application:status` | — | ✅ | ✅ | ✅ |
| `note:read`, `note:write` | — | ✅ | ✅ | ✅ |
| `cv:download`, `cv:download-all` | — | ✅ | ✅ | ✅ |
| `applicant:search` | — | ✅ | ✅ | — *(not needed per brief)* |
| `company:read` | — | ✅ | ✅ | ✅ |
| `company:write` | — | ❌ | ✅ (not `name`) | ✅ (incl. `name`) |
| `partner-user:manage` | — | ❌ | ✅ | ✅ |
| `company:onboard`, `audit:read` | — | — | — | ✅ |

The SPA reads the granted scopes from the token and **hides** actions the user can't perform (brief, Feature 16). The API rejects them anyway (403).

> **Assumption to confirm:** the brief lets both partner roles "create … tag … set expiration", so **publishing** is part of `job:write` and recruiters can publish. If stakeholders want publishing limited to Partner Admin, add a `job:publish` scope given only to the admin role. That changes the IAM config, not the API.

### 3.4 Tenant resolution

```text
JWT.organization_id ──(cached lookup)──▶ companies.iam_organization_id ──▶ company_id
```

* Partner API paths **never contain a company id**. `/partner/v1/jobs` always means "my company's jobs". This makes tampering with tenant ids impossible by design.
* Resources looked up by id (`/jobs/{jobId}`) that belong to another tenant return **404** and write a `tenant.access_denied` audit event.
* Admin API paths take an explicit `companyId` where needed, and have no tenant filter.

### 3.5 Gateway policies

| Policy | Public API | Partner API | Admin API |
| --- | --- | --- | --- |
| Gateway | Public | Public | **Internal only** (VPN / IP allow-list) |
| Response cache | `GET /jobs`, `/jobs/{id}`, `/facets`, `/companies/{id}`: 60 s, anonymous requests only. Invalidated on publish, expiry, take-down and profile change | Off | Off |
| Throttling (per user / IP) | Anonymous 60 req/min/IP; seekers 120 req/min; uploads 10/min | 300 req/min/user; AI search 30/min/user; ZIP 5/min | 600 req/min/user |
| Payload limit | 6 MB (CV upload) | 2 MB (logo, JSON) | 2 MB |
| CORS | Public SPA origin | Partner SPA origin | Admin SPA origin |
| Analytics | Moesif + Datadog | Moesif + Datadog (tenant id as metadata) | Moesif + Datadog |

---

## 4. Jobs Public API (`/public/v1`)

### 4.1 Resource summary

| Method & path | Scope | Purpose | UC |
| --- | --- | --- | --- |
| `GET /jobs` | — | Search active jobs. Filters: `q`, `location`, `country`, `workArrangement`, `category`, `type`, `level`. Returns `items`, `facets` (work arrangement, category, type, level), `total`, `nextCursor` | PUB-001, 002 |
| `GET /jobs/{jobId}` | — (optional token adds `viewer` state) | Job detail. `viewer: { bookmarked, applied, appliedAt }` when signed in | PUB-003 |
| `GET /facets` | — | Reference values with counts for active jobs (for first page load) | PUB-002 |
| `GET /locations?q=` | — | Location autocomplete from active jobs | PUB-001 |
| `GET /companies/{companyId}` | — | Public company profile + its active job count | PUB-003 |
| `GET /me` | `seeker:profile` | Name, email, photo, linked providers | PUB-004 |
| `DELETE /me` | `seeker:profile` | Request account deletion (RTBF) → **202** with request id. Needs a recent sign-in (`auth_time` ≤ 5 min) | PUB-010 |
| `GET /me/cvs` | `seeker:cv` | List CVs (filename, size, type, uploadedAt, status) | PUB-006 |
| `POST /me/cvs` | `seeker:cv` | Upload a CV (multipart). **201** with `scanStatus: pending` | PUB-006 |
| `DELETE /me/cvs/{cvId}` | `seeker:cv` | Remove a CV from the list (kept while used by an application) | PUB-006 |
| `POST /jobs/{jobId}/applications` | `seeker:apply` | Apply with `{ cvId }` → **201** / 409 / 410 | PUB-007 |
| `GET /me/applications` | `seeker:apply` | My applications: job summary, appliedAt, CV used (status not shown to seekers in v1) | PUB-007 |
| `GET /me/bookmarks` | `seeker:bookmark` | Saved jobs (job card + `available` flag) | PUB-008 |
| `PUT /me/bookmarks/{jobId}` | `seeker:bookmark` | Save (idempotent) → 204 | PUB-008 |
| `DELETE /me/bookmarks/{jobId}` | `seeker:bookmark` | Unsave → 204 | PUB-008 |
| `GET /me/alerts` · `POST /me/alerts` | `seeker:alert` | List / create an alert from the current search criteria | PUB-009 |
| `PATCH /me/alerts/{alertId}` · `DELETE …` | `seeker:alert` | Change frequency, pause/resume, delete | PUB-009 |
| `POST /alerts/unsubscribe` | — (signed token in body) | One-click unsubscribe from an email link | PUB-009 A1 |

### 4.2 Search request & response

```http
GET /public/v1/jobs?q=react&country=SG&workArrangement=remote&workArrangement=hybrid&category=engineering&level=mid-level&level=senior&limit=20
```

```json
{
  "items": [
    {
      "id": "01JEX9M3W6K8Q2T4V6X8Z0B2D4",
      "slug": "senior-react-developer",
      "title": "Senior React Developer",
      "company": { "id": "01JEX8…", "name": "Lumen Digital", "logoUrl": "https://cdn…/logos/lumen.png" },
      "location": { "city": "Singapore", "region": null, "country": "SG" },
      "workArrangement": "hybrid",
      "remoteEligibility": null,
      "salary": { "min": 7000, "max": 9500, "currency": "SGD", "period": "month" },
      "category": { "code": "engineering", "label": "Engineering" },
      "type": { "code": "full-time", "label": "Full-time" },
      "level": { "code": "senior", "label": "Senior" },
      "postedAt": "2026-12-05T08:12:00Z",
      "isNew": true
    }
  ],
  "facets": {
    "workArrangement": [ { "code": "remote", "label": "Remote", "count": 9 }, { "code": "hybrid", "label": "Hybrid", "count": 15 }, { "code": "onsite", "label": "On-site", "count": 9 } ],
    "category": [ { "code": "engineering", "label": "Engineering", "count": 42 }, { "code": "design", "label": "Design", "count": 7 } ],
    "type":     [ { "code": "full-time", "label": "Full-time", "count": 38 } ],
    "level":    [ { "code": "mid-level", "label": "Mid-level", "count": 19 }, { "code": "senior", "label": "Senior", "count": 14 } ]
  },
  "total": 33,
  "nextCursor": "eyJwIjoiMjAyNi0xMi0wNVQwODoxMjowMFoiLCJpIjoiMDFKRVg5In0"
}
```

* Results are newest first. Only `active` jobs are returned (expired, taken-down and draft jobs never are).
* **Location & country.** `location` is free text matched against city, region or country name. `country` (ISO code) returns jobs located in that country **plus remote jobs open to people living there**. For example, `country=MY` includes a Singapore-based remote role whose `remoteEligibility` is `{ "scope": "countries", "countries": ["SG","MY","LK"] }`, or any `worldwide` role.
* **Salary currency** is whatever the employer posted and may differ from the job's country (e.g. a remote role based in SG paying `USD`). The API never converts amounts. Clients always show the currency code.
* Facet counts are **disjunctive**: each group's counts ignore that group's own selection (database-design.md §4.1).
* `logoUrl` is a CDN URL for a public logo object. CVs are never public.
* Target: p95 < 2 s (SLA). Expected p95 < 300 ms with the gateway cache.

### 4.3 Apply

```http
POST /public/v1/jobs/01JEX9M3…/applications
Authorization: Bearer eyJ…
Idempotency-Key: 6f1c0e2a-…
Content-Type: application/json

{ "cvId": "01JEXA0…" }
```

| Outcome | Response |
| --- | --- |
| Success | `201` `{ "id", "jobId", "appliedAt", "cv": { "id", "filename" } }`. A confirmation email and CV ingestion event are queued through the outbox |
| Already applied | `409 ALREADY_APPLIED` with `appliedAt` |
| Job closed | `410 JOB_CLOSED` |
| CV not mine / deleted / rejected by scan | `422 VALIDATION_FAILED` on `cvId` |

To upload and apply in one go, the SPA calls `POST /me/cvs` first, then applies with the returned `cvId`. Two simple calls are easier to retry than one multipart "apply with file" endpoint.

---

## 5. Partner API (`/partner/v1`)

The tenant comes from the token on every call. "Own company" is implicit throughout.

| Method & path | Scope | Purpose | UC |
| --- | --- | --- | --- |
| `GET /me` | — | Current partner user: name, role, granted scopes, company summary. The SPA uses it to show and hide actions | PARTNER-001 |
| `GET /dashboard` | `dashboard:read` | `{ counts: { active, draft, expired, takenDown, applicantsTotal, applicantsNew }, recentApplications[] }` | PARTNER-005 |
| `GET /jobs` | `job:read` | Table rows: title, status, postedAt, expiresAt, `applicants: { total, new }`. Filter `status`, `q`; sort; page | PARTNER-005 |
| `POST /jobs` | `job:write` | Create a **draft** (all fields optional except title) → 201 + `ETag` | PARTNER-006 |
| `GET /jobs/{jobId}` | `job:read` | Full job incl. Editor.js description, `publishReadiness: { ready, missing[], recommended[] }`. `missing` blocks publishing. `recommended` (currently `salary`) doesn't block it, but the editor prompts for it | PARTNER-006 |
| `PATCH /jobs/{jobId}` | `job:write` | Partial update (JSON Merge Patch), `If-Match` required | PARTNER-006 |
| `POST /jobs/{jobId}/publish` | `job:write` | Draft → active. Checks tags, country, city (unless remote) and remote eligibility (if remote); `expiresAt` defaults to +60 days. 422 lists missing fields | PARTNER-006 |
| `POST /jobs/{jobId}/take-down` | `job:takedown` | Active → taken_down. Optional `{ reason }` | PARTNER-007 |
| `POST /jobs/{jobId}/reinstate` | `job:reinstate` | Expired/taken_down → active with `{ expiresAt }` (default +60 days) | PARTNER-007 |
| `GET /jobs/{jobId}/applications` | `application:read` | Applicant rows: name, email, appliedAt, CV filename, status, `noteCount`, `otherApplicationsCount` (own company only). Filter `status`; sort by any column | PARTNER-008 |
| `GET /jobs/{jobId}/applications/cvs.zip` | `cv:download-all` | Streamed ZIP, `001_Name_CV.pdf` naming, `MANIFEST-skipped.txt` for missing files | PARTNER-009 |
| `GET /applications/{applicationId}` | `application:read` | Application detail + status history | PARTNER-008 |
| `PUT /applications/{applicationId}/status` | `application:status` | `{ status }`. Takes effect immediately, writes history → 200 | PARTNER-008 |
| `GET /applications/{applicationId}/cv` | `cv:download` | `{ url, filename, expiresAt }`. Audit-logged | PARTNER-009 |
| `GET /applications/{applicationId}/notes` · `POST` | `note:read` / `note:write` | Application-level notes (append-only, oldest first) | PARTNER-008 |
| `GET /applicants/{applicantId}` | `application:read` | Person summary + their applications **to this company** | PARTNER-008 |
| `GET /applicants/{applicantId}/notes` · `POST` | `note:read` / `note:write` | Applicant-level notes visible to this company | PARTNER-008 |
| `GET /applicants/{applicantId}/cvs` | `application:read` | CV history **limited to CVs submitted to this company's jobs**, with "Used for" job titles | PARTNER-008 |
| `GET /applicants/{applicantId}/cvs/{cvId}` | `cv:download` | Pre-signed download | PARTNER-009 |
| `POST /applicant-search` | `applicant:search` | `{ query, limit }` → ranked results, or `422 QUERY_BLOCKED` | PARTNER-011, 012 |
| `GET /company` | `company:read` | Own company profile + `ETag` | PARTNER-010 |
| `PATCH /company` | `company:write` | `description`, `websiteUrl` (`name` is read-only → 422) | PARTNER-010 |
| `PUT /company/logo` | `company:write` | Multipart logo. The old object is deleted | PARTNER-010 |
| `GET /users` · `POST /users` | `partner-user:manage` | List / invite (`{ email, role }`). Calls the IS org user API | PARTNER-004 |
| `PATCH /users/{userId}` · `DELETE …` | `partner-user:manage` | Change role / revoke. 409 `LAST_PARTNER_ADMIN` | PARTNER-004 |

> **Why partner CV history is narrower than admin.** A seeker who applies to Company A hasn't shared their CVs with Company B. The partner view of "CVs" therefore lists only CVs submitted to the partner's own jobs. Platform admins still see the full history required by UC-ADMIN-011.

**Enterprise IdP and LDAP setup** (UC-PARTNER-002/003) is done by the Partner Admin in the **IS/Asgardeo organization console** (delegated admin). The job board doesn't re-implement identity configuration. The partner portal deep-links to it from the *Settings → Sign-in* page.

### 5.1 AI applicant search

```http
POST /partner/v1/applicant-search
{ "query": "backend engineer with 6+ years of Node.js and J2EE experience based in Austin, Texas", "limit": 20 }
```

```json
{
  "results": [
    {
      "applicantId": "01JEXB…",
      "name": "Marcus Lee",
      "location": "Austin, TX",
      "score": 0.91,
      "matched": { "skills": ["Node.js", "J2EE", "PostgreSQL"], "yearsExperience": 8 },
      "explanation": "8 years of backend development with Node.js and J2EE at two fintech firms. Based in Austin.",
      "latestCv": { "applicationId": "01JEXC…", "filename": "Marcus_Lee_CV.pdf" },
      "appliedTo": [ { "jobId": "01JEX…", "title": "Senior Backend Engineer", "status": "shortlisted" } ]
    }
  ],
  "processingCount": 2,
  "auditId": "01JEXD…"
}
```

Processing pipeline: **guardrail classifier (query only, before any CV data is touched)** → structured parse (skills, years, location) → embedding → pgvector search limited to this company's applicant pool → re-rank with `cv_profiles` → explanation. If the classifier or model is unavailable the API returns **503** and doesn't search (fail closed, UC-PARTNER-011 A3). Every query, allowed or blocked, writes to `ai_search_audit`.

---

## 6. Admin API (`/admin/v1`)

The Admin API mirrors the partner resources **without** tenant scoping, and adds cross-tenant and onboarding operations. It is published on the internal gateway only.

| Method & path | Scope | Purpose | UC |
| --- | --- | --- | --- |
| `GET /dashboard` | `dashboard:read` | Platform-wide KPIs: active jobs, jobs expiring in 7 days, untagged drafts, applications today, by company | ADMIN |
| `GET /companies` · `POST /companies` | `company:read` / `company:onboard` | List (with partner user count, active jobs) / create | ADMIN-003 |
| `GET /companies/{companyId}` · `PATCH` | `company:read` / `company:write` | View / edit **including `name`** (override) | ADMIN-012 |
| `PUT /companies/{companyId}/logo` | `company:write` | Replace logo | ADMIN-012 |
| `POST /companies/{companyId}/partner-organization` | `company:onboard` | Create and link the IS sub-organization → `iamOrganizationId` | ADMIN-003 |
| `GET /companies/{companyId}/partner-users` · `POST` | `partner-user:manage` | List / add a partner user by email + role (1:1 rule → 409) | ADMIN-003 |
| `DELETE /companies/{companyId}/partner-users/{userId}` | `partner-user:manage` | Revoke. Sessions revoked in IS. Company and jobs remain | ADMIN-004 |
| `GET /jobs` | `job:read` | All jobs, filter `companyId`, `status`, `source=partner|admin`, `missingTags=true`, `expiringWithinDays` | ADMIN-005..007 |
| `POST /jobs` | `job:write` | Create for any `companyId` | ADMIN-005 |
| `GET` · `PATCH /jobs/{jobId}` | `job:read` / `job:write` | Edit any job. The response flags `override: true` when editing a partner job; audit-logged | ADMIN-006 |
| `POST /jobs/{jobId}/publish` · `/take-down` · `/reinstate` | `job:write` / `job:takedown` / `job:reinstate` | Lifecycle on any job | ADMIN-007 |
| `GET /jobs/{jobId}/applications` · `/cvs.zip` | `application:read` / `cv:download-all` | As partner, plus `otherApplicationsCount` across **all** companies | ADMIN-008, 009 |
| `GET /applicants/{applicantId}/applications` | `application:read` | Cross-job popover: title, company, status, appliedAt, CV filename, CV download link | ADMIN-008 |
| `GET /applicants/{applicantId}/cvs` | `application:read` | Full CV history (all uploads), with "Used for" annotations | ADMIN-011 |
| `PUT /applications/{id}/status`, `GET /applications/{id}/cv`, notes endpoints | as partner | Same contracts as the Partner API | ADMIN-009..011 |
| `GET /audit-events` | `audit:read` | Filter by actor, company, action, date range | — |
| `GET /reference/{group}` · `POST` · `PATCH` | `job:write` | Manage categories / types / levels (retire, not delete) | — |

---

## 7. Events (Internal, AsyncAPI-style)

These events are published to RabbitMQ through the transactional outbox (database-design.md §3.7). They aren't exposed through APIM.

| Exchange / routing key | Producer | Consumers | Payload |
| --- | --- | --- | --- |
| `cv.uploaded` | seeker-service | cv-ingestion-worker | `{ cvId, seekerId, objectKey, sha256 }` |
| `application.submitted` | application-service | cv-ingestion-worker, notification | `{ applicationId, jobId, companyId, cvId }` |
| `application.status_changed` | application-service | (future: seeker notifications) | `{ applicationId, from, to, actor }` |
| `job.published` / `job.closed` | job-service | cache-invalidation, alert matcher | `{ jobId, companyId, status }` |
| `company.profile_updated` | company-service | cache-invalidation, logo cleanup | `{ companyId, oldLogoKey }` |
| `seeker.deletion_requested` | seeker-service | rtbf-purge | `{ requestId, seekerId }` |
| `email.send` | any | notification (SES) | `{ template, to, data }` |

Dead-letter queue: `*.dlq` per consumer, with alerting when DLQ > 0.

---

## 8. Mapping APIs to WSO2 API Manager

* Each OpenAPI file is imported as an APIM API project (`apictl import api`, stored in `apis/`). The `x-wso2-*` extensions in the files set the context, scopes per operation, throttling tier and response caching.
* The Key Manager is WSO2 IS / Asgardeo. Scopes are created in IS and bound to roles, as in §3.3.
* Subscriptions: each SPA has one APIM Application subscribed to its own API only. The admin SPA's application exists only on the internal gateway's environment.
* API lifecycle: `Created → Published` in dev. Promotion to staging and prod uses `apictl` revisions (deployment.md §3.2). Breaking changes become a new `/v2` API version.
* The Developer Portal shows the public and partner APIs (for possible future partner integrations, such as posting jobs from their ATS). The Admin API isn't listed.

## 9. Open Questions for Stakeholders

1. Should recruiters be able to **publish**, or only save drafts? (§3.3 assumption)
2. Should job seekers see their **application status** (e.g. "Shortlisted")? Not required by the brief. The API already has the data.
3. Should partners get a machine-to-machine API (client credentials) to post jobs from their own ATS? The design allows it, with no contract changes needed.
