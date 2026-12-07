-- =============================================================================
-- Awesome Job Board — V1 initial schema
-- Implements docs/database-design.md (Milestone 2).
-- Target: PostgreSQL 15+ with pgvector >= 0.7
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Extensions
-- -----------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS citext;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS vector;

-- -----------------------------------------------------------------------------
-- Runtime roles (NOLOGIN group roles; per-environment LOGIN users are granted
-- membership by infrastructure code, never by migrations).
-- -----------------------------------------------------------------------------
DO $$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['app_public','app_partner','app_admin','app_worker','app_migrator'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('CREATE ROLE %I NOLOGIN', r);
    END IF;
  END LOOP;
END $$;

ALTER ROLE app_admin BYPASSRLS;

-- -----------------------------------------------------------------------------
-- Enums
-- -----------------------------------------------------------------------------
CREATE TYPE company_status        AS ENUM ('active', 'suspended');
CREATE TYPE partner_role          AS ENUM ('partner_admin', 'partner_recruiter');
CREATE TYPE partner_user_status   AS ENUM ('invited', 'active', 'revoked');
CREATE TYPE admin_status          AS ENUM ('active', 'disabled');
CREATE TYPE seeker_status         AS ENUM ('active', 'pending_deletion', 'anonymised');
CREATE TYPE actor_type            AS ENUM ('platform_admin', 'partner_user', 'seeker', 'system');
CREATE TYPE job_status            AS ENUM ('draft', 'active', 'expired', 'taken_down');
CREATE TYPE job_status_reason     AS ENUM ('manual', 'auto_expiry', 'admin_override');
CREATE TYPE work_arrangement      AS ENUM ('onsite', 'hybrid', 'remote');
CREATE TYPE salary_period         AS ENUM ('hour', 'month', 'year');
CREATE TYPE remote_scope          AS ENUM ('country', 'countries', 'worldwide');
-- cv mime type: varchar + CHECK (the DOCX MIME type exceeds PostgreSQL's 63-byte enum label limit)
CREATE TYPE cv_scan_status        AS ENUM ('pending', 'clean', 'rejected');
CREATE TYPE cv_processing_status  AS ENUM ('processing', 'indexed', 'failed');
CREATE TYPE application_status    AS ENUM ('new', 'reviewed', 'shortlisted', 'rejected', 'selected');
CREATE TYPE ai_search_outcome     AS ENUM ('allowed', 'blocked', 'error');
CREATE TYPE alert_frequency       AS ENUM ('daily', 'weekly');
CREATE TYPE alert_status          AS ENUM ('active', 'paused', 'bounced');
CREATE TYPE rtbf_status           AS ENUM ('queued', 'in_progress', 'completed', 'failed');

-- -----------------------------------------------------------------------------
-- Shared trigger functions
-- -----------------------------------------------------------------------------
CREATE FUNCTION set_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;

-- Append-only guard: rejects UPDATE and DELETE on audit / note tables.
-- (Defence in depth on top of not granting UPDATE/DELETE to runtime roles.)
-- Exception: the RTBF purge may delete rows via CASCADE from seekers / cv_uploads;
-- it sets `app.rtbf_purge = 'on'` for its transaction.
CREATE FUNCTION reject_mutation() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' AND current_setting('app.rtbf_purge', true) = 'on' THEN
    RETURN OLD;
  END IF;
  RAISE EXCEPTION '% is append-only: % not allowed', TG_TABLE_NAME, TG_OP
    USING ERRCODE = 'insufficient_privilege';
END $$;

-- =============================================================================
-- 3.1 Tenancy & identity
-- =============================================================================
CREATE TABLE companies (
  id                   uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name                 varchar(150) NOT NULL,
  slug                 varchar(160) NOT NULL UNIQUE,
  description          varchar(500),
  website_url          varchar(2048) CHECK (website_url ~ '^https://'),
  logo_object_key      varchar(512),
  iam_organization_id  varchar(64) UNIQUE,
  status               company_status NOT NULL DEFAULT 'active',
  created_at           timestamptz NOT NULL DEFAULT now(),
  updated_at           timestamptz NOT NULL DEFAULT now()
);
CREATE TRIGGER companies_updated_at BEFORE UPDATE ON companies
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE platform_admins (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  iam_user_id   varchar(64) NOT NULL UNIQUE,
  email         citext NOT NULL UNIQUE,
  display_name  varchar(150) NOT NULL,
  status        admin_status NOT NULL DEFAULT 'active',
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now()
);
CREATE TRIGGER platform_admins_updated_at BEFORE UPDATE ON platform_admins
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE partner_users (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id      uuid NOT NULL REFERENCES companies(id),
  email           citext NOT NULL UNIQUE,          -- 1 user : 1 company
  iam_user_id     varchar(64) UNIQUE,              -- set on first login (JIT)
  display_name    varchar(150),
  role            partner_role NOT NULL,
  status          partner_user_status NOT NULL DEFAULT 'invited',
  invited_by_type actor_type,
  invited_by_id   uuid,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now(),
  revoked_at      timestamptz,
  CHECK ((status = 'revoked') = (revoked_at IS NOT NULL))
);
CREATE INDEX partner_users_company_idx ON partner_users (company_id, status);
CREATE TRIGGER partner_users_updated_at BEFORE UPDATE ON partner_users
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE seekers (
  id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  iam_user_id           varchar(64) UNIQUE,
  email                 citext UNIQUE,
  full_name             varchar(150),
  photo_url             varchar(2048),
  status                seeker_status NOT NULL DEFAULT 'active',
  last_login_at         timestamptz,
  deletion_requested_at timestamptz,
  anonymised_at         timestamptz,
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now(),
  -- PII must be present for live accounts and absent once anonymised
  CHECK (status = 'anonymised' OR (email IS NOT NULL AND iam_user_id IS NOT NULL)),
  CHECK (status <> 'anonymised' OR (email IS NULL AND full_name IS NULL AND iam_user_id IS NULL AND photo_url IS NULL))
);
CREATE TRIGGER seekers_updated_at BEFORE UPDATE ON seekers
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =============================================================================
-- 3.2 Reference data
-- =============================================================================
CREATE TABLE job_categories (
  id         smallint PRIMARY KEY,
  code       varchar(40) NOT NULL UNIQUE,
  label      varchar(80) NOT NULL,
  sort_order smallint NOT NULL DEFAULT 0,
  is_active  boolean NOT NULL DEFAULT true
);
CREATE TABLE job_types  (LIKE job_categories INCLUDING ALL);
CREATE TABLE job_levels (LIKE job_categories INCLUDING ALL);

-- =============================================================================
-- 3.3 Jobs
-- =============================================================================
CREATE TABLE jobs (
  id                          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id                  uuid NOT NULL REFERENCES companies(id),
  title                       varchar(150) NOT NULL,
  slug                        varchar(180) NOT NULL,
  description                 jsonb NOT NULL DEFAULT '{"blocks": []}'::jsonb
                              CHECK (jsonb_typeof(description->'blocks') = 'array'
                                     AND jsonb_array_length(description->'blocks') <= 500),
  description_text            text NOT NULL DEFAULT '',
  location_city               varchar(100),
  location_region             varchar(100),
  location_country            char(2) CHECK (location_country ~ '^[A-Z]{2}$'),  -- ISO 3166-1
  work_arrangement            work_arrangement,
  -- Remote jobs only: where candidates must live. 'country' = location_country,
  -- 'countries' = remote_countries, 'worldwide' = anywhere.
  remote_scope                remote_scope,
  remote_countries            char(2)[] NOT NULL DEFAULT '{}',
  salary_min                  numeric(12,2) CHECK (salary_min >= 0),
  salary_max                  numeric(12,2) CHECK (salary_max >= 0),
  -- ISO 4217. Deliberately independent of location_country (e.g. SG remote role paid in USD).
  salary_currency             char(3) CHECK (salary_currency ~ '^[A-Z]{3}$'),
  salary_period               salary_period,
  category_id                 smallint REFERENCES job_categories(id),
  job_type_id                 smallint REFERENCES job_types(id),
  job_level_id                smallint REFERENCES job_levels(id),
  status                      job_status NOT NULL DEFAULT 'draft',
  published_at                timestamptz,
  expires_at                  timestamptz,
  dormant_since               timestamptz,
  created_by_admin_id         uuid REFERENCES platform_admins(id),
  created_by_partner_user_id  uuid REFERENCES partner_users(id),  -- never exposed publicly
  version                     integer NOT NULL DEFAULT 1,
  -- Trigger-maintained (not GENERATED) because it includes the company name,
  -- which lives in another table. Weights: title A, company B, description C.
  search_vector               tsvector NOT NULL DEFAULT ''::tsvector,
  created_at                  timestamptz NOT NULL DEFAULT now(),
  updated_at                  timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT jobs_tags_required_unless_draft CHECK (
    status = 'draft' OR (category_id IS NOT NULL AND job_type_id IS NOT NULL AND job_level_id IS NOT NULL)),
  CONSTRAINT jobs_publish_dates_unless_draft CHECK (
    status = 'draft' OR (published_at IS NOT NULL AND expires_at IS NOT NULL)),
  CONSTRAINT jobs_country_required_unless_draft CHECK (
    status = 'draft' OR location_country IS NOT NULL),
  CONSTRAINT jobs_city_required_unless_remote CHECK (
    status = 'draft' OR coalesce(work_arrangement::text, '') = 'remote' OR location_city IS NOT NULL),
  CONSTRAINT jobs_remote_scope_only_for_remote CHECK (
    remote_scope IS NULL OR work_arrangement = 'remote'),
  CONSTRAINT jobs_remote_scope_required_to_publish CHECK (
    status = 'draft' OR coalesce(work_arrangement::text, '') <> 'remote' OR remote_scope IS NOT NULL),
  CONSTRAINT jobs_remote_countries_match_scope CHECK (
    (coalesce(remote_scope::text, '') = 'countries') = (cardinality(remote_countries) > 0)),
  CONSTRAINT jobs_remote_countries_format CHECK (
    array_to_string(remote_countries, ',') ~ '^([A-Z]{2}(,[A-Z]{2})*)?$'),
  CONSTRAINT jobs_salary_range CHECK (
    salary_min IS NULL OR salary_max IS NULL OR salary_min <= salary_max),
  CONSTRAINT jobs_salary_currency_with_amount CHECK (
    (salary_min IS NULL AND salary_max IS NULL) OR salary_currency IS NOT NULL),
  CONSTRAINT jobs_single_creator CHECK (
    num_nonnulls(created_by_admin_id, created_by_partner_user_id) <= 1),
  CONSTRAINT jobs_dormant_consistency CHECK (
    (status IN ('expired', 'taken_down')) = (dormant_since IS NOT NULL))
);

CREATE INDEX jobs_public_feed_idx    ON jobs (published_at DESC, id DESC) WHERE status = 'active';
CREATE INDEX jobs_search_idx         ON jobs USING gin (search_vector)    WHERE status = 'active';
CREATE INDEX jobs_facets_idx         ON jobs (category_id, job_type_id, job_level_id, work_arrangement) WHERE status = 'active';
CREATE INDEX jobs_location_idx       ON jobs (location_country, lower(location_city), lower(location_region)) WHERE status = 'active';
CREATE INDEX jobs_remote_idx         ON jobs USING gin (remote_countries) WHERE status = 'active' AND work_arrangement = 'remote';
CREATE INDEX jobs_company_status_idx ON jobs (company_id, status, updated_at DESC);
CREATE INDEX jobs_expiry_idx         ON jobs (expires_at) WHERE status = 'active';
CREATE INDEX jobs_dormant_idx        ON jobs (dormant_since) WHERE dormant_since IS NOT NULL;

CREATE FUNCTION jobs_before_write() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE company_name text;
BEGIN
  SELECT name INTO company_name FROM companies WHERE id = NEW.company_id;
  NEW.search_vector :=
       setweight(to_tsvector('english', coalesce(NEW.title, '')), 'A')
    || setweight(to_tsvector('english', coalesce(company_name, '')), 'B')
    || setweight(to_tsvector('english', coalesce(NEW.description_text, '')), 'C');
  IF TG_OP = 'UPDATE' THEN
    NEW.updated_at := now();
    NEW.version    := OLD.version + 1;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER jobs_before_write BEFORE INSERT OR UPDATE ON jobs
  FOR EACH ROW EXECUTE FUNCTION jobs_before_write();

-- Keep job search vectors in step when a company is renamed (admin-only action).
CREATE FUNCTION companies_after_rename() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  UPDATE jobs SET search_vector = search_vector WHERE company_id = NEW.id;  -- fires jobs_before_write
  RETURN NULL;
END $$;
CREATE TRIGGER companies_after_rename AFTER UPDATE OF name ON companies
  FOR EACH ROW WHEN (OLD.name IS DISTINCT FROM NEW.name)
  EXECUTE FUNCTION companies_after_rename();

CREATE TABLE job_status_history (
  id           bigserial PRIMARY KEY,
  job_id       uuid NOT NULL REFERENCES jobs(id),
  from_status  job_status,
  to_status    job_status NOT NULL,
  reason       job_status_reason NOT NULL DEFAULT 'manual',
  actor_type   actor_type NOT NULL,
  actor_id     uuid,
  occurred_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX job_status_history_job_idx ON job_status_history (job_id, occurred_at);
CREATE TRIGGER job_status_history_append_only BEFORE UPDATE OR DELETE ON job_status_history
  FOR EACH ROW EXECUTE FUNCTION reject_mutation();

-- =============================================================================
-- 3.4 CVs and AI
-- =============================================================================
CREATE TABLE cv_uploads (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  seeker_id          uuid NOT NULL REFERENCES seekers(id) ON DELETE CASCADE,
  original_filename  varchar(255) NOT NULL,
  object_key         varchar(512) NOT NULL UNIQUE,   -- never returned to clients
  mime_type          varchar(100) NOT NULL CHECK (mime_type IN (
                       'application/pdf',
                       'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
                       'application/msword')),
  size_bytes         integer NOT NULL CHECK (size_bytes BETWEEN 1 AND 5242880),
  sha256             char(64) NOT NULL,
  scan_status        cv_scan_status NOT NULL DEFAULT 'pending',
  processing_status  cv_processing_status NOT NULL DEFAULT 'processing',
  processing_error   varchar(255),
  uploaded_at        timestamptz NOT NULL DEFAULT now(),
  indexed_at         timestamptz,
  deleted_at         timestamptz
);
CREATE INDEX cv_uploads_seeker_idx ON cv_uploads (seeker_id, uploaded_at DESC);
CREATE INDEX cv_uploads_sha_idx    ON cv_uploads (seeker_id, sha256);

CREATE TABLE cv_profiles (
  cv_upload_id            uuid PRIMARY KEY REFERENCES cv_uploads(id) ON DELETE CASCADE,
  skills                  text[] NOT NULL DEFAULT '{}',
  total_years_experience  numeric(4,1),
  location_text           varchar(150),
  job_history             jsonb NOT NULL DEFAULT '[]'::jsonb,
  summary                 text,
  extracted_at            timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX cv_profiles_skills_idx ON cv_profiles USING gin (skills);

CREATE TABLE cv_chunks (
  id            bigserial PRIMARY KEY,
  cv_upload_id  uuid NOT NULL REFERENCES cv_uploads(id) ON DELETE CASCADE,
  chunk_index   smallint NOT NULL,
  content       text NOT NULL,
  embedding     vector(1536) NOT NULL,   -- dimension fixed by chosen embedding model (Open Decision #2)
  created_at    timestamptz NOT NULL DEFAULT now(),
  UNIQUE (cv_upload_id, chunk_index)
);
CREATE INDEX cv_chunks_embedding_hnsw ON cv_chunks
  USING hnsw (embedding vector_cosine_ops) WITH (m = 16, ef_construction = 64);

-- =============================================================================
-- 3.5 Applications
-- =============================================================================
CREATE TABLE applications (
  id                        uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id                    uuid NOT NULL REFERENCES jobs(id),
  company_id                uuid NOT NULL REFERENCES companies(id),  -- copied from job by trigger
  seeker_id                 uuid REFERENCES seekers(id) ON DELETE SET NULL,
  cv_upload_id              uuid REFERENCES cv_uploads(id) ON DELETE SET NULL,
  cv_filename_snapshot      varchar(255),
  applicant_name_snapshot   varchar(150),
  applicant_email_snapshot  citext,
  status                    application_status NOT NULL DEFAULT 'new',
  status_changed_at         timestamptz NOT NULL DEFAULT now(),
  anonymised                boolean NOT NULL DEFAULT false,
  applied_at                timestamptz NOT NULL DEFAULT now(),
  UNIQUE (job_id, seeker_id)
);
CREATE INDEX applications_job_applied_idx ON applications (job_id, applied_at DESC);
CREATE INDEX applications_company_status_idx ON applications (company_id, status);
CREATE INDEX applications_job_status_idx ON applications (job_id, status);
CREATE INDEX applications_seeker_idx ON applications (seeker_id);
CREATE INDEX applications_cv_idx ON applications (cv_upload_id);

CREATE FUNCTION applications_set_company() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  SELECT company_id INTO NEW.company_id FROM jobs WHERE id = NEW.job_id;
  IF NEW.company_id IS NULL THEN
    RAISE EXCEPTION 'job % not found', NEW.job_id USING ERRCODE = 'foreign_key_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER applications_set_company BEFORE INSERT OR UPDATE OF job_id ON applications
  FOR EACH ROW EXECUTE FUNCTION applications_set_company();

CREATE TABLE application_status_history (
  id                   bigserial PRIMARY KEY,
  application_id       uuid NOT NULL REFERENCES applications(id),
  from_status          application_status,
  to_status            application_status NOT NULL,
  actor_type           actor_type NOT NULL,
  actor_id             uuid,
  actor_name_snapshot  varchar(150),
  changed_at           timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX application_status_history_app_idx ON application_status_history (application_id, changed_at);
CREATE TRIGGER application_status_history_append_only BEFORE UPDATE OR DELETE ON application_status_history
  FOR EACH ROW EXECUTE FUNCTION reject_mutation();

-- Allowed note blocks: paragraph, header (h3-h6), list, code, quote; max 20 blocks.
-- Block-type and header-level validation is done by the API; the DB enforces count.
CREATE TABLE application_notes (
  id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  application_id        uuid NOT NULL REFERENCES applications(id) ON DELETE CASCADE,
  company_id            uuid NOT NULL REFERENCES companies(id),
  author_type           actor_type NOT NULL CHECK (author_type IN ('platform_admin', 'partner_user')),
  author_id             uuid NOT NULL,
  author_name_snapshot  varchar(150) NOT NULL,
  body                  jsonb NOT NULL CHECK (jsonb_typeof(body->'blocks') = 'array'
                                              AND jsonb_array_length(body->'blocks') BETWEEN 1 AND 20),
  created_at            timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX application_notes_app_idx ON application_notes (application_id, created_at);

CREATE FUNCTION application_notes_set_company() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  SELECT company_id INTO NEW.company_id FROM applications WHERE id = NEW.application_id;
  RETURN NEW;
END $$;
CREATE TRIGGER application_notes_set_company BEFORE INSERT ON application_notes
  FOR EACH ROW EXECUTE FUNCTION application_notes_set_company();
CREATE TRIGGER application_notes_append_only BEFORE UPDATE OR DELETE ON application_notes
  FOR EACH ROW EXECUTE FUNCTION reject_mutation();

CREATE TABLE applicant_notes (
  id                     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  seeker_id              uuid NOT NULL REFERENCES seekers(id) ON DELETE CASCADE,
  -- NULL = platform-admin note (admins only); otherwise visible to that company + admins
  visibility_company_id  uuid REFERENCES companies(id),
  author_type            actor_type NOT NULL CHECK (author_type IN ('platform_admin', 'partner_user')),
  author_id              uuid NOT NULL,
  author_name_snapshot   varchar(150) NOT NULL,
  body                   jsonb NOT NULL CHECK (jsonb_typeof(body->'blocks') = 'array'
                                               AND jsonb_array_length(body->'blocks') BETWEEN 1 AND 20),
  created_at             timestamptz NOT NULL DEFAULT now(),
  CHECK ((author_type = 'partner_user') = (visibility_company_id IS NOT NULL))
);
CREATE INDEX applicant_notes_seeker_idx ON applicant_notes (seeker_id, visibility_company_id, created_at);
CREATE TRIGGER applicant_notes_append_only BEFORE UPDATE OR DELETE ON applicant_notes
  FOR EACH ROW EXECUTE FUNCTION reject_mutation();

-- =============================================================================
-- AI search audit (append-only)
-- =============================================================================
CREATE TABLE ai_search_audit (
  id               bigserial PRIMARY KEY,
  company_id       uuid NOT NULL REFERENCES companies(id),
  partner_user_id  uuid NOT NULL REFERENCES partner_users(id),
  query_text       varchar(1000) NOT NULL,
  outcome          ai_search_outcome NOT NULL,
  block_category   varchar(40)[],
  result_count     integer,
  latency_ms       integer,
  created_at       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ai_search_audit_company_idx ON ai_search_audit (company_id, created_at DESC);
CREATE TRIGGER ai_search_audit_append_only BEFORE UPDATE OR DELETE ON ai_search_audit
  FOR EACH ROW EXECUTE FUNCTION reject_mutation();

-- =============================================================================
-- 3.6 Engagement
-- =============================================================================
CREATE TABLE bookmarks (
  seeker_id   uuid NOT NULL REFERENCES seekers(id) ON DELETE CASCADE,
  job_id      uuid NOT NULL REFERENCES jobs(id) ON DELETE CASCADE,
  created_at  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (seeker_id, job_id)
);

CREATE TABLE job_alerts (
  id                      uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  seeker_id               uuid NOT NULL REFERENCES seekers(id) ON DELETE CASCADE,
  name                    varchar(100) NOT NULL,
  keywords                varchar(200),
  location                varchar(150),
  category_ids            smallint[] NOT NULL DEFAULT '{}',
  job_type_ids            smallint[] NOT NULL DEFAULT '{}',
  job_level_ids           smallint[] NOT NULL DEFAULT '{}',
  frequency               alert_frequency NOT NULL,
  status                  alert_status NOT NULL DEFAULT 'active',
  unsubscribe_token_hash  char(64) NOT NULL UNIQUE,
  last_sent_at            timestamptz,
  last_run_at             timestamptz,
  created_at              timestamptz NOT NULL DEFAULT now(),
  updated_at              timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX job_alerts_due_idx ON job_alerts (frequency, last_run_at) WHERE status = 'active';
CREATE INDEX job_alerts_seeker_idx ON job_alerts (seeker_id);
CREATE TRIGGER job_alerts_updated_at BEFORE UPDATE ON job_alerts
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =============================================================================
-- 3.7 Compliance & plumbing
-- =============================================================================
CREATE TABLE audit_events (
  id           bigserial,
  occurred_at  timestamptz NOT NULL DEFAULT now(),
  actor_type   actor_type NOT NULL,
  actor_id     uuid,
  company_id   uuid,
  action       varchar(64) NOT NULL,
  entity_type  varchar(40),
  entity_id    uuid,
  metadata     jsonb NOT NULL DEFAULT '{}'::jsonb,
  request_id   varchar(64),
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);

CREATE TABLE audit_events_2026_12 PARTITION OF audit_events
  FOR VALUES FROM ('2026-12-01') TO ('2027-01-01');
CREATE TABLE audit_events_2027_01 PARTITION OF audit_events
  FOR VALUES FROM ('2027-01-01') TO ('2027-02-01');
-- Catch-all so inserts never fail if the monthly partition job falls behind.
CREATE TABLE audit_events_default PARTITION OF audit_events DEFAULT;

CREATE INDEX audit_events_company_idx ON audit_events (company_id, occurred_at DESC);
CREATE INDEX audit_events_entity_idx  ON audit_events (entity_type, entity_id);
CREATE INDEX audit_events_action_idx  ON audit_events (action, occurred_at DESC);
-- Row triggers on a partitioned table are cloned to every partition.
CREATE TRIGGER audit_events_append_only BEFORE UPDATE OR DELETE ON audit_events
  FOR EACH ROW EXECUTE FUNCTION reject_mutation();

CREATE TABLE rtbf_requests (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  seeker_id     uuid REFERENCES seekers(id) ON DELETE SET NULL,
  requested_at  timestamptz NOT NULL DEFAULT now(),
  status        rtbf_status NOT NULL DEFAULT 'queued',
  attempts      smallint NOT NULL DEFAULT 0,
  completed_at  timestamptz,
  last_error    varchar(500)
);
CREATE INDEX rtbf_requests_open_idx ON rtbf_requests (requested_at) WHERE status IN ('queued', 'in_progress', 'failed');

CREATE TABLE outbox_events (
  id              bigserial PRIMARY KEY,
  aggregate_type  varchar(40) NOT NULL,
  aggregate_id    uuid NOT NULL,
  event_type      varchar(64) NOT NULL,
  payload         jsonb NOT NULL,
  created_at      timestamptz NOT NULL DEFAULT now(),
  published_at    timestamptz
);
CREATE INDEX outbox_events_unpublished_idx ON outbox_events (id) WHERE published_at IS NULL;

-- =============================================================================
-- §5 Row-Level Security
-- Partner backend: SET LOCAL app.company_id = '<uuid>' per transaction.
-- Public backend:  SET LOCAL app.seeker_id  = '<uuid>' per transaction (if signed in).
-- app_admin has BYPASSRLS. Table owner (app_migrator / superuser) is not subject to RLS.
-- current_setting(..., true) returns NULL when unset → policy evaluates false → no rows.
-- =============================================================================
CREATE FUNCTION app_company_id() RETURNS uuid LANGUAGE sql STABLE AS
  $$ SELECT nullif(current_setting('app.company_id', true), '')::uuid $$;
CREATE FUNCTION app_seeker_id() RETURNS uuid LANGUAGE sql STABLE AS
  $$ SELECT nullif(current_setting('app.seeker_id', true), '')::uuid $$;

ALTER TABLE jobs              ENABLE ROW LEVEL SECURITY;
ALTER TABLE applications      ENABLE ROW LEVEL SECURITY;
ALTER TABLE application_notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE applicant_notes   ENABLE ROW LEVEL SECURITY;
ALTER TABLE ai_search_audit   ENABLE ROW LEVEL SECURITY;
ALTER TABLE cv_uploads        ENABLE ROW LEVEL SECURITY;
ALTER TABLE bookmarks         ENABLE ROW LEVEL SECURITY;
ALTER TABLE job_alerts        ENABLE ROW LEVEL SECURITY;
ALTER TABLE seekers           ENABLE ROW LEVEL SECURITY;

-- Partner isolation
CREATE POLICY jobs_partner ON jobs FOR ALL TO app_partner
  USING (company_id = app_company_id()) WITH CHECK (company_id = app_company_id());
CREATE POLICY applications_partner ON applications FOR ALL TO app_partner
  USING (company_id = app_company_id()) WITH CHECK (company_id = app_company_id());
CREATE POLICY application_notes_partner ON application_notes FOR ALL TO app_partner
  USING (company_id = app_company_id()) WITH CHECK (company_id = app_company_id());
CREATE POLICY applicant_notes_partner ON applicant_notes FOR ALL TO app_partner
  USING (visibility_company_id = app_company_id()) WITH CHECK (visibility_company_id = app_company_id());
CREATE POLICY ai_search_audit_partner ON ai_search_audit FOR ALL TO app_partner
  USING (company_id = app_company_id()) WITH CHECK (company_id = app_company_id());
-- Partners may read CVs / seekers only if that seeker applied to one of their jobs
-- (and only the CVs submitted to their jobs).
CREATE POLICY cv_uploads_partner ON cv_uploads FOR SELECT TO app_partner
  USING (EXISTS (SELECT 1 FROM applications a
                 WHERE a.cv_upload_id = cv_uploads.id AND a.company_id = app_company_id()));
CREATE POLICY seekers_partner ON seekers FOR SELECT TO app_partner
  USING (EXISTS (SELECT 1 FROM applications a
                 WHERE a.seeker_id = seekers.id AND a.company_id = app_company_id()));

-- Public: active jobs to everyone; seeker sees only own rows
CREATE POLICY jobs_public ON jobs FOR SELECT TO app_public USING (status = 'active');
CREATE POLICY jobs_public_own_history ON jobs FOR SELECT TO app_public   -- bookmarked/applied jobs that closed
  USING (EXISTS (SELECT 1 FROM bookmarks b WHERE b.job_id = jobs.id AND b.seeker_id = app_seeker_id())
      OR EXISTS (SELECT 1 FROM applications a WHERE a.job_id = jobs.id AND a.seeker_id = app_seeker_id()));
CREATE POLICY applications_public ON applications FOR ALL TO app_public
  USING (seeker_id = app_seeker_id()) WITH CHECK (seeker_id = app_seeker_id());
CREATE POLICY cv_uploads_public ON cv_uploads FOR ALL TO app_public
  USING (seeker_id = app_seeker_id()) WITH CHECK (seeker_id = app_seeker_id());
CREATE POLICY bookmarks_public ON bookmarks FOR ALL TO app_public
  USING (seeker_id = app_seeker_id()) WITH CHECK (seeker_id = app_seeker_id());
CREATE POLICY job_alerts_public ON job_alerts FOR ALL TO app_public
  USING (seeker_id = app_seeker_id()) WITH CHECK (seeker_id = app_seeker_id());
CREATE POLICY seekers_public ON seekers FOR ALL TO app_public
  USING (id = app_seeker_id()) WITH CHECK (id = app_seeker_id());

-- Workers: unrestricted rows, narrow grants (below)
CREATE POLICY jobs_worker ON jobs FOR ALL TO app_worker USING (true) WITH CHECK (true);
CREATE POLICY applications_worker ON applications FOR ALL TO app_worker USING (true) WITH CHECK (true);
CREATE POLICY cv_uploads_worker ON cv_uploads FOR ALL TO app_worker USING (true) WITH CHECK (true);
CREATE POLICY seekers_worker ON seekers FOR ALL TO app_worker USING (true) WITH CHECK (true);
CREATE POLICY bookmarks_worker ON bookmarks FOR ALL TO app_worker USING (true) WITH CHECK (true);
CREATE POLICY job_alerts_worker ON job_alerts FOR ALL TO app_worker USING (true) WITH CHECK (true);
CREATE POLICY applicant_notes_worker ON applicant_notes FOR ALL TO app_worker USING (true) WITH CHECK (true);
CREATE POLICY application_notes_worker ON application_notes FOR ALL TO app_worker USING (true) WITH CHECK (true);
CREATE POLICY ai_search_audit_worker ON ai_search_audit FOR SELECT TO app_worker USING (true);

-- =============================================================================
-- §7 Grants
-- =============================================================================
GRANT USAGE ON SCHEMA public TO app_public, app_partner, app_admin, app_worker;
GRANT ALL ON SCHEMA public TO app_migrator;

-- Reference data: readable by all
GRANT SELECT ON job_categories, job_types, job_levels TO app_public, app_partner, app_admin, app_worker;
GRANT INSERT, UPDATE ON job_categories, job_types, job_levels TO app_admin;

-- app_public
GRANT SELECT ON companies, jobs TO app_public;
GRANT SELECT, INSERT, UPDATE ON seekers TO app_public;
GRANT SELECT, INSERT, UPDATE ON cv_uploads, job_alerts TO app_public;
GRANT DELETE ON job_alerts TO app_public;
GRANT SELECT, INSERT, DELETE ON bookmarks TO app_public;
GRANT SELECT, INSERT ON applications TO app_public;
GRANT INSERT ON rtbf_requests, outbox_events, audit_events TO app_public;

-- app_partner
GRANT SELECT, UPDATE (description, website_url, logo_object_key) ON companies TO app_partner;
GRANT SELECT, INSERT, UPDATE ON jobs TO app_partner;
GRANT SELECT, INSERT, UPDATE ON partner_users TO app_partner;
GRANT SELECT, UPDATE (status, status_changed_at) ON applications TO app_partner;
GRANT SELECT, INSERT ON application_notes, applicant_notes, application_status_history,
                        job_status_history, ai_search_audit TO app_partner;
GRANT SELECT ON cv_uploads, cv_profiles, cv_chunks, seekers TO app_partner;
GRANT INSERT ON audit_events, outbox_events TO app_partner;

-- app_admin: everything on application tables, but append-only tables stay insert/select
GRANT SELECT, INSERT, UPDATE ON companies, platform_admins, partner_users, seekers, jobs,
  applications, cv_uploads, cv_profiles, bookmarks, job_alerts, rtbf_requests TO app_admin;
GRANT SELECT ON cv_chunks TO app_admin;
GRANT SELECT, INSERT ON application_notes, applicant_notes, application_status_history,
  job_status_history, ai_search_audit, audit_events, outbox_events TO app_admin;

-- app_worker (ingestion, expiry, purge, digests, RTBF, outbox relay)
GRANT SELECT ON companies, partner_users, platform_admins TO app_worker;
GRANT SELECT, UPDATE ON jobs, job_alerts, rtbf_requests, outbox_events TO app_worker;
GRANT SELECT, UPDATE, DELETE ON cv_uploads, seekers, bookmarks TO app_worker;
GRANT SELECT, UPDATE ON applications TO app_worker;
GRANT SELECT, INSERT, UPDATE, DELETE ON cv_profiles, cv_chunks TO app_worker;
GRANT DELETE ON job_alerts, applicant_notes TO app_worker;   -- RTBF only (guarded by app.rtbf_purge)
GRANT SELECT ON applicant_notes, application_notes TO app_worker;
GRANT INSERT ON job_status_history, audit_events TO app_worker;
GRANT DELETE ON outbox_events TO app_worker;

GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO app_public, app_partner, app_admin, app_worker;
