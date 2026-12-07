# Database Design — Awesome Job Board

**Milestone 2 deliverable.** This document defines the application data model. It builds on [architecture.md](architecture.md) (PostgreSQL 15+ with pgvector, S3 for binaries, RabbitMQ for events) and [requirements.md](requirements.md) (use cases `UC-*`). The executable schema is [db/migrations/V1__initial_schema.sql](../db/migrations/V1__initial_schema.sql).

> **Note on the brief:** the stakeholder brief mentions a shared MySQL database. Milestone 1 replaced this with **PostgreSQL + pgvector**, so that relational data, Editor.js JSON (`JSONB`) and CV embeddings live in one engine. The public, partner and admin backends all share this one database. Each backend gets its own database role with the least privilege it needs (see §7).

---

## 1. Design Principles

| # | Principle | How it shows up in the schema |
| --- | --- | --- |
| 1 | **Tenant isolation by default** | Every row that belongs to a partner company carries `company_id`. Partner queries always filter on it, and PostgreSQL Row-Level Security (RLS) enforces the filter as a second line of defence. |
| 2 | **Identity lives in IAM, not here** | No passwords or MFA secrets are stored. Users are linked to WSO2 Identity Server / Asgardeo by `iam_user_id` (the token's `sub`). Partner organizations are linked by `iam_organization_id`. |
| 3 | **Per-application, not per-person** | Status, the CV used, and application notes hang off `applications` (job + seeker). Applicant notes and CV history hang off the seeker. |
| 4 | **Append-only where audit matters** | Notes, status history, AI-search audit and audit events have no update or delete path. Triggers reject `UPDATE`/`DELETE`. |
| 5 | **Binaries outside the DB** | CVs and logos are stored in S3. The DB keeps only a server-generated `object_key` (never sent to browsers), the original filename, size, MIME type and SHA-256 hash. |
| 6 | **Right to be Forgotten (RTBF) by design** | Personal data is kept in a small number of columns. Purging a seeker deletes those rows and nulls those columns. Counts and statuses survive as `[Anonymised Applicant Account]`. |
| 7 | **Status is explicit** | Lifecycle states are PostgreSQL enums (`job_status`, `application_status`, …), so invalid states cannot be stored. |

**Conventions:** `snake_case` names, plural tables. Primary keys are `uuid` (UUIDv7, so they sort by time and are safe to expose in URLs). Lookup tables use `smallint`. All timestamps are `timestamptz` in UTC. Every mutable table has `created_at` / `updated_at`. Case-insensitive emails use `citext`.

---

## 2. Entity-Relationship Overview

```mermaid
erDiagram
    companies ||--o{ partner_users : "employs"
    companies ||--o{ jobs : "owns"
    platform_admins ||--o{ jobs : "created_by_admin"
    partner_users ||--o{ jobs : "created_by_partner_user"
    job_categories ||--o{ jobs : "tags"
    job_types ||--o{ jobs : "tags"
    job_levels ||--o{ jobs : "tags"
    jobs ||--o{ job_status_history : "audits"
    seekers ||--o{ cv_uploads : "uploads"
    seekers ||--o{ applications : "submits"
    jobs ||--o{ applications : "receives"
    cv_uploads ||--o{ applications : "used_for"
    applications ||--o{ application_status_history : "audits"
    applications ||--o{ application_notes : "has"
    seekers ||--o{ applicant_notes : "about"
    companies ||--o{ applicant_notes : "scoped_to"
    cv_uploads ||--|| cv_profiles : "extracted_to"
    cv_uploads ||--o{ cv_chunks : "embedded_as"
    seekers ||--o{ bookmarks : "saves"
    jobs ||--o{ bookmarks : "saved_in"
    seekers ||--o{ job_alerts : "subscribes"
    companies ||--o{ ai_search_audit : "logs"
    seekers ||--o{ rtbf_requests : "requests"
```

### Table groups

| Group | Tables | Owner service |
| --- | --- | --- |
| Tenancy & identity | `companies`, `partner_users`, `platform_admins`, `seekers` | company-service, seeker-service |
| Reference data | `job_categories`, `job_types`, `job_levels` | job-service (seeded) |
| Jobs | `jobs`, `job_status_history` | job-service |
| Applications | `applications`, `application_status_history`, `application_notes`, `applicant_notes` | application-service |
| CVs & AI | `cv_uploads`, `cv_profiles`, `cv_chunks`, `ai_search_audit` | seeker-service, cv-ingestion-worker, ai-search-service |
| Engagement | `bookmarks`, `job_alerts` | seeker-service |
| Compliance & plumbing | `audit_events`, `rtbf_requests`, `outbox_events` | all services, scheduled jobs |

---

## 3. Table Definitions

Types are PostgreSQL types. **PK** = primary key, **FK** = foreign key, **UQ** = unique.

### 3.1 Tenancy & identity

#### `companies`

Partner and non-partner hiring companies. A company becomes a *partner* when it is linked to an IAM organization (UC-ADMIN-003).

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `name` | `varchar(150)` NOT NULL | Only platform admins can change it (UC-PARTNER-010 A1) |
| `slug` | `varchar(160)` UQ NOT NULL | Used in public URLs |
| `description` | `varchar(500)` | Plain text, max 500 chars |
| `website_url` | `varchar(2048)` | `CHECK (website_url ~ '^https://')` |
| `logo_object_key` | `varchar(512)` | S3 key. The old object is deleted when the logo is replaced |
| `iam_organization_id` | `varchar(64)` UQ NULL | IS/Asgardeo sub-organization id. NULL = not a partner |
| `status` | `company_status` (`active`, `suspended`) | |
| `created_at`, `updated_at` | `timestamptz` | |

#### `partner_users`

Allow-list of partner staff. Rows exist only for users the platform or partner admin explicitly added (UC-PARTNER-001 A1).

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `company_id` | `uuid` FK → `companies` NOT NULL | |
| `email` | `citext` **UQ** NOT NULL | One user belongs to exactly one company (1:1 rule) |
| `iam_user_id` | `varchar(64)` UQ NULL | Filled on first login (JIT) |
| `display_name` | `varchar(150)` | |
| `role` | `partner_role` (`partner_admin`, `partner_recruiter`) | Mirrors the IAM role. IAM is the source of truth for tokens |
| `status` | `partner_user_status` (`invited`, `active`, `revoked`) | Revoked users are kept for note authorship |
| `invited_by_type`, `invited_by_id` | `actor_type`, `uuid` | Platform admin or partner admin |
| `created_at`, `updated_at`, `revoked_at` | `timestamptz` | |

#### `platform_admins`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `iam_user_id` | `varchar(64)` UQ NOT NULL | |
| `email` | `citext` UQ NOT NULL | |
| `display_name` | `varchar(150)` NOT NULL | Shown as note author |
| `status` | `admin_status` (`active`, `disabled`) | |
| `created_at`, `updated_at` | `timestamptz` | |

#### `seekers`

Job seekers. The profile is name and email only, "nothing more required, ever".

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `iam_user_id` | `varchar(64)` UQ NULL | NULL after RTBF purge |
| `email` | `citext` UQ NULL | Verified email from OAuth. NULL after purge |
| `full_name` | `varchar(150)` NULL | NULL after purge |
| `photo_url` | `varchar(2048)` NULL | LinkedIn/Google only |
| `status` | `seeker_status` (`active`, `pending_deletion`, `anonymised`) | |
| `last_login_at`, `deletion_requested_at`, `anonymised_at` | `timestamptz` | |
| `created_at`, `updated_at` | `timestamptz` | |

Account linking across LinkedIn, Google and Microsoft (UC-PUB-005) happens in IAM. All providers resolve to one IAM user, so to one `seekers` row.

### 3.2 Reference data (seeded, admin-editable later)

`job_categories`, `job_types`, `job_levels` all have the same shape:

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `smallint` PK | |
| `code` | `varchar(40)` UQ | Stable code used in URLs and APIs (e.g. `engineering`, `full-time`, `mid-level`) |
| `label` | `varchar(80)` | Display text |
| `sort_order` | `smallint` | |
| `is_active` | `boolean` | Retire a value without breaking old jobs |

Seed values come from the brief: **Categories**: Engineering, Sales, Marketing, Design, Operations, Finance, HR, BPO/Outsourcing, Healthcare, Education, Hospitality, Other. **Types**: Full-time, Part-time, Contract, Internship, Temporary. **Levels**: Internship, Junior, Mid-level, Senior, Lead, Executive.

### 3.3 Jobs

#### `jobs`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `company_id` | `uuid` FK → `companies` NOT NULL | Tenant key. For partners, taken from the token, never the request body |
| `title` | `varchar(150)` NOT NULL | |
| `slug` | `varchar(180)` NOT NULL | For readable URLs: `/jobs/{id}/{slug}` |
| `description` | `jsonb` NOT NULL | Editor.js document. `CHECK (jsonb_array_length(description->'blocks') <= 500)` |
| `description_text` | `text` NOT NULL | Plain text pulled from the Editor.js blocks when saved. Used for search |
| `location_city` | `varchar(100)` | |
| `location_region` | `varchar(100)` | State / county / district |
| `location_country` | `char(2)` | ISO 3166-1 alpha-2. **Required to publish.** Salary is usually set by country, so it's never left to guesswork |
| `remote_scope` | `remote_scope` (`country`, `countries`, `worldwide`) NULL | **Remote jobs only, required to publish them.** Where candidates must live: in `location_country`, in one of `remote_countries`, or anywhere |
| `remote_countries` | `char(2)[]` NOT NULL DEFAULT `'{}'` | Filled only when `remote_scope = 'countries'` (e.g. `{SG,MY,LK}`) |
| `work_arrangement` | `work_arrangement` (`onsite`, `hybrid`, `remote`) NULL | **Addition:** seekers want to filter for remote work (persona 1) |
| `salary_min`, `salary_max` | `numeric(12,2)` NULL | **Addition, optional:** persona 1 complains listings lack salary ranges |
| `salary_currency` | `char(3)` NULL | ISO 4217. **Independent of `location_country`.** A remote role based in Singapore may pay in USD. The editor defaults it from the country but it can be changed. Amounts are never converted |
| `salary_period` | `salary_period` (`hour`, `month`, `year`) NULL | |
| `category_id` | `smallint` FK NULL | Required to publish |
| `job_type_id` | `smallint` FK NULL | Required to publish |
| `job_level_id` | `smallint` FK NULL | Required to publish |
| `status` | `job_status` (`draft`, `active`, `expired`, `taken_down`) | |
| `published_at` | `timestamptz` NULL | Set on first publish. Listings sort by it |
| `expires_at` | `timestamptz` NULL | Defaults to `published_at + 60 days` when publishing |
| `dormant_since` | `timestamptz` NULL | Set on expiry or take-down. Drives the 30-day vector grace period |
| `created_by_admin_id` | `uuid` FK → `platform_admins` NULL | |
| `created_by_partner_user_id` | `uuid` FK → `partner_users` NULL | **Never exposed publicly** (brief, Feature 16) |
| `version` | `integer` NOT NULL DEFAULT 1 | Optimistic concurrency, sent as the API `ETag` |
| `search_vector` | `tsvector`, trigger-maintained | Weighted: title (A), company name (B), description (C). A trigger keeps it current, because a generated column can't read the company name from `companies`. A second trigger on `companies` refreshes the vectors of that company's jobs when it's renamed |
| `created_at`, `updated_at` | `timestamptz` | |

**Constraints**

* `CHECK (status = 'draft' OR (category_id IS NOT NULL AND job_type_id IS NOT NULL AND job_level_id IS NOT NULL))`: tags are required for anything that isn't a draft.
* `CHECK (status = 'draft' OR (published_at IS NOT NULL AND expires_at IS NOT NULL))`
* `CHECK (salary_min IS NULL OR salary_max IS NULL OR salary_min <= salary_max)`
* `CHECK (status = 'draft' OR location_country IS NOT NULL)`: a country is required to publish.
* `CHECK (status = 'draft' OR work_arrangement = 'remote' OR location_city IS NOT NULL)`: a city is required unless the job is remote. A missing work arrangement counts as on-site.
* Remote eligibility: `remote_scope` only on remote jobs; required to publish a remote job; `remote_countries` non-empty exactly when the scope is `countries`.
* ISO format checks on `location_country`, `remote_countries` and `salary_currency`.
* `CHECK (num_nonnulls(created_by_admin_id, created_by_partner_user_id) <= 1)`

**Indexes**

* `jobs_public_feed_idx` on `(published_at DESC, id)` **WHERE status = 'active'**. A partial index keeps the public listing fast and never matches hidden jobs.
* `jobs_search_idx` GIN on `search_vector` (WHERE status = 'active').
* `jobs_facets_idx` on `(category_id, job_type_id, job_level_id, work_arrangement)` WHERE status = 'active'.
* `jobs_location_idx` on `(location_country, lower(location_city), lower(location_region))` WHERE status = 'active'.
* `jobs_remote_idx` GIN on `remote_countries` WHERE status = 'active' AND work_arrangement = 'remote', used by country search.
* `jobs_company_status_idx` on `(company_id, status, updated_at DESC)` for partner and admin dashboards.
* `jobs_expiry_idx` on `(expires_at)` WHERE status = 'active', used by the auto-expiry job.

**Job lifecycle**

```mermaid
stateDiagram-v2
    [*] --> draft : create
    draft --> active : publish (tags valid)
    active --> expired : expires_at passed (cron)
    active --> taken_down : take down (Partner Admin / Platform Admin)
    expired --> active : reinstate (new expires_at)
    taken_down --> active : reinstate (new expires_at)
    active --> active : edit
```

A published job never goes back to `draft`. Edits to an active job go live straight away.

#### `job_status_history`

Append-only: `id bigserial`, `job_id`, `from_status`, `to_status`, `reason` (`manual`, `auto_expiry`, `admin_override`), `actor_type`, `actor_id`, `occurred_at`.

### 3.4 CVs and AI

#### `cv_uploads`

Every CV a seeker has uploaded. This is the source for the "CVs" tab and the CV dropdown when applying.

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `seeker_id` | `uuid` FK → `seekers` ON DELETE CASCADE | |
| `original_filename` | `varchar(255)` NOT NULL | Used as the download filename (`Dilnoza_Perera_CV.pdf`) |
| `object_key` | `varchar(512)` UQ NOT NULL | Server-generated (`cvs/{seeker_id}/{uuid}`). Never returned to clients |
| `mime_type` | `varchar(100)` + `CHECK` (PDF, DOCX, DOC MIME types) | A CHECK constraint, not an enum: the DOCX MIME type is longer than PostgreSQL's 63-byte limit for enum labels. Checked against the file's magic bytes |
| `size_bytes` | `integer` | `CHECK (size_bytes BETWEEN 1 AND 5242880)` (5 MB) |
| `sha256` | `char(64)` | Makes ingestion idempotent and catches duplicates |
| `scan_status` | `cv_scan_status` (`pending`, `clean`, `rejected`) | Malware scan, 10-second guardrail |
| `processing_status` | `cv_processing_status` (`processing`, `indexed`, `failed`) | AI ingestion (UC-SYS-001) |
| `processing_error` | `varchar(255)` NULL | |
| `uploaded_at`, `indexed_at` | `timestamptz` | |
| `deleted_at` | `timestamptz` NULL | Seeker removed it from their list. The file is kept while an application references it |

#### `cv_profiles`

Structured data extracted from a CV, one row per CV.

| Column | Type | Notes |
| --- | --- | --- |
| `cv_upload_id` | `uuid` PK, FK → `cv_uploads` ON DELETE CASCADE | |
| `skills` | `text[]` | GIN index |
| `total_years_experience` | `numeric(4,1)` | |
| `location_text` | `varchar(150)` | |
| `job_history` | `jsonb` | `[{title, employer, from, to}]` |
| `summary` | `text` | Short summary used for "why matched" explanations |
| `extracted_at` | `timestamptz` | |

#### `cv_chunks`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `bigserial` PK | |
| `cv_upload_id` | `uuid` FK ON DELETE CASCADE | |
| `chunk_index` | `smallint` | |
| `content` | `text` | |
| `embedding` | `vector(1536)` | Dimension set by the embedding model chosen in Open Decision #2 |

Index: `HNSW (embedding vector_cosine_ops)` with `m = 16, ef_construction = 64`.

**Tenant-safe AI search.** CV vectors aren't owned by a company, because a seeker may send the same CV to two companies. The search query limits candidates through `applications` before ranking:

```sql
WITH pool AS (
  SELECT DISTINCT a.cv_upload_id
  FROM applications a
  WHERE a.company_id = $company_id AND a.anonymised = false
)
SELECT c.cv_upload_id, 1 - (c.embedding <=> $query_vec) AS score
FROM cv_chunks c
JOIN pool p USING (cv_upload_id)
ORDER BY c.embedding <=> $query_vec
LIMIT 200;          -- then aggregate per seeker and re-rank with cv_profiles filters
```

With pgvector ≥ 0.8, enable `hnsw.iterative_scan = relaxed_order` so the filtered HNSW scan still returns enough rows. With pools of up to 10,000 CVs per company, an exact scan of the pool is also within the 3-second SLA. That gives a fallback if recall becomes a problem.

**Vector grace period (UC-SYS-003).** Chunks for a CV are deleted only when **every** application that uses that CV is on a job that has been dormant for more than 30 days. A CV that is still attached to an active job keeps its vectors.

#### `ai_search_audit` (append-only)

`id bigserial`, `company_id`, `partner_user_id`, `query_text` (`varchar(1000)`), `outcome` (`allowed`, `blocked`, `error`), `block_category` (e.g. `age`, `gender`), `result_count`, `latency_ms`, `created_at`. There is no update or delete path. Rows are exported to S3 Object Lock (see deployment.md §4.6).

### 3.5 Applications

#### `applications`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `job_id` | `uuid` FK → `jobs` NOT NULL | |
| `company_id` | `uuid` FK → `companies` NOT NULL | **Copied from the job** so tenant filters, RLS and AI search don't need a join. Set by trigger |
| `seeker_id` | `uuid` FK → `seekers` NULL | NULL after RTBF purge |
| `cv_upload_id` | `uuid` FK → `cv_uploads` NULL | The exact CV used. NULL after purge |
| `cv_filename_snapshot` | `varchar(255)` NULL | Filename at the time of applying. Shown in tables |
| `applicant_name_snapshot`, `applicant_email_snapshot` | NULL | From OAuth when applying. Replaced with `[Anonymised Applicant Account]` / NULL on purge |
| `status` | `application_status` (`new`, `reviewed`, `shortlisted`, `rejected`, `selected`) DEFAULT `new` | |
| `status_changed_at` | `timestamptz` | |
| `anonymised` | `boolean` DEFAULT false | |
| `applied_at` | `timestamptz` NOT NULL | |

* `UNIQUE (job_id, seeker_id)` stops double applications (the API returns 409 "Already applied"). NULL seekers after purge don't clash.
* Indexes: `(job_id, applied_at DESC)`, `(company_id, status)`, `(seeker_id)`, `(job_id, status)`.
* "3 new / 12 total" = `count(*) FILTER (WHERE status = 'new')` grouped by `job_id`. It's served from the index above, with no counter columns to drift.

#### `application_status_history` (append-only)

`id bigserial`, `application_id`, `from_status`, `to_status`, `actor_type`, `actor_id`, `actor_name_snapshot`, `changed_at`. This makes status changes auditable.

#### `application_notes` (append-only)

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `application_id` | `uuid` FK ON DELETE CASCADE | |
| `company_id` | `uuid` | Copied from the application, for RLS |
| `author_type` | `actor_type` (`platform_admin`, `partner_user`) | |
| `author_id` | `uuid` | |
| `author_name_snapshot` | `varchar(150)` | Still shows correctly after a partner user is revoked |
| `body` | `jsonb` | Editor.js. Max 20 blocks. Allowed blocks: paragraph, header (h3–h6), list, code, quote. The API checks this and a `CHECK` enforces the block count |
| `created_at` | `timestamptz` | |

#### `applicant_notes` (append-only)

Notes about the *person*, shared across their applications.

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `seeker_id` | `uuid` FK ON DELETE CASCADE | Deleted on RTBF |
| `visibility_company_id` | `uuid` FK NULL | **NULL = written by a platform admin, only platform admins can see it.** Otherwise only that company (and platform admins) can see it |
| `author_type`, `author_id`, `author_name_snapshot`, `body`, `created_at` | | as above |

> **Design decision (tenant isolation on person-level notes).** The brief makes applicant notes "shared across all their applications". Partner portals now have the same notes feature, so a note written by Company A's recruiter must never be visible to Company B, even when both have the same applicant. `visibility_company_id` scopes partner notes to the author's company. Platform admins can see every note.

### 3.6 Engagement

#### `bookmarks`

`seeker_id` + `job_id` (composite PK), `created_at`. A bookmarked job that later expires stays in the list. The API flags it `available: false` (UC-PUB-008 A1).

#### `job_alerts`

| Column | Type | Notes |
| --- | --- | --- |
| `id` | `uuid` PK | |
| `seeker_id` | `uuid` FK ON DELETE CASCADE | |
| `name` | `varchar(100)` | Auto-generated, e.g. "React · Singapore · Mid-level" |
| `keywords` | `varchar(200)` NULL | |
| `location` | `varchar(150)` NULL | |
| `category_ids`, `job_type_ids`, `job_level_ids` | `smallint[]` | Empty array = any |
| `frequency` | `alert_frequency` (`daily`, `weekly`) | |
| `status` | `alert_status` (`active`, `paused`, `bounced`) | Bounce or complaint pauses the alert automatically |
| `unsubscribe_token_hash` | `char(64)` UQ | Signed one-click unsubscribe link, no login needed |
| `last_sent_at`, `last_run_at` | `timestamptz` | The digest resumes from `last_run_at`, so there are no gaps or duplicates |
| `created_at`, `updated_at` | `timestamptz` | |

### 3.7 Compliance & plumbing

#### `audit_events` (append-only)

A general audit trail: admin overrides, CV downloads (single and ZIP), company profile changes, partner user changes, cross-tenant access attempts (UC-PARTNER-006 A3).

`id bigserial`, `occurred_at`, `actor_type`, `actor_id`, `company_id` NULL, `action` (`job.override_edit`, `cv.download`, `cv.download_zip`, `company.profile_update`, `tenant.access_denied`, …), `entity_type`, `entity_id`, `metadata jsonb`, `request_id` (correlation id from the gateway). Partitioned by month (`occurred_at`).

#### `rtbf_requests`

`id`, `seeker_id` NULL (set to NULL when finished), `requested_at`, `status` (`queued`, `in_progress`, `completed`, `failed`), `attempts`, `completed_at`, `last_error`. The `rtbf-purge` job alerts if any request is more than 20 hours old.

#### `outbox_events` (transactional outbox)

`id bigserial`, `aggregate_type`, `aggregate_id`, `event_type` (`application.submitted`, `cv.uploaded`, `job.published`, `email.send`, …), `payload jsonb`, `created_at`, `published_at` NULL.

Services write the business row and its outbox row **in the same transaction**. A relay then publishes to RabbitMQ. So an application can never be saved without its confirmation email and CV-ingestion event, or the reverse (UC-PUB-007 A3).

---

## 4. Key Queries

### 4.1 Public search with facet counts (UC-PUB-001/002)

```sql
-- $q, $loc, $cats[], $types[], $levels[]; cursor = (published_at, id) of the last row
SELECT j.id, j.title, j.slug, c.name AS company, c.logo_object_key,
       j.location_city, j.location_region, j.work_arrangement,
       jt.code AS type, jl.code AS level, jc.code AS category, j.published_at
FROM jobs j
JOIN companies c ON c.id = j.company_id
JOIN job_types jt ON jt.id = j.job_type_id
JOIN job_levels jl ON jl.id = j.job_level_id
JOIN job_categories jc ON jc.id = j.category_id
WHERE j.status = 'active'
  AND ($q   IS NULL OR j.search_vector @@ websearch_to_tsquery('english', $q))
  AND ($loc IS NULL OR lower(j.location_city) = lower($loc) OR lower(j.location_region) = lower($loc)
       OR j.location_country = $loc_country_code)            -- "Singapore" resolved to SG by the service
  AND ($country IS NULL                                       -- jobs in the country, or remote jobs open to it
       OR j.location_country = $country
       OR (j.work_arrangement = 'remote' AND (j.remote_scope = 'worldwide'
           OR (j.remote_scope = 'countries' AND j.remote_countries @> ARRAY[$country]::char(2)[]))))
  AND (cardinality($work)   = 0 OR j.work_arrangement = ANY($work))
  AND (cardinality($cats)   = 0 OR j.category_id  = ANY($cats))
  AND (cardinality($types)  = 0 OR j.job_type_id  = ANY($types))
  AND (cardinality($levels) = 0 OR j.job_level_id = ANY($levels))
  AND (j.published_at, j.id) < ($cursor_ts, $cursor_id)
ORDER BY j.published_at DESC, j.id DESC
LIMIT 20;
```

Facet counts use **disjunctive faceting** across the four groups (Work arrangement, Category, Type, Level). The count for each Category value applies every *other* filter group but not the Category filter itself. So picking "Engineering" doesn't make "Design" show 0, and multi-select stays useful. Counts come from one `GROUPING SETS` query over the same filtered set. Results are cached at the gateway for anonymous traffic (60 s TTL).

### 4.2 Partner dashboard (UC-PARTNER-005)

```sql
SELECT j.id, j.title, j.status, j.published_at, j.expires_at,
       count(a.id)                                  AS applicants_total,
       count(a.id) FILTER (WHERE a.status = 'new')  AS applicants_new
FROM jobs j
LEFT JOIN applications a ON a.job_id = j.id
WHERE j.company_id = $company_id
GROUP BY j.id
ORDER BY j.updated_at DESC;
```

### 4.3 Cross-job indicator (UC-ADMIN-008, UC-PARTNER-008 A1)

```sql
SELECT a.seeker_id, count(*) AS applied_count
FROM applications a
WHERE a.seeker_id = ANY($seeker_ids_on_page)
  AND ($company_id IS NULL OR a.company_id = $company_id)   -- partners see only their own company
GROUP BY a.seeker_id;
```

---

## 5. Tenant Isolation in Depth

There are three layers. A failure in one is caught by the next.

1. **Gateway (APIM):** partner APIs need partner scopes. Admin APIs are on a separate gateway route that needs admin scopes.
2. **Service (Ballerina):** `company_id` comes from the validated JWT (`organization_id` → `companies.iam_organization_id`). Every partner repository method takes `companyId` as a required parameter and adds `WHERE company_id = $companyId`. If a row isn't found in the tenant, the service returns **404** (not 403), so it doesn't reveal that the row exists. It also writes a `tenant.access_denied` audit event.
3. **Database (RLS):** the partner backend connects as role `app_partner` and runs `SET LOCAL app.company_id = '<uuid>'` in every transaction. RLS policies on `jobs`, `applications`, `application_notes`, `applicant_notes`, `ai_search_audit` restrict rows to `company_id = current_setting('app.company_id')::uuid`. The admin backend connects as `app_admin` with `BYPASSRLS`. The public backend connects as `app_public`, with RLS policies that expose only `jobs.status = 'active'` and the seeker's own rows.

```sql
ALTER TABLE jobs ENABLE ROW LEVEL SECURITY;
CREATE POLICY jobs_partner_isolation ON jobs
  FOR ALL TO app_partner
  USING      (company_id = current_setting('app.company_id')::uuid)
  WITH CHECK (company_id = current_setting('app.company_id')::uuid);
```

The CI "tenant isolation regression suite" (deployment.md §3.3) runs against both layers 2 and 3.

---

## 6. Data Lifecycle & Retention

| Data | Trigger | Action | Use case |
| --- | --- | --- | --- |
| Active job past `expires_at` | `job-auto-expiry` every 15 min | `status → expired`, set `dormant_since`, history row, invalidate gateway cache | UC-SYS-002 |
| Vectors for dormant jobs | `vector-grace-purge` daily | Delete `cv_chunks` for CVs used only on jobs dormant > 30 days | UC-SYS-003 |
| Seeker deletes account | `rtbf_requests` queued | Within 24 h: delete S3 objects (every version), `cv_uploads` (cascades to profiles and chunks), `bookmarks`, `job_alerts`, `applicant_notes`. Null PII on `applications` and set `anonymised = true`. Null PII on `seekers` and set `status = anonymised`. Delete the IAM user | UC-SYS-005 |
| Application notes for anonymised applicants | RTBF | **Kept** (they are the company's own assessment and can't be edited), but the UI hides them with the applicant shown as anonymised. *To confirm with Legal.* | UC-PARTNER-008 A2 |
| Audit events, AI-search audit | — | Kept for 7 years (proposal). Monthly partitions are exported to S3 Object Lock, then old partitions are dropped | — |
| Outbox rows | Relay | Deleted 7 days after `published_at` | — |
| Replaced company logo | Profile update | Old S3 object deleted after the DB commit (outbox event) | UC-PARTNER-010 |

---

## 7. Database Roles

| Role | Used by | Privileges |
| --- | --- | --- |
| `app_public` | job-service (public routes), seeker-service | Read active jobs and reference data. Read and write own seeker rows only (RLS on `app.seeker_id`) |
| `app_partner` | partner routes in job-, application-, company-, ai-search-service | Read and write tenant rows under RLS. No access to `platform_admins` or `rtbf_requests` |
| `app_admin` | admin-api | All application tables, `BYPASSRLS` |
| `app_worker` | cv-ingestion-worker, scheduled jobs | Narrow grants per job (e.g. the ingestion worker writes `cv_profiles`/`cv_chunks` only). The RTBF job has delete rights on PII tables |
| `app_migrator` | Flyway | DDL owner. Never used at runtime |

No role has `UPDATE` or `DELETE` on the append-only tables. Triggers enforce this as well, in case grants are changed by mistake. The one exception is the RTBF purge: the trigger allows `DELETE` only inside a transaction that has run `SET LOCAL app.rtbf_purge = 'on'`, which only the `rtbf-purge` job does (as `app_worker`). This makes the documented cascade deletes of a seeker's notes possible.

---

## 8. Migration & Evolution

* Flyway migrations live in `db/migrations/` (`V{n}__description.sql`), and CI runs them on an ephemeral `pgvector/pgvector` container (deployment.md §3.2).
* Changes follow **expand → migrate → contract**, so an app rollback never needs a DB rollback.
* The embedding dimension is fixed per model. Switching models means adding `embedding_v2`, re-indexing in the background, then dropping the old column.

## 9. Open Questions for Stakeholders

1. Should a job have **one** category or several? (Designed as one, which gives cleaner facets. Changing to many means a `job_category_links` table.)
2. Retention of application notes after RTBF (§6). Legal needs to confirm.
3. Audit retention period (7 years proposed).
4. Are salary range and work arrangement mandatory to publish, or optional? (Designed as optional, shown when present.)
5. Should the public board show an **approximate converted salary** (e.g. "≈ SGD 7,600") next to foreign-currency pay? Designed as **no**: the posted currency is always shown as-is, because exchange rates go stale and a converted figure can read as a promise.
6. Countries are stored as ISO codes and checked against the ISO list in the service (no `countries` table). Country names come from `Intl.DisplayNames` in the SPAs. A table is only needed if we later want per-country settings (e.g. default currency overrides).
