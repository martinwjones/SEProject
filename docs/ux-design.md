# UX Design — Awesome Job Board

**Milestone 2 deliverable.** This document sets out the user experience for the three portals, how each one serves its personas, and the design system they share.

**Interactive prototype:** [Awesome Job Board — UX Design (Milestone 2)](https://claude.ai/artifact/1fL569QE5X5xbz3uftK62f). It has 11 clickable screens on four canvas pages (Public, Partner, Admin, Design system). The source for each screen is kept in [docs/ux/canvas/](ux/canvas/) for version control.

Related: [api-design.md](api-design.md) (each screen maps to API calls) and [database-design.md](database-design.md).

---

## 1. Design Principles

The vision is *"a lean, fast job board, with zero friction"*. Every screen is judged against five principles.

| # | Principle | What it means in practice |
| --- | --- | --- |
| 1 | **Content first, chrome last** | White cards on a soft grey canvas, one accent colour (primary blue `#2448C2`), no decorative imagery. The job, the applicant or the number is the hero. |
| 2 | **Ask only when it's needed** | Anonymous users can do everything except act. Sign-in appears only when someone applies, saves or creates an alert, then the action finishes on its own. Forms ask for the minimum (apply = choose a CV). |
| 3 | **Instant feedback, no "Submit" for filters** | Filters, status changes and bookmarks apply immediately and confirm with a short toast. Shareable URLs reflect state. |
| 4 | **Show only what you can do** | The UI hides actions a role can't perform (the brief requires this). It doesn't grey them out, which would invite clicks that fail. A single line of help text explains who can (for example "Taking down a job is done by your Partner Admin"). |
| 5 | **Every state is designed** | Each list has an empty state, each action an error state. Edge cases from the use cases (job closed after sharing, already applied, anonymised applicant, blocked AI query) all have a screen. |

---

## 2. Personas → Portals → Key Journeys

| Persona | Portal | What they need most | How the design answers it | Prototype screen |
| --- | --- | --- | --- | --- |
| **Anne Preston**: anonymous graduate, exploring | Public | Look around without signing up; avoid being overwhelmed | No sign-in wall. Filters with live counts narrow hundreds of jobs to a handful. "Junior" and "Internship" are one tap away. Counts of 0 are muted, so dead ends are visible before clicking. | Search & filter (signed out) |
| **Dilnoza Perera**: mid-level engineer, on mobile | Public | Fast mobile use, salary and remote info, CV uploaded once, alerts | Cards show salary, work arrangement, type and level up front. Apply is one dialog: pick a saved CV, submit. Sticky Apply bar on mobile. "Email me jobs like these" turns the current search into an alert. | Job detail & apply, Mobile, My account |
| **Nadeeka Wijesinghe**: Partner Admin, HR lead | Partner | Self-serve jobs, applicant counts at a glance, company profile, team | The dashboard is her landing page: KPI tiles, then a jobs table with **"9 new / 41 total"**. Take down and reinstate need a confirmation. Only she sees Company profile, Team & roles and Sign-in settings. | Partner dashboard (role = Partner Admin) |
| **James Carter**: Partner Recruiter | Partner | Create and edit jobs fast, screen applicants, CVs, notes, and no risky buttons | Same portal, with destructive actions removed. A job editor with a live publish checklist. An applicant table with inline status, one-click CV and ZIP download, and a notes panel. AI search to shortlist. | Dashboard (role = Recruiter), Applicants, Job editor, AI search |
| **Jennifer Fernando**: Platform Admin | Admin (internal) | Keep the board clean: tagging, expiry, takedowns, onboarding partners | Dark-sidebar "INTERNAL" shell. Quick views for **Needs tags** and **Expiring in 7 days**. An override notice when editing a partner's job. A three-step onboarding wizard. | All jobs, Onboard a partner |

### 2.1 Journey: Anne → Dilnoza (anonymous browse to applying in under 30 seconds)

```mermaid
flowchart LR
    A[Home / search<br/>no login] -->|tick filters| B[Results update<br/>chips + URL]
    B -->|open card| C[Job detail]
    C -->|Apply now| D{Signed in?}
    D -- no --> E[Sign-in dialog<br/>LinkedIn · Google · Microsoft]
    E -->|OAuth, returns to same job| F
    D -- yes --> F[Choose saved CV<br/>or upload new]
    F -->|Submit| G[Confirmation<br/>+ email]
    C -->|Save| D
```

* **Return-to:** the SPA stores the pending action (apply, save, alert) before redirecting to the IdP and finishes it afterwards (UC-PUB-003 A2).
* **Duplicates:** after applying, the button turns into a green **Already applied** state showing which CV was used.
* **Closed jobs:** a shared link to an expired job shows a calm banner, "This job is no longer accepting applications", with "See similar jobs". It never shows an error page.

### 2.2 Journey: partner recruiter screening

```mermaid
flowchart LR
    D[Dashboard<br/>9 new / 41] --> L[Applicant table<br/>filter: New]
    L -->|status badge| S[Shortlisted<br/>saved instantly]
    L -->|name / notes| P[Slide-out panel<br/>This application · Applicant · CVs]
    P --> N[Add note<br/>append-only]
    L -->|Download all CVs| Z[ZIP streamed]
    D --> AI[AI search<br/>plain-language query]
    AI -->|result| L
```

### 2.3 Journey: platform admin onboarding a partner

Company details → sign-in method (enterprise IdP / LDAP / let their admin decide) → invite Partner Admin → done. Each step is a single short form. Duplicate checks (existing company, email already used by another partner) run inline, so mistakes surface before submitting.

---

## 3. Information Architecture

### Public portal (React SPA, mobile-first)

```text
/                      Find jobs (search + filters; state in URL: ?q=&location=&category=&type=&level=)
/jobs/:id/:slug        Job detail (Apply, Save, Copy link)
/saved                 Saved jobs                ┐
/applications          My applications           │ signed in
/alerts                Job alerts                │ (one "My account" area with tabs)
/cvs                   My CVs                    │
/account               Sign-in methods, Delete my account ┘
/signin?returnTo=…     Sign-in dialog route (deep-linkable)
```

### Partner portal (React SPA, desktop-first, works on tablet/phone)

```text
/                      Dashboard (landing page)
/jobs, /jobs/new, /jobs/:id            Jobs table · editor
/jobs/:id/applicants                   Applicants (+ panel ?applicant=:id&tab=notes)
/search                                AI applicant search
/company               Company profile           ┐
/team                  Team & roles              │ Partner Admin only (hidden for recruiters)
/settings/sign-in      Deep link to IS org console ┘
```

### Admin portal (separate React SPA, internal network only)

```text
/jobs                  All jobs (quick views: needs tags, expiring, hidden, all)
/applicants            Applicant search, cross-job popover
/companies, /companies/new             Companies & partners · onboarding wizard
/tags                  Reference data
/audit                 Audit log
```

---

## 4. Screen Inventory & Rationale

| Screen | Key decisions | Requirement / UC |
| --- | --- | --- |
| **Search & filter (desktop)** | Large keyword + location bar (city, region or country). **Four filter groups: Work arrangement (Remote / Hybrid / On-site), Category, Job type, Job level.** Work arrangement comes first because it's short and it's the filter Dilnoza cares about most (stakeholder decision, 7 Dec 2026). Searching a country also shows remote jobs open to people there. Remote cards read "Remote · open to Singapore, Malaysia, Sri Lanka". Salary always shows its currency code (e.g. USD on a Singapore-based remote role) and is never converted. Sidebar groups have chevrons and are **always expanded on load** (not remembered). Counts are disjunctive, so other options never drop to 0 because of your own pick. Active filters show as removable chips with "Clear all". Results show newest first with a "New" badge for < 24 h. | Job Listing & Search, Filtering. UC-PUB-001/002 |
| **Mobile search** | **Jobs come first.** Filters sit behind a collapsed **Filters** bar above the results, showing the number of active filters. Tapping it expands the filter groups inline as large pill toggles. **"Show N jobs"** collapses them again, so the user sees the result count before closing. Active filters stay visible as chips above the results while the panel is collapsed. The panel starts collapsed on every visit (desktop keeps the always-expanded sidebar the brief asks for). Stakeholder decision, 7 Dec 2026. | Filtering AC "Mobile: filters collapse into a drawer or modal". UC-PUB-002 A1 |
| **Job detail** | Two columns on desktop with a **sticky Apply card**. Tags in the primary tint. The company panel sits under the Apply card. "Back to results" keeps the filters in the label. Share = copy link with a toast. | Job Detail Page. UC-PUB-003 |
| **Apply dialog** | Two steps at most (sign in → choose CV). The CV list shows type, date, size and "last used for…". Uploading a new CV happens in the same dialog. The confirmation names the CV sent and mentions the email. | Apply to Job. UC-PUB-006/007 |
| **My account** | Tabs: Saved / Applications / Alerts / CVs / Account. Saved jobs that have closed stay listed as **"No longer available"** with no Apply button. Account deletion needs a typed confirmation plus a fresh sign-in, and states the 24-hour purge. | Save/Bookmark, Email Alerts, RTBF. UC-PUB-008/009/010 |
| **Partner dashboard** | Four KPI tiles (active, drafts, expired/taken down, applicants + new). Jobs table filtered by status, with "**new** / total" linking to applicants. Expiry warnings in amber. Empty state for new partners. | Partner Dashboard. UC-PARTNER-005 |
| **Applicants** | Status filter chips with counts. **Status badge is a dropdown** that saves immediately. Cross-job chip "Applied to 2 jobs" opens a popover limited to this company. CV download per row. "Download all CVs (.zip)". Anonymised applicants shown as such. | View Applicants, Status, CV Download. UC-PARTNER-008/009 |
| **Applicant panel** | Slide-out panel keeps the table visible. Tabs: **This application** / **Applicant: name** / **CVs**. Each notes tab explains who can see it. The editor is a minimal Editor.js toolbar (heading, list, quote, code). "Notes can't be edited or deleted" is stated up front. | Applicant Deep-Dive Panel. UC-ADMIN-011 / PARTNER-008 |
| **Job editor** | Work arrangement comes first, because it changes the location fields. **Country is a required select**. City is required for on-site and hybrid jobs and optional for remote ones. Choosing **Remote** shows **"Who can apply?"**: only people in the job's country, people in selected countries, or anyone. **Currency is its own select**: it defaults from the country ("From country"), and if the employer changes it the hint says "Differs from country", so a USD salary on a Singapore-based remote role is deliberate. **Salary is encouraged but not required** (persona pain point: "listings often lack basic info (salary range…)"): the fields are labelled *Recommended*, an amber prompt appears while they're empty, the checklist shows an amber "Salary range — Recommended" item, the preview card shows "No pay shown", and Publish asks once, *"Publish without a salary?"*, with **Add a salary range** as the main button and *Publish anyway* as the other. Sticky action bar (Save draft / Publish). A **live "Ready to publish?" checklist**: Publish stays disabled and shows "(1 missing)" until the tags are complete. Type and level are tap-to-select pills. A preview card shows how the job will look on the board. Expiry help text: "Leave empty → 60 days after publishing". | Job Lifecycle, Partner Job Mgmt. UC-PARTNER-006 |
| **AI search** | One large plain-language box with example prompts. Results show a match bar, "why matched" text, matched-skill chips and the latest CV. A **blocked query** gets a calm, non-punitive card: it names the characteristic, confirms no data was searched, and offers a one-click compliant rewrite. A processing count shows when new CVs aren't indexed yet. | AI-Powered Applicant Search. UC-PARTNER-011/012 |
| **Admin: all jobs** | Dark sidebar + INTERNAL badge. Quick-view tiles act as filters. Company and "Posted by" filters (partner vs admin, from `created_by_partner_user_id`, admin-only). Editing a partner's job shows an **Admin override** notice. | Job Lifecycle (admin), override authority. UC-ADMIN-005..007 |
| **Admin: onboard partner** | A four-step stepper. Sign-in method chosen in plain language (enterprise IdP / LDAP / let their admin decide). The 1:1 user-to-company rule is stated on the invite step. | Feature 15. UC-ADMIN-003 |

---

## 5. Responsive Strategy

Breakpoints follow the acceptance criteria (320 / 768 / 1200 px).

| Element | Mobile 320–767 | Tablet 768–1199 | Desktop ≥ 1200 |
| --- | --- | --- | --- |
| Search bar | Stacked fields, 44 px | One row, wrapping | One row |
| Filters (4 groups) | Collapsed "Filters" bar above results; expands inline; "Show N jobs" collapses it | Sidebar beside results | Sidebar (240–280 px) |
| Job card | Logo, title, company, 2 tags, age | Full tags, salary right-aligned | Same, with bookmark |
| Job detail | Single column, **sticky bottom Apply bar** | Apply card above description | Sticky Apply card on the right |
| Partner/admin sidebar | Collapses to a top menu | Narrow sidebar | Full sidebar |
| Data tables | Horizontal scroll in a container. Key column first | Same | Full width, max 1240 px |
| Slide-out panel | Full-screen sheet | 480 px panel | 480 px panel |
| KPI tiles | 1 per row | 2 per row | 4 per row (`auto-fit, minmax(200px, 1fr)`) |

Layouts use flex-wrap and `auto-fit` grids rather than device-specific templates, so in-between widths also work. The CI Lighthouse budget (deployment.md §3.2) covers mobile performance.

---

## 6. Design System Summary

The full board is on the **Design system** page of the prototype.

* **Type:** Inter. Page title 28/700, section 18/600, card title 16/600, body 15/400 at 1.6 line height, UI 14, labels 12/600 caps.
* **Colour:** ink `#101828`, secondary `#475467` (7.6:1), muted `#667085` (4.8:1), canvas `#F6F7F9`, surface `#FFFFFF`, border `#E4E7EC`, primary `#2448C2` (7.4:1 on white), primary tint `#EEF2FF`.
* **Application status:** New grey, Reviewed blue, Shortlisted green, Rejected red, Selected orange (as in the brief). Every badge carries its word as well as its colour.
* **Job status:** Draft grey, Active green, Expired amber, Taken down red.
* **Shape & spacing:** 4 px grid. Radius 8 (controls), 10–12 (cards), pill (chips). Touch targets ≥ 44 px.
* **Portal identity:** Public has a top bar and an airy layout. Partner has a white sidebar with the **partner's own logo**, which reinforces tenant context. Admin has a dark sidebar with an amber **INTERNAL** badge and denser rows.
* **Implementation:** tokens become CSS variables in a shared `packages/ui` library used by all three SPAs. Components to build: Button, Field, Select, Chip/FilterChip, Badge (status), Card, DataTable (sortable, scroll container), SlideOver, Dialog, Toast, Tabs, Stepper, EmptyState, EditorJs wrapper.

---

## 7. Accessibility (WCAG 2.2 AA target)

* Real `<button>`, `<a>`, `<label>` + `<input>` elements throughout. Filters are native checkboxes, so they work with keyboard and screen readers without extra work.
* Contrast: all text pairs ≥ 4.5:1, including 12 px muted labels.
* Status is never shown by colour alone. Badges carry text, and checklist items carry ✓/! plus hidden "done/missing" text.
* Dialogs and slide-overs use `role="dialog"`, `aria-modal`, trap focus and return it to the trigger. The result count is in an `aria-live="polite"` region, so screen-reader users hear "33 jobs" after filtering.
* Toggle buttons expose `aria-pressed`, collapsible groups `aria-expanded`, tabs `role="tab"` + `aria-selected`.
* Respects `prefers-reduced-motion` (only small transitions are used).
* Tested with axe in CI (Playwright) plus a manual VoiceOver/TalkBack pass before each milestone demo.

---

## 8. Content & Tone

* Plain, warm and short. "Takes about 30 seconds — just pick a CV." "We never send empty digests."
* Errors say what happened and what to do next, never blame the user. The AI guardrail message explains the rule and offers a compliant rewrite.
* No internal jargon on public screens: "Sign in", not "Authenticate". "No longer available", not "Expired (status=expired)".

---

## 9. How Each Screen Maps to the API

| Screen action | API call (see [api-design.md](api-design.md)) |
| --- | --- |
| Load search, tick filter | `GET /public/v1/jobs?…` (items + facets in one response) |
| Bookmark | `PUT/DELETE /public/v1/me/bookmarks/{jobId}` |
| Apply | `GET /me/cvs` → optional `POST /me/cvs` → `POST /jobs/{id}/applications` |
| Create alert | `POST /public/v1/me/alerts` with current query |
| Partner dashboard | `GET /partner/v1/me` (scopes → visible actions) + `GET /dashboard` + `GET /jobs` |
| Change status | `PUT /partner/v1/applications/{id}/status` |
| Notes panel | `GET/POST /applications/{id}/notes`, `GET/POST /applicants/{id}/notes`, `GET /applicants/{id}/cvs` |
| Download all CVs | `GET /partner/v1/jobs/{id}/applications/cvs.zip` |
| Publish checklist | `GET /partner/v1/jobs/{id}` → `publishReadiness` · `POST /jobs/{id}/publish` |
| AI search | `POST /partner/v1/applicant-search` (200 results / 422 `QUERY_BLOCKED`) |
| Admin override edit | `PATCH /admin/v1/jobs/{id}` with `If-Match` |
| Onboarding wizard | `POST /admin/v1/companies` → `POST …/partner-organization` → `POST …/partner-users` |

---

## 10. Validation Plan & Open Questions

**Validation before Milestone 3 build:**

1. Walk stakeholders through the prototype persona by persona (Anne → Dilnoza → James → Nadeeka → Jennifer).
2. Five-task usability check with 3–5 colleagues on a phone: find a junior engineering job in Sydney, save it, apply, change an applicant to Shortlisted, find untagged drafts.
3. Success measures: apply in < 30 s, filter to a target job in < 3 interactions, zero mis-taps on destructive actions.

**Open questions:**

1. Should seekers see their application **status** (e.g. Shortlisted)? Designed without it, as the brief doesn't ask for it.
2. Is a **logo upload** required for every partner? A styled initials fallback is designed.
3. Should recruiters be able to publish? (Mirrors api-design.md §9 Q1. Currently yes.)
4. Should foreign-currency salaries show an **approximate conversion** ("≈ SGD 8,700")? Currently no: the posted currency is shown as-is.
