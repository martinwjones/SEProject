-- =============================================================================
-- Awesome Job Board — local development seed data (NOT a migration).
-- Synthetic data only. Loaded by .devcontainer/post-create.sh / `make seed`.
-- Idempotent: wipes application data (not reference data) before loading.
-- =============================================================================
BEGIN;

SET LOCAL app.rtbf_purge = 'on';   -- allow cascade deletes through append-only tables
TRUNCATE outbox_events, rtbf_requests, audit_events, ai_search_audit,
         applicant_notes, application_notes, application_status_history,
         applications, bookmarks, job_alerts, cv_chunks, cv_profiles, cv_uploads,
         job_status_history, jobs, partner_users, platform_admins, seekers, companies
  RESTART IDENTITY CASCADE;

-- -----------------------------------------------------------------------------
-- Companies
--   c…01 Lumen Digital    — partner, enterprise OIDC IdP (mock-oidc stands in for Okta/Azure AD)
--   c…02 Northbridge BPO  — partner, LDAP user store (openldap)
--   c…03 Harbour Health   — non-partner, jobs posted by platform admin
-- -----------------------------------------------------------------------------
INSERT INTO companies (id, name, slug, description, website_url, logo_object_key, iam_organization_id) VALUES
  ('c0000000-0000-4000-8000-000000000001', 'Lumen Digital', 'lumen-digital',
   'Product engineering consultancy building web and mobile platforms for fintech and retail clients across APAC.',
   'https://lumen.example.com', 'logos/lumen-digital.png', 'org-lumen-digital'),
  ('c0000000-0000-4000-8000-000000000002', 'Northbridge BPO', 'northbridge-bpo',
   'Customer experience and back-office outsourcing partner with 180 staff across London and Manchester.',
   'https://northbridge.example.co.uk', 'logos/northbridge-bpo.png', 'org-northbridge-bpo'),
  ('c0000000-0000-4000-8000-000000000003', 'Harbour Health', 'harbour-health',
   'Community healthcare provider running clinics in Sydney and Melbourne.',
   'https://harbourhealth.example.com.au', 'logos/harbour-health.png', NULL);

-- -----------------------------------------------------------------------------
-- People
-- -----------------------------------------------------------------------------
INSERT INTO platform_admins (id, iam_user_id, email, display_name) VALUES
  ('a0000000-0000-4000-8000-000000000001', 'iam-admin-jennifer', 'jennifer.fernando@awesomejobs.example', 'Jennifer Fernando');

INSERT INTO partner_users (id, company_id, email, iam_user_id, display_name, role, status, invited_by_type, invited_by_id) VALUES
  ('d0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000002', 'nadeeka.wijesinghe@northbridge.example.co.uk',
   'iam-nadeeka', 'Nadeeka Wijesinghe', 'partner_admin', 'active', 'platform_admin', 'a0000000-0000-4000-8000-000000000001'),
  ('d0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000002', 'james.carter@northbridge.example.co.uk',
   'iam-james', 'James Carter', 'partner_recruiter', 'active', 'partner_user', 'd0000000-0000-4000-8000-000000000001'),
  ('d0000000-0000-4000-8000-000000000003', 'c0000000-0000-4000-8000-000000000001', 'priya.raman@lumen.example.com',
   'iam-priya', 'Priya Raman', 'partner_admin', 'active', 'platform_admin', 'a0000000-0000-4000-8000-000000000001'),
  ('d0000000-0000-4000-8000-000000000004', 'c0000000-0000-4000-8000-000000000001', 'tom.okafor@lumen.example.com',
   NULL, 'Tom Okafor', 'partner_recruiter', 'invited', 'partner_user', 'd0000000-0000-4000-8000-000000000003');

INSERT INTO seekers (id, iam_user_id, email, full_name, photo_url, last_login_at) VALUES
  ('e0000000-0000-4000-8000-000000000001', 'iam-dilnoza', 'dilnoza.perera@mail.example', 'Dilnoza Perera',
   'https://avatars.example/dilnoza.jpg', now() - interval '2 hours'),
  ('e0000000-0000-4000-8000-000000000002', 'iam-marcus', 'marcus.lee@mail.example', 'Marcus Lee', NULL, now() - interval '1 day'),
  ('e0000000-0000-4000-8000-000000000003', 'iam-aisha', 'aisha.rahman@mail.example', 'Aisha Rahman', NULL, now() - interval '3 days');

-- -----------------------------------------------------------------------------
-- Jobs: 12 active, 1 expired, 1 taken down, 1 draft
-- -----------------------------------------------------------------------------
INSERT INTO jobs (id, company_id, title, slug, description, description_text,
                  location_city, location_region, location_country, work_arrangement, remote_scope,
                  salary_min, salary_max, salary_currency, salary_period,
                  category_id, job_type_id, job_level_id, status,
                  published_at, expires_at, dormant_since,
                  created_by_admin_id, created_by_partner_user_id)
SELECT j.id::uuid, j.company_id::uuid, j.title, j.slug,
       jsonb_build_object('time', 0, 'version', '2.30.0', 'blocks', jsonb_build_array(
         jsonb_build_object('type', 'header',    'data', jsonb_build_object('text', 'About the role', 'level', 3)),
         jsonb_build_object('type', 'paragraph', 'data', jsonb_build_object('text', j.blurb)),
         jsonb_build_object('type', 'header',    'data', jsonb_build_object('text', 'What you bring', 'level', 3)),
         jsonb_build_object('type', 'list',      'data', jsonb_build_object('style', 'unordered', 'items', to_jsonb(j.bullets))))),
       j.blurb || ' ' || array_to_string(j.bullets, ' '),
       j.city, j.region, j.country, j.arrangement::work_arrangement,
       CASE WHEN j.arrangement = 'remote' THEN 'country'::remote_scope END,
       j.smin, j.smax, j.cur, j.period::salary_period,
       j.cat, j.typ, j.lvl, j.status::job_status,
       CASE WHEN j.status = 'draft' THEN NULL ELSE now() - make_interval(days => j.age_days) END,
       CASE WHEN j.status = 'draft' THEN NULL
            WHEN j.status = 'expired' THEN now() - interval '3 days'
            ELSE now() - make_interval(days => j.age_days) + interval '60 days' END,
       CASE WHEN j.status = 'expired' THEN now() - interval '3 days'
            WHEN j.status = 'taken_down' THEN now() - interval '1 day' END,
       j.by_admin::uuid, j.by_partner::uuid
FROM (VALUES
  -- id, company, title, slug, blurb, bullets, city, region, country, arrangement, smin, smax, cur, period, cat, type, level, status, age_days, by_admin, by_partner
  ('b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001','Senior React Developer','senior-react-developer',
   'Lead front-end delivery for a regional digital bank, shipping fast, accessible React experiences.',
   ARRAY['5+ years React and TypeScript','Experience with design systems','Mentoring mid-level engineers'],
   'Singapore',NULL,'SG','hybrid',7000,9500,'SGD','month',1,1,4,'active',1,NULL,'d0000000-0000-4000-8000-000000000003'),
  ('b0000000-0000-4000-8000-000000000002','c0000000-0000-4000-8000-000000000001','Full-stack Engineer (Node.js)','full-stack-engineer-nodejs',
   'Build APIs and React front ends for retail loyalty platforms.',
   ARRAY['3+ years Node.js','React or Vue','PostgreSQL'],
   'Singapore',NULL,'SG','remote',5500,7500,'SGD','month',1,1,3,'active',2,NULL,'d0000000-0000-4000-8000-000000000003'),
  ('b0000000-0000-4000-8000-000000000003','c0000000-0000-4000-8000-000000000001','Product Designer','product-designer',
   'Own end-to-end product design for a mobile wallet used by two million people.',
   ARRAY['Portfolio of shipped mobile work','Figma and prototyping','User research'],
   'Singapore',NULL,'SG','hybrid',6000,8000,'SGD','month',4,1,3,'active',4,NULL,'d0000000-0000-4000-8000-000000000003'),
  ('b0000000-0000-4000-8000-000000000004','c0000000-0000-4000-8000-000000000001','Engineering Manager','engineering-manager',
   'Lead onshore and offshore squads delivering a core banking modernisation programme.',
   ARRAY['People leadership across time zones','Background in product management','Hands-on with cloud platforms'],
   'Singapore',NULL,'SG','onsite',11000,14000,'SGD','month',1,1,5,'active',6,NULL,NULL),
  ('b0000000-0000-4000-8000-000000000005','c0000000-0000-4000-8000-000000000001','Graduate Software Engineer','graduate-software-engineer',
   'Join our 2027 graduate cohort with structured mentoring and rotations.',
   ARRAY['Degree in Computer Science or similar','Curiosity and teamwork'],
   'Sydney','NSW','AU','hybrid',75000,85000,'AUD','year',1,1,2,'active',3,NULL,'d0000000-0000-4000-8000-000000000003'),
  ('b0000000-0000-4000-8000-000000000006','c0000000-0000-4000-8000-000000000002','Customer Experience Team Lead','customer-experience-team-lead',
   'Lead a team of 12 advisors supporting a UK energy supplier.',
   ARRAY['2+ years leading contact-centre teams','Coaching mindset','Comfortable with KPIs'],
   'London','Greater London','GB','onsite',34000,38000,'GBP','year',8,1,5,'active',1,NULL,'d0000000-0000-4000-8000-000000000001'),
  ('b0000000-0000-4000-8000-000000000007','c0000000-0000-4000-8000-000000000002','Customer Support Advisor','customer-support-advisor',
   'Help customers by phone, chat and email for a household-name retailer.',
   ARRAY['Clear communicator','Calm under pressure'],
   'Manchester','Greater Manchester','GB','onsite',12.50,13.50,'GBP','hour',8,2,2,'active',2,NULL,'d0000000-0000-4000-8000-000000000002'),
  ('b0000000-0000-4000-8000-000000000008','c0000000-0000-4000-8000-000000000002','Workforce Planning Analyst','workforce-planning-analyst',
   'Forecast demand and schedule 180 advisors across two sites.',
   ARRAY['Excel and SQL','Experience with WFM tools'],
   'Manchester','Greater Manchester','GB','hybrid',32000,36000,'GBP','year',5,1,3,'active',5,NULL,'d0000000-0000-4000-8000-000000000002'),
  ('b0000000-0000-4000-8000-000000000009','c0000000-0000-4000-8000-000000000002','Senior Backend Engineer','senior-backend-engineer',
   'Build the integration layer connecting our CRM, telephony and client systems.',
   ARRAY['6+ years Node.js or Java/J2EE','Event-driven architecture','API design'],
   'London','Greater London','GB','remote',70000,85000,'GBP','year',1,1,4,'active',3,NULL,'d0000000-0000-4000-8000-000000000001'),
  ('b0000000-0000-4000-8000-000000000010','c0000000-0000-4000-8000-000000000002','HR Generalist (12-month contract)','hr-generalist-contract',
   'Support the HR Lead across the full employee lifecycle.',
   ARRAY['CIPD level 5','Employment law knowledge'],
   'London','Greater London','GB','hybrid',38000,42000,'GBP','year',7,3,3,'active',8,NULL,'d0000000-0000-4000-8000-000000000001'),
  ('b0000000-0000-4000-8000-000000000011','c0000000-0000-4000-8000-000000000003','Registered Nurse','registered-nurse',
   'Provide primary care in a busy community clinic.',
   ARRAY['AHPRA registration','2+ years clinical experience'],
   'Sydney','NSW','AU','onsite',90000,105000,'AUD','year',9,1,3,'active',2,'a0000000-0000-4000-8000-000000000001',NULL),
  ('b0000000-0000-4000-8000-000000000012','c0000000-0000-4000-8000-000000000003','Clinic Receptionist (Part-time)','clinic-receptionist-part-time',
   'Welcome patients and manage bookings three days a week.',
   ARRAY['Customer service experience','Medical terminology a plus'],
   'Melbourne','VIC','AU','onsite',32,36,'AUD','hour',9,2,2,'active',7,'a0000000-0000-4000-8000-000000000001',NULL),
  ('b0000000-0000-4000-8000-000000000013','c0000000-0000-4000-8000-000000000001','QA Automation Engineer','qa-automation-engineer',
   'Automate end-to-end tests for web and mobile apps.',
   ARRAY['Playwright or Cypress','CI pipelines'],
   'Singapore',NULL,'SG','hybrid',5000,6500,'SGD','month',1,3,3,'expired',63,NULL,'d0000000-0000-4000-8000-000000000003'),
  ('b0000000-0000-4000-8000-000000000014','c0000000-0000-4000-8000-000000000002','Sales Development Representative','sales-development-representative',
   'Generate pipeline for our outsourcing services. (Role filled.)',
   ARRAY['Outbound prospecting','CRM hygiene'],
   'London','Greater London','GB','hybrid',30000,34000,'GBP','year',2,1,2,'taken_down',20,NULL,'d0000000-0000-4000-8000-000000000001'),
  ('b0000000-0000-4000-8000-000000000015','c0000000-0000-4000-8000-000000000002','Quality Assurance Coach','quality-assurance-coach',
   'Draft: review calls and coach advisors on quality standards.',
   ARRAY['Contact-centre QA experience'],
   'Manchester','Greater Manchester','GB',NULL,NULL,NULL,NULL,NULL,8,NULL,NULL,'draft',0,NULL,'d0000000-0000-4000-8000-000000000002')
) AS j(id, company_id, title, slug, blurb, bullets, city, region, country, arrangement, smin, smax, cur, period,
       cat, typ, lvl, status, age_days, by_admin, by_partner);

-- A remote role based in Singapore, open to SG/MY/LK residents, paid in USD:
-- currency is independent of the job's country.
UPDATE jobs SET remote_scope = 'countries', remote_countries = ARRAY['SG','MY','LK'],
                salary_min = 4200, salary_max = 5600, salary_currency = 'USD'
WHERE id = 'b0000000-0000-4000-8000-000000000002';
-- A worldwide remote role.
UPDATE jobs SET remote_scope = 'worldwide'
WHERE id = 'b0000000-0000-4000-8000-000000000009';

INSERT INTO job_status_history (job_id, from_status, to_status, reason, actor_type, actor_id, occurred_at) VALUES
  ('b0000000-0000-4000-8000-000000000013', 'active', 'expired', 'auto_expiry', 'system', NULL, now() - interval '3 days'),
  ('b0000000-0000-4000-8000-000000000014', 'active', 'taken_down', 'manual', 'partner_user', 'd0000000-0000-4000-8000-000000000001', now() - interval '1 day');

-- -----------------------------------------------------------------------------
-- CVs (objects live in MinIO bucket `cvs` locally; keys are synthetic)
-- -----------------------------------------------------------------------------
INSERT INTO cv_uploads (id, seeker_id, original_filename, object_key, mime_type, size_bytes, sha256,
                        scan_status, processing_status, uploaded_at, indexed_at) VALUES
  ('f0000000-0000-4000-8000-000000000001','e0000000-0000-4000-8000-000000000001','Dilnoza_Perera_CV.pdf',
   'cvs/e0000000-0000-4000-8000-000000000001/f0000000-0000-4000-8000-000000000001','application/pdf',248120,
   encode(sha256('dilnoza-cv-1'),'hex'),'clean','indexed', now() - interval '20 days', now() - interval '20 days'),
  ('f0000000-0000-4000-8000-000000000002','e0000000-0000-4000-8000-000000000001','Dilnoza_Perera_CV_Frontend.pdf',
   'cvs/e0000000-0000-4000-8000-000000000001/f0000000-0000-4000-8000-000000000002','application/pdf',231004,
   encode(sha256('dilnoza-cv-2'),'hex'),'clean','indexed', now() - interval '2 days', now() - interval '2 days'),
  ('f0000000-0000-4000-8000-000000000003','e0000000-0000-4000-8000-000000000002','Marcus_Lee_CV.pdf',
   'cvs/e0000000-0000-4000-8000-000000000002/f0000000-0000-4000-8000-000000000003','application/pdf',198332,
   encode(sha256('marcus-cv-1'),'hex'),'clean','indexed', now() - interval '5 days', now() - interval '5 days'),
  ('f0000000-0000-4000-8000-000000000004','e0000000-0000-4000-8000-000000000003','Aisha_Rahman_Resume.docx',
   'cvs/e0000000-0000-4000-8000-000000000003/f0000000-0000-4000-8000-000000000004',
   'application/vnd.openxmlformats-officedocument.wordprocessingml.document',88410,
   encode(sha256('aisha-cv-1'),'hex'),'clean','processing', now() - interval '30 seconds', NULL);

INSERT INTO cv_profiles (cv_upload_id, skills, total_years_experience, location_text, job_history, summary) VALUES
  ('f0000000-0000-4000-8000-000000000001', ARRAY['React','Node.js','TypeScript','PostgreSQL'], 3, 'Singapore',
   '[{"title":"Software Engineer","employer":"ShopNow","from":"2023-01","to":null}]', 'Mid-level full-stack engineer, React and Node.js.'),
  ('f0000000-0000-4000-8000-000000000002', ARRAY['React','TypeScript','Design systems','Accessibility'], 3, 'Singapore',
   '[{"title":"Software Engineer","employer":"ShopNow","from":"2023-01","to":null}]', 'Front-end focused engineer with design-system experience.'),
  ('f0000000-0000-4000-8000-000000000003', ARRAY['Node.js','J2EE','Java','PostgreSQL','Kafka'], 8, 'London',
   '[{"title":"Senior Backend Engineer","employer":"PayCo","from":"2019-03","to":null}]', 'Backend engineer, 8 years Node.js and J2EE in fintech.');

-- -----------------------------------------------------------------------------
-- Applications (company_id filled by trigger)
-- -----------------------------------------------------------------------------
INSERT INTO applications (id, job_id, seeker_id, cv_upload_id, cv_filename_snapshot,
                          applicant_name_snapshot, applicant_email_snapshot, status, applied_at, status_changed_at) VALUES
  ('aa000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','e0000000-0000-4000-8000-000000000001',
   'f0000000-0000-4000-8000-000000000002','Dilnoza_Perera_CV_Frontend.pdf','Dilnoza Perera','dilnoza.perera@mail.example',
   'shortlisted', now() - interval '1 day', now() - interval '6 hours'),
  ('aa000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000002','e0000000-0000-4000-8000-000000000001',
   'f0000000-0000-4000-8000-000000000001','Dilnoza_Perera_CV.pdf','Dilnoza Perera','dilnoza.perera@mail.example',
   'new', now() - interval '20 hours', now() - interval '20 hours'),
  ('aa000000-0000-4000-8000-000000000003','b0000000-0000-4000-8000-000000000009','e0000000-0000-4000-8000-000000000001',
   'f0000000-0000-4000-8000-000000000001','Dilnoza_Perera_CV.pdf','Dilnoza Perera','dilnoza.perera@mail.example',
   'reviewed', now() - interval '2 days', now() - interval '1 day'),
  ('aa000000-0000-4000-8000-000000000004','b0000000-0000-4000-8000-000000000009','e0000000-0000-4000-8000-000000000002',
   'f0000000-0000-4000-8000-000000000003','Marcus_Lee_CV.pdf','Marcus Lee','marcus.lee@mail.example',
   'shortlisted', now() - interval '3 days', now() - interval '2 days'),
  ('aa000000-0000-4000-8000-000000000005','b0000000-0000-4000-8000-000000000006','e0000000-0000-4000-8000-000000000003',
   'f0000000-0000-4000-8000-000000000004','Aisha_Rahman_Resume.docx','Aisha Rahman','aisha.rahman@mail.example',
   'new', now() - interval '30 seconds', now() - interval '30 seconds'),
  ('aa000000-0000-4000-8000-000000000006','b0000000-0000-4000-8000-000000000014','e0000000-0000-4000-8000-000000000002',
   'f0000000-0000-4000-8000-000000000003','Marcus_Lee_CV.pdf','Marcus Lee','marcus.lee@mail.example',
   'rejected', now() - interval '15 days', now() - interval '10 days');

INSERT INTO application_status_history (application_id, from_status, to_status, actor_type, actor_id, actor_name_snapshot, changed_at) VALUES
  ('aa000000-0000-4000-8000-000000000001','new','shortlisted','partner_user','d0000000-0000-4000-8000-000000000003','Priya Raman', now() - interval '6 hours'),
  ('aa000000-0000-4000-8000-000000000003','new','reviewed','partner_user','d0000000-0000-4000-8000-000000000002','James Carter', now() - interval '1 day'),
  ('aa000000-0000-4000-8000-000000000004','new','reviewed','partner_user','d0000000-0000-4000-8000-000000000002','James Carter', now() - interval '2 days 4 hours'),
  ('aa000000-0000-4000-8000-000000000004','reviewed','shortlisted','partner_user','d0000000-0000-4000-8000-000000000001','Nadeeka Wijesinghe', now() - interval '2 days'),
  ('aa000000-0000-4000-8000-000000000006','new','rejected','partner_user','d0000000-0000-4000-8000-000000000001','Nadeeka Wijesinghe', now() - interval '10 days');

-- Notes (company_id on application_notes filled by trigger)
INSERT INTO application_notes (application_id, company_id, author_type, author_id, author_name_snapshot, body, created_at) VALUES
  ('aa000000-0000-4000-8000-000000000004', 'c0000000-0000-4000-8000-000000000002', 'partner_user', 'd0000000-0000-4000-8000-000000000002', 'James Carter',
   '{"blocks":[{"type":"paragraph","data":{"text":"Strong J2EE background; phone screen booked for Thursday."}}]}', now() - interval '2 days 3 hours'),
  ('aa000000-0000-4000-8000-000000000004', 'c0000000-0000-4000-8000-000000000002', 'partner_user', 'd0000000-0000-4000-8000-000000000001', 'Nadeeka Wijesinghe',
   '{"blocks":[{"type":"paragraph","data":{"text":"Agree — shortlisting. Please share the CV with the MD."}}]}', now() - interval '2 days');

INSERT INTO applicant_notes (seeker_id, visibility_company_id, author_type, author_id, author_name_snapshot, body, created_at) VALUES
  ('e0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000002', 'partner_user', 'd0000000-0000-4000-8000-000000000002', 'James Carter',
   '{"blocks":[{"type":"paragraph","data":{"text":"Salary expectation: £80k. Available with 1 month notice."}}]}', now() - interval '2 days'),
  ('e0000000-0000-4000-8000-000000000001', NULL, 'platform_admin', 'a0000000-0000-4000-8000-000000000001', 'Jennifer Fernando',
   '{"blocks":[{"type":"paragraph","data":{"text":"Applied to two partners this week — avoid conflicting outreach."}}]}', now() - interval '12 hours');

-- -----------------------------------------------------------------------------
-- Engagement
-- -----------------------------------------------------------------------------
INSERT INTO bookmarks (seeker_id, job_id, created_at) VALUES
  ('e0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', now() - interval '3 days'),
  ('e0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000004', now() - interval '2 days'),
  ('e0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000013', now() - interval '30 days');  -- now expired

INSERT INTO job_alerts (seeker_id, name, keywords, location, category_ids, job_level_ids, frequency, unsubscribe_token_hash, last_run_at) VALUES
  ('e0000000-0000-4000-8000-000000000001', 'React · Singapore · Mid-level/Senior', 'react', 'Singapore',
   '{1}', '{3,4}', 'daily', encode(sha256('dev-unsub-dilnoza-1'), 'hex'), now() - interval '18 hours');

-- -----------------------------------------------------------------------------
-- Audit samples
-- -----------------------------------------------------------------------------
INSERT INTO ai_search_audit (company_id, partner_user_id, query_text, outcome, block_category, result_count, latency_ms, created_at) VALUES
  ('c0000000-0000-4000-8000-000000000002', 'd0000000-0000-4000-8000-000000000002',
   'backend engineer with 6+ years of Node.js and J2EE experience', 'allowed', NULL, 1, 840, now() - interval '1 day'),
  ('c0000000-0000-4000-8000-000000000002', 'd0000000-0000-4000-8000-000000000002',
   'female UX designer in her late twenties', 'blocked', ARRAY['gender','age'], NULL, 210, now() - interval '1 day');

INSERT INTO audit_events (actor_type, actor_id, company_id, action, entity_type, entity_id, metadata) VALUES
  ('partner_user', 'd0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000002',
   'cv.download', 'application', 'aa000000-0000-4000-8000-000000000004', '{"filename":"Marcus_Lee_CV.pdf"}');

COMMIT;
