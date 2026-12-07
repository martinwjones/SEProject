# Product Requirements Document (PRD) — Awesome Job Board

## 1. System Vision & Objectives

The "Awesome Job Board" is a fast, streamlined, multi-tenant employment marketplace designed to bridge local job seekers with vetted partner organisations through a seamless, zero-friction discovery and application pipeline. 

## 2. Requirements Matrix by User Persona

### 2.1 Job Seeker (Anonymous & Authenticated)

* **Discovery:** Browse and search active jobs by multi-matching text keywords (title, company, description) and spatial location (city/region) with a latency under 2 seconds.
* **Navigation & Refinement:** Filter open roles instantly across three collapsible-by-default facets: Category, Job Type, and Job Level, with dynamic count updates reflecting in shareable URLs.
* **Authentication:** Passwordless single-click social login onboarding via LinkedIn, Google, or Microsoft OAuth mappings.
* **Application Pipeline:** One-click application using a single persistent, cloud-stored CV (PDF, DOCX, DOC up to 5MB) without requiring manual data-entry forms. (note file validation and security)
* **Engagement:** Save/bookmark listings for long-term monitoring and subscribe to daily or weekly automated email digests matching personalized search parameters.
* **Data Privacy (Right to Be Forgotten):** Authenticated users must have a self-service option to permanently delete their account. This must trigger an absolute purge of personal profiles and physical CV files within 24 hours.

### 2.2 Partner Company Administrator

* **Onboarding Model:** Manually provisioned by a Platform Admin (no public self-registration allowed) to maintain workspace integrity.
* **Identity Federation:** Autonomously configure corporate enterprise identity federation layers (e.g., Azure AD, Okta via SAML/OIDC) or natively synchronize corporate LDAP/Active Directory user stores.
* **Self-Service Workspace:** Fully execute publishing, editing, custom expiration setting, and manual deactivation of job listings isolated purely to their own tenant workspace.
* **Tenant Isolation:** Guaranteed boundary isolation ensuring no partner admin can view, alter, or intersect data blocks belonging to competing corporations.
* **Branding Management:** Self-manage profile assets, descriptions, and corporate web linkages with immediate reflection on the public-facing UI.

### 2.3 Partner Recruiter (Operational Sub-Role)

* **Context Mapping:** Automatically linked to a fixed parent corporate entity via metadata attributes (`company_id`) embedded globally within their access context.
* **Operational Access:** Create and edit job drafts, assign classification tags, download candidate CV packages in individual or bulk compressed (.zip) batches, and attach workflow notes.
* **Action Guardrails:** Restricted from destructive global configurations; cannot permanently delete, terminate, or reinstate active or taken-down postings without Partner Admin permission.

### 2.4 Platform Administrator

* **Global Control:** Full overriding governance over all tenant listings, company metrics, metadata configurations, and platform validation baselines.
* **Authentication Controls:** Hardened multi-factor authentication (MFA) entry utilizing local credentials backed mandatory by SMS OTP or Time-based One-Time Passwords (TOTP).
* **Talent Pool Audits:** Bidirectional auditing views showing aggregate multi-job applications across candidates, individual submission histories, cross-job indicators, and point-in-time status tracking.

### 2.5 AI-Powered Recruitment Analytics (Partner Portal)

* **Natural Language Processing:** Perform multi-variable search queries (e.g., "6+ years of Node.js experience in Austin, Texas") returning ranked candidates with clarity match highlights under 3 seconds for pools up to 10,000 files.
* **Compliance Guardrails:** Pre-execution LLM query classification filtering to actively block bias attributes (gender, age, race, religion, sexual orientation) with direct educational mitigation prompts.
* **Compliance Auditing:** Append-only transaction logging tracking user identity, timestamps, criteria vectors, and regulatory filtering outcomes.

---

## 3. Advanced Workflow State & Retention Rules

### 3.1 Candidate Progress Tracking

Candidate progress is isolated entirely at the application instance level (Job + Applicant composite key) rather than changing the global profile of the individual seeker:

* **New:** Standard baseline state upon initial asynchronous document upload.
* **Reviewed:** Document reference parsed, indexed, and evaluated by an internal operational team member.
* **Shortlisted:** Candidate advanced to candidate interview pipeline context for this specific role.
* **Rejected:** Candidate removed from consideration for this specific listing without impacting parallel applications.
* **Selected:** Final formal offer extension and target pipeline completion state.

### 3.2 Dynamic Retention and Lifecycle Policies

* **Passive Reinstatement Windows:** When a listing hits its 60-day auto-expiry, it is instantly hidden from public views. However, its relational references and vector spaces are preserved in a dormant status for a **30-day grace period**. During this window, a Partner Admin can instantly reinstate it without re-uploading text or re-running embeddings. After 30 days, a cron job executes a hard deletion of the vector rows to clear high-dimensional memory.
* **Anonymised Transaction Auditing:** If a job seeker exercises their "Right to be Forgotten", their profile and CV files are completely expunged. To preserve corporate metrics and audit logs, the transaction counters remain unchanged, but the candidate's personal identities are broken and replaced with a static tag (e.g., `[Anonymised Applicant Account]`).
* **Ingestion Guardrails:** To protect worker threads against corrupted binaries, zip bombs, or password-locked attachments, the document processor enforces a strict **10-second timeout window** per file. Files failing this verification step or basic anti-malware evaluation are dropped, returning an instant error message back to the client interface.

---

## 4. Expanded Use Cases

This section expands the stakeholder brief into numbered, testable use cases. Each use case lists the actor, preconditions, main flow, and the alternate/exception flows that the brief leaves implicit. IDs follow the `UC-<AREA>-NNN` convention already referenced in the brief (e.g., `UC-ADMIN-009`).

### 4.0 Use Case Index

| ID | Use Case | Primary Actor | Portal |
| --- | --- | --- | --- |
| UC-PUB-001 | Browse & search jobs | Anonymous / Authenticated Seeker | Public |
| UC-PUB-002 | Filter jobs by facets | Anonymous / Authenticated Seeker | Public |
| UC-PUB-003 | View job detail & share | Anonymous / Authenticated Seeker | Public |
| UC-PUB-004 | Sign up / sign in with social login | Job Seeker | Public |
| UC-PUB-005 | Link a second social provider to an existing account | Job Seeker | Public |
| UC-PUB-006 | Upload / manage CVs | Authenticated Seeker | Public |
| UC-PUB-007 | Apply to a job | Authenticated Seeker | Public |
| UC-PUB-008 | Bookmark / unbookmark a job | Authenticated Seeker | Public |
| UC-PUB-009 | Subscribe to / manage email job alerts | Authenticated Seeker | Public |
| UC-PUB-010 | Delete my account (Right to be Forgotten) | Authenticated Seeker | Public |
| UC-PARTNER-001 | Partner user sign-in (enterprise IdP / LDAP) | Partner Admin / Recruiter | Partner |
| UC-PARTNER-002 | Configure enterprise IdP (SAML/OIDC) | Partner Admin | Partner |
| UC-PARTNER-003 | Connect LDAP / Active Directory user store | Partner Admin | Partner |
| UC-PARTNER-004 | Manage partner users & roles | Partner Admin | Partner |
| UC-PARTNER-005 | View partner dashboard | Partner Admin / Recruiter | Partner |
| UC-PARTNER-006 | Create, edit & publish a job | Partner Admin / Recruiter | Partner |
| UC-PARTNER-007 | Take down / reinstate a job | Partner Admin | Partner |
| UC-PARTNER-008 | Review applicants, update status, add notes | Partner Admin / Recruiter | Partner |
| UC-PARTNER-009 | Download CVs (individual / ZIP) | Partner Admin / Recruiter | Partner |
| UC-PARTNER-010 | Manage company profile | Partner Admin | Partner |
| UC-PARTNER-011 | AI applicant search (compliant query) | Partner Admin / Recruiter | Partner |
| UC-PARTNER-012 | AI applicant search (blocked query) | Partner Admin / Recruiter | Partner |
| UC-ADMIN-001 | Sign in with password + MFA | Platform Admin | Admin |
| UC-ADMIN-002 | Sign in with magic link | Platform Admin | Admin |
| UC-ADMIN-003 | Onboard a partner company & partner admin | Platform Admin | Admin |
| UC-ADMIN-004 | Revoke partner user access | Platform Admin | Admin |
| UC-ADMIN-005 | Create & publish a job (any company) | Platform Admin | Admin |
| UC-ADMIN-006 | Edit / retag / set expiry on any job (override) | Platform Admin | Admin |
| UC-ADMIN-007 | Take down / reinstate any job | Platform Admin | Admin |
| UC-ADMIN-008 | View applicants & cross-job history | Platform Admin | Admin |
| UC-ADMIN-009 | Download applicant CVs (individual / ZIP) | Platform Admin | Admin |
| UC-ADMIN-010 | Update application status | Platform Admin | Admin |
| UC-ADMIN-011 | Applicant deep-dive (notes + CV history) | Platform Admin | Admin |
| UC-ADMIN-012 | Edit any company profile (override) | Platform Admin | Admin |
| UC-SYS-001 | Asynchronous CV ingestion & indexing | System | — |
| UC-SYS-002 | Auto-expire jobs | System (scheduler) | — |
| UC-SYS-003 | Purge dormant vectors after grace period | System (scheduler) | — |
| UC-SYS-004 | Generate & send email job-alert digests | System (scheduler) | — |
| UC-SYS-005 | Execute Right-to-be-Forgotten purge | System (scheduler) | — |

---

### 4.1 Public Portal (Job Seeker)

#### UC-PUB-001 — Browse & Search Jobs

* **Actor:** Anonymous or authenticated job seeker.
* **Preconditions:** None (no login required).
* **Main flow:**
  1. Seeker opens the homepage; all active jobs are listed newest-first.
  2. Seeker enters a keyword (matched against title, company, description) and/or a location (city/region).
  3. System returns matching active jobs in < 2 s, each card showing title, company, location, type tags, and posting date.
* **Alternate / exception flows:**
  * **A1 – No results:** Empty state "No jobs found — try different keywords" with result count 0.
  * **A2 – Expired / taken-down jobs:** Never returned, even on exact title match.
  * **A3 – Gateway cache hit:** Identical anonymous queries are served from the API Gateway response cache.
* **Postconditions:** Search terms are reflected in the URL (shareable).

#### UC-PUB-002 — Filter Jobs by Facets

* **Actor:** Anonymous or authenticated job seeker.
* **Preconditions:** Listing page is loaded.
* **Main flow:**
  1. Sidebar shows Work arrangement (Remote / Hybrid / On-site), Category, Job Type, Job Level groups, **expanded by default**, each value with a live count. *(Work arrangement added in Milestone 2 at stakeholder request.)*
  2. Seeker multi-selects values within and across groups; results update instantly.
  3. Active filters appear as removable chips and are encoded in the URL.
* **Alternate / exception flows:**
  * **A1 – Mobile (< 768px):** Filters open in a drawer/modal.
  * **A2 – Shared URL:** Opening a URL with filter parameters restores the same filtered view.
  * **A3 – Collapse:** Seeker collapses a group; state is **not** persisted across visits.

#### UC-PUB-003 — View Job Detail & Share

* **Actor:** Anonymous or authenticated job seeker.
* **Main flow:**
  1. Seeker opens a job card; detail page shows title, company, logo, location, posting date, all tags, formatted Editor.js description, and company panel.
  2. "Apply Now" is visible above the fold and sticky on scroll.
  3. Seeker clicks "Share" — URL is copied to clipboard; "Back" returns to the filtered listing.
* **Alternate / exception flows:**
  * **A1 – Job expired/taken down after link was shared:** Show "This job is no longer accepting applications" (no 500/blank page); job content not shown.
  * **A2 – Anonymous user clicks Apply/Bookmark:** Redirect to UC-PUB-004, then return to the same job and resume the action.

#### UC-PUB-004 — Sign Up / Sign In with Social Login

* **Actor:** Job seeker.
* **Preconditions:** None.
* **Main flow:**
  1. Seeker chooses LinkedIn, Google, or Microsoft.
  2. SPA performs OIDC Authorization Code + PKCE against WSO2 Identity Server / Asgardeo, which federates to the chosen provider.
  3. On first login, a local account is JIT-provisioned with name + verified email (+ photo for LinkedIn/Google). On repeat login, the existing account is used.
  4. Session persists for 30 days (refresh token); "Logout" revokes the session and clears tokens.
* **Alternate / exception flows:**
  * **A1 – Provider returns no email / unverified email:** Signup is rejected with "A verified email address is required."
  * **A2 – User cancels consent at provider:** Return to login screen, no account created.
  * **A3 – Account previously deleted (RTBF):** Treated as a brand-new account; no prior data is restored.
* **NOTES:**
  * See blog post from the Identity team: Passwordless Login in React: Passkeys, Magic Links and OTP   
  <https://wso2.com/identity-platform/learn/passwordless-login-react/>

#### UC-PUB-005 — Link a Second Social Provider

* **Actor:** Job seeker who already has an account.
* **Main flow:**
  1. Seeker signs in with a different provider that returns the **same verified email**.
  2. IAM associates the new federated identity with the existing local account (no duplicate created).
  3. Applications, CVs, bookmarks, and alerts are available regardless of provider used.
* **Alternate / exception flows:**
  * **A1 – Same name, different email:** Treated as a separate account (no linking by name).
  * **A2 – Email not verified by provider:** Linking refused to prevent account takeover.

#### UC-PUB-006 — Upload / Manage CVs

* **Actor:** Authenticated job seeker.
* **Main flow:**
  1. Seeker uploads a PDF, DOCX, or DOC file ≤ 5 MB.
  2. System validates extension, MIME type, **magic bytes**, and size; stores the file in S3 with a server-generated key; records it in `cv_uploads`.
  3. CV is selectable in a dropdown on future applications.
* **Alternate / exception flows:**
  * **A1 – Invalid type/size:** Immediate client- and server-side rejection with a specific message.
  * **A2 – Malware / password-protected / zip bomb / processing > 10 s:** File is quarantined and dropped; seeker sees "This file could not be processed."
  * **A3 – Duplicate filename:** Allowed; stored under a unique key, original filename preserved for display/download.

#### UC-PUB-007 — Apply to a Job

* **Actor:** Authenticated job seeker.
* **Preconditions:** Job is active; seeker is signed in.
* **Main flow:**
  1. Seeker clicks "Apply Now", selects an existing CV or uploads a new one (UC-PUB-006).
  2. System creates an `application` (Job + Applicant composite key) with status **New**, linked to the specific CV used.
  3. Confirmation is shown and a confirmation email is sent.
  4. A CV ingestion event is published (UC-SYS-001).
* **Alternate / exception flows:**
  * **A1 – Already applied:** Button shows "Already applied"; API returns 409.
  * **A2 – Job expired between page load and submit:** API returns 410 "This job is no longer accepting applications."
  * **A3 – Email delivery fails:** Application still succeeds; email is retried asynchronously.

#### UC-PUB-008 — Bookmark / Unbookmark a Job

* **Actor:** Authenticated job seeker.
* **Main flow:** Seeker toggles the bookmark icon on a card or detail page; state persists across sessions and devices; "Saved Jobs" page lists bookmarks in the same card layout, with remove action.
* **Alternate / exception flows:**
  * **A1 – Bookmarked job later expires:** Remains in Saved Jobs, marked "No longer available", Apply disabled.

#### UC-PUB-009 — Subscribe to / Manage Email Job Alerts

* **Actor:** Authenticated job seeker.
* **Main flow:**
  1. From a search/filter view, seeker clicks "Create alert" and chooses **daily** or **weekly**.
  2. System saves keywords, location, and facet filters as an alert subscription.
  3. Seeker can list, edit frequency, pause, or delete alerts from their account.
* **Alternate / exception flows:**
  * **A1 – One-click unsubscribe:** Every digest email contains a signed unsubscribe link that works without login.
* **Postconditions:** Subscription is processed by UC-SYS-004.

#### UC-PUB-010 — Delete My Account (Right to be Forgotten)

* **Actor:** Authenticated job seeker.
* **Main flow:**
  1. Seeker selects "Delete my account" and confirms (re-authentication required).
  2. System immediately disables login, hides the profile from partner/admin views, and queues a purge request.
  3. Confirmation email is sent; UC-SYS-005 completes the purge within 24 h.
* **Postconditions:** Profile, CV files, vectors, bookmarks, and alerts are deleted; application records remain as `[Anonymised Applicant Account]` for metrics.

---

### 4.2 Partner Portal (Partner Admin & Partner Recruiter)

#### UC-PARTNER-001 — Partner User Sign-In

* **Actor:** Partner Admin or Partner Recruiter.
* **Preconditions:** User has been explicitly provisioned/allow-listed for exactly one partner organization (UC-ADMIN-003 / UC-PARTNER-004).
* **Main flow:**
  1. User enters their work email; IAM resolves the partner organization (email-domain organization discovery).
  2. User is redirected to the organization's configured IdP (Azure AD/Okta) **or** authenticates against the connected LDAP/AD user store.
  3. Token issued contains `organization_id` and role (`PartnerAdmin` / `PartnerRecruiter`) and the matching OAuth scopes.
  4. User lands on the Partner Dashboard (UC-PARTNER-005).
* **Alternate / exception flows:**
  * **A1 – Valid corporate credentials but not allow-listed:** Access denied ("Your account is not authorized for the partner portal"); no shadow account provisioned.
  * **A2 – Corporate IdP unavailable:** Clear error; no fallback to local password.
  * **A3 – User removed from corporate directory:** Next login fails; existing session expires at token expiry.

#### UC-PARTNER-002 — Configure Enterprise IdP (SAML / OIDC)

* **Actor:** Partner Admin.
* **Main flow:**
  1. Partner Admin opens identity settings in their organization and adds an Azure AD/Okta connection (OIDC client credentials or SAML metadata).
  2. Partner Admin maps IdP claims (email, name, groups) to platform attributes/roles.
  3. Partner Admin runs a test login before enabling the connection.
* **Alternate / exception flows:**
  * **A1 – Invalid metadata/certificate:** Configuration not saved; validation message shown.
  * **A2 – IdP certificate rotation:** Partner Admin uploads new cert/metadata; old one valid until removed.
* **Postconditions:** Change is audit-logged; affects only this partner organization.

#### UC-PARTNER-003 — Connect LDAP / Active Directory User Store

* **Actor:** Partner Admin (with platform support for network connectivity).
* **Main flow:**
  1. Partner Admin registers the LDAP/AD connection (connection URL, bind user, base DN, user/group filters) as a secondary/remote user store for their organization.
  2. System tests the connection and lists sample users (read-only).
  3. Partner Admin selects which directory users/groups are allowed and maps them to `PartnerAdmin`/`PartnerRecruiter`.
* **Alternate / exception flows:**
  * **A1 – Directory unreachable:** Connection marked unhealthy; partner users from that store cannot log in; Partner Admin and Platform Admin are notified.

#### UC-PARTNER-004 — Manage Partner Users & Roles

* **Actor:** Partner Admin.
* **Main flow:** Partner Admin lists users in their organization, invites/allow-lists a recruiter by email, assigns `PartnerRecruiter` or `PartnerAdmin`, or removes access.
* **Alternate / exception flows:**
  * **A1 – User already belongs to another partner organization:** Rejected (a partner user belongs to exactly one company).
  * **A2 – Partner Admin removes their own admin role and is the last admin:** Blocked; Platform Admin must reassign.

#### UC-PARTNER-005 — View Partner Dashboard

* **Actor:** Partner Admin or Partner Recruiter.
* **Main flow:** Dashboard shows active, draft, expired/taken-down job counts, total applicants, and a job table (title, status, posting date, expiry, applicants "new / total") with links to edit and applicant list — all scoped to the user's `organization_id`.
* **Alternate / exception flows:**
  * **A1 – New partner:** Empty state "No jobs posted yet. Create your first job listing."
  * **A2 – Attempt to open platform admin URLs:** 403 at the gateway (missing scope).

#### UC-PARTNER-006 — Create, Edit & Publish a Job

* **Actor:** Partner Admin or Partner Recruiter.
* **Main flow:**
  1. User creates a job (title, Editor.js description ≤ 500 blocks, location, Category/Type/Level, optional expiry).
  2. Job is saved as **Draft**; `company_id` is taken from the token (never from the request body) and `created_by_partner_user_id` is recorded.
  3. User publishes; system validates all three tags are present; expiry defaults to 60 days if unset.
  4. Job appears on the public portal, indistinguishable from admin-posted jobs.
* **Alternate / exception flows:**
  * **A1 – Missing tags:** Publish blocked with field-level errors.
  * **A2 – Expiry in the past:** Rejected.
  * **A3 – Attempt to edit another company's job (e.g., by ID tampering):** 404 (not 403, to avoid leaking existence); attempt is audit-logged.

#### UC-PARTNER-007 — Take Down / Reinstate a Job

* **Actor:** Partner Admin only.
* **Main flow:**
  1. Partner Admin takes down an active job → immediately hidden from public.
  2. Partner Admin reinstates a taken-down or expired job → visible again, with a new expiry date.
* **Alternate / exception flows:**
  * **A1 – Recruiter attempts take-down/reinstate:** Action not shown in UI; API returns 403 (missing `job:takedown` scope).
  * **A2 – Reinstate within 30-day grace period:** Existing vectors reused, no re-embedding.
  * **A3 – Reinstate after grace period:** Allowed; applicant CVs are re-indexed asynchronously (UC-SYS-001) before appearing in AI search.

#### UC-PARTNER-008 — Review Applicants, Update Status, Add Notes

* **Actor:** Partner Admin or Partner Recruiter.
* **Main flow:**
  1. User opens a job's applicant list (own company only), sorted newest first, filterable by status.
  2. User changes an application status (New → Reviewed → Shortlisted / Rejected → Selected); change saves immediately and is audit-logged.
  3. User adds an append-only application-level or applicant-level note (Editor.js, ≤ 20 blocks).
* **Alternate / exception flows:**
  * **A1 – Applicant has applied to other companies' jobs:** Cross-job indicator shows **only** applications to this partner's jobs.
  * **A2 – Applicant anonymised (RTBF):** Row shows `[Anonymised Applicant Account]`; CV and notes unavailable.
  * **A3 – Edit/delete an existing note:** Not supported (append-only).

#### UC-PARTNER-009 — Download CVs (Individual / ZIP)

* **Actor:** Partner Admin or Partner Recruiter.
* **Main flow:** Same as UC-ADMIN-009, scoped to the partner's own jobs.
* **Alternate / exception flows:**
  * **A1 – Bulk download audit:** Every individual and ZIP download is audit-logged (user, job, count).

#### UC-PARTNER-010 — Manage Company Profile

* **Actor:** Partner Admin.
* **Main flow:** Partner Admin updates logo (old logo deleted from storage), description (≤ 500 chars plain text), and website URL; changes are visible on the public portal immediately (gateway cache for affected endpoints is invalidated).
* **Alternate / exception flows:**
  * **A1 – Attempt to change company name:** Field is read-only; API rejects.
  * **A2 – Invalid/unsafe URL (e.g., `javascript:`):** Rejected; only `https://` accepted.

#### UC-PARTNER-011 — AI Applicant Search (Compliant Query)

* **Actor:** Partner Admin or Partner Recruiter.
* **Main flow:**
  1. User enters a natural-language query (e.g., "backend engineer with 6+ years Node.js in Austin, Texas").
  2. Query is screened by the LLM guardrail classifier → **Allowed**.
  3. System runs a semantic (pgvector) + structured search restricted to applicants of the user's company.
  4. Ranked results (< 3 s for ≤ 10,000 CVs) show name, matched skills/experience, location, latest CV filename, relevance score, and "why matched" explanation.
  5. Query, user, timestamp, and outcome are written to the append-only audit log.
* **Alternate / exception flows:**
  * **A1 – No matches:** "No matching applicants found" with suggestions to broaden criteria.
  * **A2 – CVs still processing (< 60 s since upload):** Not yet searchable; result header indicates "N CVs still being processed."
  * **A3 – LLM/embedding provider unavailable:** Search fails closed with a clear message; no unscreened query is executed.

#### UC-PARTNER-012 — AI Applicant Search (Blocked Query)

* **Actor:** Partner Admin or Partner Recruiter.
* **Main flow:**
  1. User enters a query containing protected-class criteria (e.g., gender, age, religion).
  2. Classifier returns **Blocked** before any CV data is accessed.
  3. User sees a non-punitive explanation and a compliant alternative suggestion.
  4. Blocked query is audit-logged with the classification reason.
* **Alternate / exception flows:**
  * **A1 – Indirect/proxy criteria (e.g., "recent graduate under 25", "native English speaker"):** Treated as protected-class proxies and blocked.

---

### 4.3 Admin Portal (Platform Administrator)

#### UC-ADMIN-001 — Sign In with Password + MFA

* **Actor:** Platform Admin (pre-onboarded; no self-signup).
* **Main flow:**
  1. Admin opens the admin portal (separate application, separate OIDC client).
  2. Admin enters username + password, then completes SMS OTP or TOTP.
  3. Session persists for 30 days; logout clears it.
* **Alternate / exception flows:**
  * **A1 – Wrong OTP / too many attempts:** Account temporarily locked; event logged and alerted.
  * **A2 – Lost TOTP device:** Recovery via another Platform Admin resetting MFA enrolment (no self-service bypass).

#### UC-ADMIN-002 — Sign In with Magic Link

* **Actor:** Platform Admin.
* **Main flow:** Admin enters email → receives a single-use, short-lived link → clicking it completes sign-in.
* **Alternate / exception flows:**
  * **A1 – Expired or already-used link:** Rejected; admin requests a new one.

#### UC-ADMIN-003 — Onboard a Partner Company & Partner Admin

* **Actor:** Platform Admin.
* **Preconditions:** Business partnership has been formalised.
* **Main flow:**
  1. Admin creates the company record (name, logo, description, website).
  2. System creates a matching partner organization in IAM and stores its `organization_id` on the company.
  3. Admin adds a partner user by email and assigns `PartnerAdmin`; delegated admin rights for that organization are granted.
  4. Partner Admin receives an invitation email.
* **Alternate / exception flows:**
  * **A1 – Company already exists:** Admin links the existing record instead of creating a duplicate.
  * **A2 – Email already a partner user elsewhere:** Rejected (1:1 user-to-company).

#### UC-ADMIN-004 — Revoke Partner User Access

* **Actor:** Platform Admin.
* **Main flow:** Admin removes a partner user; their sessions/tokens are revoked and future logins fail.
* **Alternate / exception flows:**
  * **A1 – Last partner user removed:** Company and its jobs remain; only self-service access is removed.

#### UC-ADMIN-005 — Create & Publish a Job (Any Company)

* **Actor:** Platform Admin.
* **Main flow:** As UC-PARTNER-006, but admin selects the company; `created_by_partner_user_id` is null.

#### UC-ADMIN-006 — Edit / Retag / Set Expiry on Any Job (Override)

* **Actor:** Platform Admin.
* **Main flow:** Admin edits any job (including partner-posted), changes tags or expiry; change is audit-logged with "admin override" flag.

#### UC-ADMIN-007 — Take Down / Reinstate Any Job

* **Actor:** Platform Admin.
* **Main flow:** Admin takes down any job (immediate removal) or reinstates a taken-down/expired job. Hidden jobs remain visible in the admin view.

#### UC-ADMIN-008 — View Applicants & Cross-Job History

* **Actor:** Platform Admin.
* **Main flow:**
  1. From the job list ("3 new / 12 total"), admin opens a job's applicant table (name, email, applied date, CV filename, status), sortable by any column, newest first by default.
  2. Each row shows a cross-job indicator ("Applied to 3 jobs").
  3. Clicking it opens a popover listing every application by that person across **all** companies (title, company, status, date, CV filename, CV download link, link to that job's applicant list).
* **Alternate / exception flows:**
  * **A1 – Job has no applicants:** "No applications received yet."
  * **A2 – Job in any status (draft, expired, taken down):** Applicant view still works.

#### UC-ADMIN-009 — Download Applicant CVs (Individual / ZIP)

* **Actor:** Platform Admin (also used by UC-PARTNER-009).
* **Main flow:**
  1. Admin clicks "Download CV"; server returns a short-lived pre-signed URL (or proxied stream). The raw object key is never exposed. File is downloaded using the original `cv_filename`.
  2. Admin clicks "Download All CVs"; server streams a ZIP with disambiguated filenames (`001_Dilnoza_Perera_CV.pdf`).
* **Alternate / exception flows:**
  * **A1 – > 100 applicants:** ZIP is streamed, not buffered in memory.
  * **A2 – Missing file (orphaned reference):** Individual download returns a clear error; ZIP skips it and includes `MANIFEST-skipped.txt`.
  * **A3 – Anonymised applicant:** CV omitted (already purged).

#### UC-ADMIN-010 — Update Application Status

* **Actor:** Platform Admin.
* **Main flow:** Admin clicks the coloured status badge and selects a new status; change persists immediately and an audit record (who, when, from → to) is created. Applicant list can be filtered by status.

#### UC-ADMIN-011 — Applicant Deep-Dive (Notes + CV History)

* **Actor:** Platform Admin.
* **Main flow:**
  1. Admin opens the slide-out panel with tabs **This Application**, **Applicant: [Name]**, and **CVs**.
  2. Admin reads notes (oldest first, with author and timestamp) and adds a new append-only Editor.js note (paragraph, header h3–h6, list, code, quote; ≤ 20 blocks).
  3. CVs tab lists every upload (newest first) with size, type icon, download link, and "Used for: <job title>" annotation.
* **Alternate / exception flows:**
  * **A1 – Unsupported block type submitted (e.g., table):** Rejected by the API.
  * **A2 – Notes requested via public API:** Never exposed (no route/scope).

#### UC-ADMIN-012 — Edit Any Company Profile (Override)

* **Actor:** Platform Admin.
* **Main flow:** Admin edits any company's profile, including the company name (which partners cannot change).

---

### 4.4 System / Scheduled Use Cases

#### UC-SYS-001 — Asynchronous CV Ingestion & Indexing

* **Trigger:** CV uploaded or application submitted (event on the ingestion topic).
* **Main flow:**
  1. Worker consumes `{application_id, s3_object_key}`.
  2. Malware scan and file validation (≤ 10 s timeout).
  3. Text extraction → structured fields (skills, experience, location, job history) → chunking → embeddings → rows written to pgvector.
  4. Status moves from `processing` to `indexed` within 60 s of upload.
* **Alternate / exception flows:**
  * **A1 – Timeout / corrupt / encrypted file:** Marked `failed`; file quarantined; no retry loop.
  * **A2 – Embedding provider transient error:** Retry with exponential back-off; after N attempts → dead-letter queue + alert.
  * **A3 – Duplicate event:** Idempotent processing (keyed by `application_id` + CV hash).

#### UC-SYS-002 — Auto-Expire Jobs

* **Trigger:** Scheduled job (at least hourly).
* **Main flow:** Jobs whose expiry date has passed are moved to **Expired**, hidden from the public portal, retained in admin/partner views; gateway cache for listing endpoints is invalidated.

#### UC-SYS-003 — Purge Dormant Vectors after Grace Period

* **Trigger:** Daily scheduled job.
* **Main flow:** For jobs expired or taken down for more than 30 days, delete their vector rows. Relational records and CV files are retained.

#### UC-SYS-004 — Generate & Send Email Job-Alert Digests

* **Trigger:** Daily and weekly schedules.
* **Main flow:**
  1. For each active subscription, find jobs published since the last successful run that match its criteria.
  2. If ≥ 1 match, send a digest; if 0, send nothing (no empty digests).
  3. Record `last_sent_at` per subscription.
* **Alternate / exception flows:**
  * **A1 – Email bounce/complaint:** Subscription automatically paused.
  * **A2 – Job run fails midway:** Next run resumes from `last_sent_at` (no duplicates, no gaps).

#### UC-SYS-005 — Execute Right-to-be-Forgotten Purge

* **Trigger:** Purge request queued by UC-PUB-010 (processed at least hourly).
* **Main flow:**
  1. Delete all CV objects (including all object versions/replicas) from storage.
  2. Delete vectors, bookmarks, alerts, applicant-level notes, and the IAM user and its federated identity links.
  3. Replace personal identifiers on application records with `[Anonymised Applicant Account]`, keeping counts and statuses.
  4. Write a non-personal completion record (request ID, timestamp) to the audit log.
* **Postconditions:** Complete within 24 h of the request. Purge failures raise an alert before the SLA is breached.
