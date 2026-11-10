# Sales Engineering Training Project

This document outlines the Training Project that all Sales Engineering Team members must follow as part of their onboarding process.

## Purpose

The rest of this document contains an exercise in the form of a training project that gives users the opportunity to implement a solution to a real-world business problem using the WSO2 platform. The business problem is described from the point of view of different stakeholders and the use cases they want to have with this system. The requirements are intentionally written that way to mimic the real responses from a customer you interviewed.

You may feel that the scope and parts of the requirements are not detailed enough. This is intentionally done,

1) To give you the freedom to think beyond what is stated in the document  
2) As unknowns are sometimes part of what we gather from a customer

While the details in this document (along with your curiosity and creativity) should be enough for you to complete this assignment.

## Expected Approach

You are to think through this problem as a Sales Engineering / Solution Architect. There are several milestones that we expect you to complete, and ideally, they should be completed in the order specified. Some of them may not involve any implementation activities and focus more on Architecture and Design. Being able to diagram an architecture and being able to articulate it to the stakeholders is an important skill we want everyone to master.

When you start implementing, for some of the parts, such as the UIs, AI codegen is going to be your best friend. However, for the parts that are to be implemented using WSO2, please use AI with caution. While it will be easy for you to generate some of these, the intention of this exercise is for you to learn and master the WSO2 platform. Therefore, please use AI with caution for the related tasks.

## Milestones

After each milestone, we expect you to present the milestones to the stakeholders of the project. They will either agree or disagree with the outcome of the milestone. Upon agreement, you may move to the next milestone. If the stakeholders do not agree on the outcome of the milestone, we expect you to take the feedback, refine it, and present it again to the stakeholders with the changes incorporated.

## Stakeholders

The SE Operations team drives this project. Along with the SA operations team, your mentor and your regional lead would be the stakeholders for this project. [Ramith Jayasinghe](mailto:ramith@wso2.com) heads the SE Operations team, and in the unlikely event that you have any questions on the project, feel free to contact him for further information. Milestone presentations will have representatives from the SE Ops team and your mentor as mandatory. Anyone else would be optional.

# Vision Statement

**"A lean, fast job board — connecting local talent with quality opportunities, with zero friction."**

# Problem Being Solved

Job seekers face a fragmented market where opportunities are scattered across Facebook groups, LinkedIn, email chains, and outdated websites, leading to:

* Missing opportunities due to poor discoverability  
* No structured way to filter by role type, level, or industry  
* Complex or broken application processes on many local sites  
* Lack of a clean, fast experience on mobile devices

The platform solves this by providing a **minimal, purpose-built job board** that member organisations can post to, making local job listings fast to find and easy to apply for.

# Target Users & Personas

## Persona 1: Job Seeker (Authenticated)

**Name:** Dilnoza Perera  
**Role:** Mid-level Software Engineer  
**Demographics:** 26, lives in Singapore 7, 3 years experience in React and Node.js  
**Goals:**  
\- Find a better-paying role or a role with remote flexibility  
\- Apply quickly without filling out long forms  
\- Know when new matching jobs are posted

**Pain Points:**  
\- Current job boards are cluttered, slow, and mobile-unfriendly  
\- Job listings often lack basic info (salary range, work type, level)  
\- Has to re-upload CV every time on every platform

**How Awesome Job Board Helps:**  
\- Fast, clean interface that works well on mobile  
\- Filters by category, type, and level cut noise immediately  
\- Upload CV once, reuse on every application  
\- One-click OAuth login — no new password

## Persona 2: Job Seeker (Anonymous Visitor)

**Name:** Anne Preston  
**Role:** Recent IT graduate, exploring options  
**Demographics:** 23, from Sidney, recently completed a software degree  
**Goals:**  
\- Understand what jobs are available without committing to sign-up  
\- Learn what level and category of role matches his skills  
\- Browse before deciding to apply

**Pain Points:**  
\- Doesn't want to create an account just to look around  
\- Overwhelmed when she sees hundreds of unstructured listings

**How Awesome Job Board Helps:**  
\- Browse and search all jobs without any login  
\- Filters narrow down options immediately  
\- Prompted to sign in only when she wants to apply

## Persona 3: Platform Admin

**Name:** Jennifer Fernando  
**Role:** Internal platform administrator  
**Demographics:** Internal team member; accesses a separate admin portal (not the public job board)  
**Goals:**  
\- Keep the job board clean and up to date  
\- Ensure every job is properly tagged before it goes live  
\- Remove expired or filled positions promptly

**Pain Points:**  
\- Stale job listings damage trust — applicants apply to already-filled roles  
\- Untagged jobs are unfilterable, reducing discoverability

**How Awesome Job Board Helps:**  
\- Admin portal to post, edit, tag, and manage all jobs  
\- Set expiration dates so jobs auto-disappear without manual action  
\- Manually take down any job immediately when needed  
\- Full control over what is visible on the public board

## Persona 4: Partner Company Admin

**Name:** Nadeeka Wijesinghe  
**Role:** HR Lead at a partner company (e.g., a mid-size BPO firm or tech consultancy)  
**Demographics:** 34, based in London, manages recruitment for a company with 50-200 employees. Reports to the Managing Director. Handles 5-15 open roles at any given time.  
**Goals:**  
\- Post and manage her company's job listings independently without waiting on the platform admin team  
\- Track how many applicants each of her company's jobs attracts  
\- Keep the company profile (logo, description, website) accurate and current  
\- Remove or expire filled positions promptly so the company looks professional on the public board

**Pain Points:**  
\- Complicated workflows involved in posting a job and tracking applicants

**How Awesome Job Board Helps:**  
\- Self-serve job management scoped exclusively to her own company — post, edit, tag, expire, and take down jobs without admin intervention  
\- A partner dashboard showing her company's jobs, applicant counts, and statuses at a glance  
\- Company profile management so she can keep branding current without filing requests  
\- Tenant isolation guarantees that she cannot see or affect any other company's data  
\- Platform admin retains override authority, so quality standards are still enforced

## Persona 5: Partner Recruiter

**Name**: James Carter  
**Role**: Recruiter at a partner company  
**Demographics**: 29, based in Manchester, works within the HR/recruitment team of a partner company. Manages candidate screening and supports multiple open roles simultaneously.

**Goals**:

* Quickly create and update job listings  
* Review applications and shortlist candidates efficiently  
* Download and review CVs without friction  
* Collaborate with the HR lead by adding notes on candidates and jobs

**Pain Points**:

* Needs to act fast when roles change but doesn’t always have permission to make final decisions  
* Risk of accidentally making changes (like removing jobs) that should be controlled by senior staff  
* Switching between tools to track candidates and notes

**How Awesome Job Board Helps**:

* Ability to create and edit jobs within his company without waiting on approvals for basic updates  
* Access to all applications for assigned roles in one place  
* Easy CV download (individual or bulk) for faster screening  
* Notes feature to collaborate with the Partner Admin on candidates and job updates  
* Clearly limited actions (e.g., cannot remove or reinstate jobs), reducing risk of accidental critical changes

# Public Portal

The public portal is a clean, minimal job board designed for speed and zero-friction job discovery. It presents a responsive, card-based listing interface with keyword/location search, a collapsible sidebar for filtering by category, type, and level, and detailed job pages with company info and one-click apply. The portal supports anonymous browsing for all discovery features and prompts authentication (via LinkedIn, Google, or Microsoft OAuth) only when a user takes an action such as applying or bookmarking. It is built as a standalone React SPA backed by a backend API.

## Job Listing & Search

### Description

Homepage displays all active jobs in a clean list. Users search by keyword (title, company, description) and location. Results are ordered by most recently posted.

### User Value

Job seekers immediately see fresh, relevant opportunities without noise.

### Acceptance Criteria

* Keyword search returns matching jobs in \<2s  
* Location search filters by city/region  
* Results show: title, company, location, type tags, posting date  
* Results ordered by recency (newest first)  
* Empty state shows result count ("No jobs found — try different keywords")  
* Search works on mobile (320px+), tablet (768px+), desktop (1200px+)  
* Only active (non-expired, non-removed) jobs are shown

## Filtering by Category, Type & Level

### Description

Left sidebar with three collapsible filter groups: Category, Job Type, Job Level. Each group has a chevron toggle to collapse/expand. All groups always start fully expanded on every page visit — collapsed state is not persisted. Filters apply instantly and update the URL for shareability.

### User Value

Reduces results to exactly what the seeker is looking for in seconds. Showing all filter options expanded on load ensures discoverability; users can collapse groups they don't need.

### Acceptance Criteria

* Sidebar shows Categories, Job Type, Job Level with item counts  
* Each filter group has a clickable heading with a chevron toggle to collapse/expand  
* All filter groups are expanded by default on every page visit (no persisted collapsed state)  
* Multi-select within and across filter groups  
* Results update instantly as filters change  
* Active filters shown as removable chips  
* Filter state reflected in URL (shareable)  
* Mobile: filters collapse into a drawer or modal

## Job Detail Page

### Description

Full job page with description, company info, tags, and apply/bookmark actions. Matches the provided mockup layout.

### User Value

All information needed to decide whether to apply, on one page.

### Acceptance Criteria

* Displays: title, company, logo, location, posting date  
* Shows all tags: Type, Level, Category  
* Full formatted description (bullets, sections)  
* Company panel: name, logo, brief description  
* "Apply Now" button visible above fold and sticky on scroll  
* Bookmark/save toggle  
* Back button returns to filtered listing  
* Share link copies URL to clipboard

## Apply to Job (CV Upload)

### Description

Authenticated users apply by uploading a CV (PDF, DOCX, or DOC, max 5MB) or selecting a previously uploaded one. No lengthy forms.

### User Value

Applications in under 30 seconds.

### Acceptance Criteria

* Unauthenticated users prompted to log in before applying  
* Upload CV in PDF, DOCX, or DOC format (max 5MB)  
* Previously uploaded CVs selectable from a dropdown  
* Confirmation shown on successful submission  
* Confirmation email sent to applicant  
* Cannot apply twice to the same job (shows "Already applied")  
* Application is associated with applicant's name and email (from OAuth)

## Save / Bookmark Jobs

### Description

Authenticated users bookmark jobs for later. Saved jobs are accessible from their account.

### Acceptance Criteria

* Bookmark icon on listing card and detail page  
* Icon state persists across sessions  
* Saved Jobs page lists all bookmarks with same card layout  
* Can remove bookmarks

## OAuth Login (LinkedIn, Google, Microsoft)

### Description

Sign up and log in via LinkedIn, Google, or Microsoft. No passwords stored.

### Acceptance Criteria

* Three OAuth buttons on login screen with provider logos  
* LinkedIn: fetches name, email, profile photo  
* Google: fetches name, email, profile photo  
* Microsoft: fetches name, email  
* First OAuth creates account; repeat OAuth logs in  
* Same email across providers maps to same account  
* A valid email address is required for signup.  
* User profile: name and email only — nothing more required, ever  
* Session persists for 30 days  
* Logout clears session

# Partner Company Portal

The Partner Company Portal introduces a tenant-scoped management layer: designated people at partner companies can manage their own company's jobs and profile, while the Platform Admin retains full authority over everything. Jobs posted by partners are indistinguishable from admin-posted jobs on the public portal. there is no visible "posted by partner" indicator.

## Key Design Decisions

| Decision | Rationale |
| ----- | ----- |
| Partner companies are onboarded by Platform Admin (not self-serve registration) | Platform Admin approval enforces quality control. Blocks spam. Maintains dataset integrity. Executed after the business team formalizes partnership. |
| Partner company users log in using their company email identity, but only authorized employees (e.g., HR, recruiters) can access | Access restricted via explicit user entries in job board Identity Server (IdP – Identity Provider). Only whitelisted users can authenticate. No open access for all company users. |
| Tenant isolation: partner admins access only their company data | Enforced at API (Application Programming Interface) layer using WHERE company\_id \= ?. Prevents cross-tenant access. |
| Platform Admin retains override authority on all partner content | Admin endpoints operate across all tenants. No restriction on admin role. |
| Partner-posted jobs follow same tagging and expiry rules | Required fields: category, type, level. Default expiry \= 60 days. Cron handles auto-expiry. |
| Jobs from partners are indistinguishable on public portal | No source metadata exposed. Ensures consistent UX (User Experience). |

Feature 15: Partner Company Registration and Onboarding

Description:  
Platform admins can register a new partner company. The onboarding flow is admin-initiated \- there is no self-serve partner registration. The platform admin creates the company record (if it does not already exist), then onboards one user admin from the partner company as the partner admin and delegates the administrative rights of that company/organization to that user. Then that partner admin can perform all administrative tasks (user management, onboarding enterprise IdP etc.) for that particular company.

Partner admin can configure the identity provider of the partner company for the portal login flow. This enables partner company users to login using their workplace credentials. Some partner companies may have their own enterprise Identity Providers (IdP) like Azure, Okta etc. for their employees. Such companies would want to allow their employees to log in to the partner portal via their own enterprise IdP. Some partner companies may manage their employee identities in user stores like LDAP or Active Directories and would want to natively integrate them so that users can log in to the partner portal using their existing identities in LDAP/AD. For this exercise, you should onboard at least one partner organization with their own enterprise IdP and one partner organization with their own LDAP user store.

User Value:  
Enables the platform to onboard hiring companies as self-serve partners while maintaining quality control through admin vetting.

Acceptance Criteria:

* Platform admin can create a new partner company record from the admin portal (name, logo, description, website)  
* Platform admin can add partner users by email address, associating them with a specific company.  
* A user can be a partner admin for exactly one company (1:1 relationship).  
* Platform admin can remove a partner user's access at any time.  
* Platform admin can list all partner companies and their designated users  
* When a designated user logs in via OAuth, their session includes the partner role and organization id.  
* Removing all partner users from a company does not delete the company or its jobs — it only removes self-serve access

Feature 16: Partner Job Management

Description:  
There are two types of partner users \- Partner Admin (full control) and Partner Recruiter (limited, day-to-day access). Partner Admin has full control over company jobs, while Partner Recruiter has restricted access to prevent critical or destructive changes — but only for their own company. The job management UI is functionally identical to the platform admin's job management UI, but all queries and mutations are scoped to the partner's \`company\_id\`. Platform admins retain the ability to manage all jobs, including partner-posted ones.

User Value:  
Partner companies can manage their own job listings without waiting on the platform admin team, reducing turnaround from days to minutes. Teams can safely distribute responsibilities between senior HR leads (Partner Admin) and recruiters (Partner Recruiter) without risking unintended changes.

Acceptance Criteria:

* Partner Admin and Partner Recruiter both can create a new job for their company (title, description via Editor.js, location, tags, expiration date)  
* Partner Admin and Partner Recruiter both can edit any job belonging to their company.  
* Partner Admin and Partner Recruiter both can tag jobs with Category, Job Type, and Job Level (all required before publishing, same rules as admin)  
* Partner Admin and Partner Recruiter both can set and modify the expiration date on their company's jobs  
* Only Partner Admin can manually take down any of their company's jobs  
* Only Partner Admin can reinstate a taken-down or expired job belonging to their company  
* Partner Admin and Partner Recruiter both cannot see, edit, or interact with jobs belonging to any other company  
* Partner Admin and Partner Recruiter both can download CVs for a job, individually or as a zip archive (all CVs applied)  
* Partner Admin and Partner Recruiter both can make notes for each job posting or each candidate or each application level (identical to the functionality of platform admin portal)  
* Role-based access is enforced across the system \- each partner user's permissions determine what actions they can perform. The UI should only show actions allowed for that user, and the backend must also validate permissions for every request to ensure secure access control.
* Tenant isolation is enforced at the API layer — every partner endpoint includes \`WHERE company\_id \= :partner\_company\_id\`  
* Platform admin can still edit, take down, or reinstate any partner-posted job (override authority)  
* Partner-posted jobs appear on the public portal identically to admin-posted jobs (no visual distinction)  
* Partner-posted jobs are subject to the same auto-expire cron as admin-posted jobs  
* The \`jobs\` table records \`created\_by\_partner\_user\_id\` (nullable) to distinguish partner-posted jobs in admin reporting; this field is never exposed publicly  
* Default 60-day expiry applies if the partner admin does not set an explicit expiration date.

## Partner Dashboard

### Description

Partner users see a dashboard scoped to their company showing: active job count, total applicant count across all jobs, jobs by status (active, expired, draft, taken down), and a list of their company's jobs with per-job applicant counts. This is the partner users’ landing page after login. Both Partner Admin and Partner Recruiter can access the dashboard, but available actions depend on their role.

### User Value

Partner companies get immediate visibility into their recruitment activity without requiring platform admin assistance.

### Acceptance Criteria

* Partner dashboard displays: total active jobs, total draft jobs, total expired/taken-down jobs, total applicants across all company jobs  
* Dashboard shows a summary table of the partner's jobs: title, status, posting date, expiration date, applicant count (total and new)  
* Each job row links to the job edit page (for the partner's own jobs)  
* Each job row shows applicant count and links to the applicant list (scoped to the partner's company)  
* Dashboard data is scoped to the partner's \`company\_id\` — no data from other companies is visible  
* Empty state for new partners: "No jobs posted yet. Create your first job listing."  
* Partner admin cannot access the platform-wide admin dashboard or any platform admin management screens. Same restriction applies to Partner Recruiter.

## Partner Company Profile Management

### Description

Partner admins can update their own company's profile: logo, description, and website URL. These changes are reflected immediately on the public portal (job detail pages show the updated company info). The partner admin cannot change the company name — that requires platform admin action to prevent abuse.

### User Value

Partner companies can keep their branding current on the job board without filing requests to the platform admin.

### Acceptance Criteria

* Partner admin can upload or replace their company's logo (same file type and size constraints as admin logo upload)  
* Partner admin can edit their company's description (plain text, max 500 characters)  
* Partner admin can edit their company's website URL  
* Partner admin cannot change the company name (read-only; requires platform admin to modify)  
* Changes are reflected immediately on the public portal's job detail pages and company panels  
* Old logo is deleted from object storage when replaced (same cleanup logic as admin logo management)  
* Profile changes are scoped — a partner admin can only modify their own company's profile  
* Platform admin can still edit any company's profile (override authority)

AI-Powered Applicant Search (Partner Portal)

### Description

Partner admins and partner recruiters can search their applicant pool using natural-language queries. The system parses uploaded CVs, extracts structured information (skills, experience, location, job history), and indexes it into a searchable knowledge base. When a partner admin types a query such as **“backend engineer with 6+ years of Node.js and J2EE experience based in Austin, Texas”** or **“engineering manager who has led onshore and offshore teams, based in London, with product management in their background”**, the system returns a ranked list of matching applicants with relevance scores and highlighted matching criteria.

### User Value

Dramatically reduces the time partner recruiters spend manually reviewing CVs. Instead of opening dozens of files, they describe what they need in plain language and get a shortlist in seconds — turning the applicant pool into a searchable talent database.

### Ethical Guardrails

The system includes mandatory content moderation on all search queries to prevent discriminatory talent searches. Queries are screened by an LLM classifier before execution, and any query containing protected-class criteria is **blocked with an explanation** rather than silently filtered.

**Blocked categories:** Gender, age, race, ethnicity, religion, political affiliation, marital status, disability, sexual orientation, national origin, or any other characteristic protected under employment discrimination laws.

**Blocked query examples:**

* "I want a female UX designer, potentially in her late twenties"\* → Blocked: filters on gender and age.  
* "Need a product manager who is not \[religion/political background\]"\* → Blocked: filters on religion/political affiliation.

**Allowed query examples:**

* Backend engineer with 6 years of Node.js experience in Austin, Texas"\* → Allowed: filters on skills, experience, and location.  
* "Engineering manager with onshore/offshore team leadership and product management background, based in London" → Allowed: filters on experience, skills, and location.  
* Guardrail enforcement: Pre-execution screening (query rejected before any CV data is accessed), with a clear user-facing message explaining why the query was blocked and suggesting a compliant alternative.

**Audit logging:** All queries — allowed and blocked — are logged with timestamp, partner admin ID, query text, and screening result for compliance review.

### Scope

* Partner admins and recruiters can only search applicants who have applied to their own company's jobs — never across other companies' applicant pools.  
* Platform admins don't need this feature.

### Acceptance Criteria

* Partner portal includes a "Search Applicants" page with a natural-language search input  
* Queries return a ranked list of matching applicants with relevance scores  
* Each result shows: applicant name, matched skills/experience, location, most recent CV filename, and a brief explanation of why they matched  
* Clicking a result navigates to the applicant's detail view (CV download, application history)  
* Queries containing protected-class criteria are blocked before execution with a clear, non-punitive explanation  
* Blocked queries suggest a compliant alternative (e.g., "Try searching by skills and location instead")  
* All search queries (allowed and blocked) are audit-logged with user id and timestamp  
* Search results respect tenant isolation — partner admins, recruiters see only their own company's applicants  
* CV processing pipeline extracts structured data from uploaded CVs within 60 seconds of upload  
* Search returns results in \<3 seconds for pools of up to 10,000 CVs  
* Search works when no applicants match — empty state shows "No matching applicants found" with suggestions to broaden criteria

# Admin Portal

The admin portal is a separate, independently deployed internal tool used by the platform team to manage the entire job board. It provides full control over job postings, company profiles, applicant review, and partner company onboarding — all behind its own authentication layer. Platform admins have unrestricted access to all data across every company, including the ability to override any content posted by partner admins. The admin portal shares a MySQL database with the public portal but has its own API backend and React frontend.

## OAuth Login

### Description

Sign In with local accounts and multi-factor authentication.

### Acceptance Criteria

* Platform admins are pre-onboarded. No self-sign up allowed.
* First authentication step should be either username \+ password or ‘magic link’ authentication  
* If username \+ password is used as the first step, users should be prompted for a second factor authentication with SMS OTP or TOTP.
* Session persists for 30 days  
* Logout clears session

## Email Job Alerts

### Description

Job seekers subscribe to email digests (daily or weekly) of new jobs matching their keywords, location, and filter criteria. Alerts fire only when matching new jobs exist \- no empty digests.

## Job Lifecycle Management

### Description

Admins manage the entire job lifecycle from a separate admin portal (not the public job board). Admins are a small internal team, manually vetted.

### User Value

Keeps the board clean and current without requiring engineering intervention.

### Acceptance Criteria

* Admins access a separate admin interface (not shown to public)  
* Admin login is independent of the public OAuth flow  
* Admins can post new jobs (title, description, company, location, tags)  
* Admins can edit any job after posting  
* Admins can tag jobs: Category, Job Type, Job Level (all required before publishing)  
* Admins can set an expiration date on any job  
* Jobs past their expiration date are automatically removed from the public board  
* Admins can manually take down any job at any time (immediate removal)  
* Taken-down and expired jobs are hidden from public view but retained in admin view  
* Admin can reinstate a taken-down or expired job

### Job Tag Options

**Category:** Engineering, Sales, Marketing, Design, Operations, Finance, HR, BPO/Outsourcing, Healthcare, Education, Hospitality, Other  
**Job Type:** Full-time, Part-time, Contract, Internship, Temporary  
**Job Level:** Internship, Junior, Mid-level, Senior, Lead, Executive

## View Applicants for a Job

### Description

From the admin portal, admins can view all applicants who have applied to a particular job. Applicants are displayed in a table-like view, one row per application, showing key applicant information at a glance.

### User Value

Admins can see who has applied to any job without needing database access or external tools.

### Acceptance Criteria

* Each job in the admin job list has an "Applicants" link or button showing the applicant count (e.g., "12 applicants")  
* Clicking through opens a table view of all applications for that job  
* Each row displays: applicant name, applicant email, application date, CV filename, and application status  
* Table is sorted by application date (newest first) by default  
* Table supports sorting by any column header  
* Empty state: "No applications received yet" when a job has zero applicants  
* Applicant data is sourced by joining \`applications\` with \`users\` on \`user\_id\`  
* The view works for jobs in any status (active, expired, taken down, draft)  
* Each applicant row shows a cross-job indicator when the same person has applied to other jobs (e.g., "Applied to 3 jobs"). This helps admins understand the candidate's breadth of interest and avoid conflicting outreach across roles.  
* The cross-job indicator is clickable — clicking it opens a popover listing all jobs the person has applied to, each showing: job title, company name, application status, applied date, and CV filename  
* Each job in the popover includes a CV download link — the admin can download the specific CV submitted for that application directly from the popover  
* Each job in the popover is a navigable link — clicking the job title takes the admin to that job's applicant list page  
* This provides bidirectional navigation: Job → Applicants (via applicant count) and Applicant → Jobs (via cross-job popover)  
* Key data model note: CVs are per-application, not per-person. A candidate applying to 3 jobs may submit 3 different CVs (e.g., one tailored for frontend, another for backend). The popover surfaces this so admins can compare which CV was submitted for which role.

## Download Applicant CVs

### Description

Admins can download individual applicant CVs to their local machine. Admins can also download all CVs for a job as a single ZIP archive for batch review or forwarding to hiring managers.

### User Value

Enables offline review and sharing of CVs with stakeholders who do not have admin portal access.

### Acceptance Criteria

* Each applicant row has a "Download CV" action that triggers a browser download of the individual CV file  
* Individual CV download uses the original filename stored in \`cv\_filename\` (e.g., "Dilnoza\_Perera\_CV.pdf")  
* The download is served via a pre-signed URL or a proxied stream from object storage; the raw object key is never exposed to the browser  
* A "Download All CVs" button is available on the job applicants view when at least one applicant exists  
* "Download All CVs" produces a ZIP archive containing all CV files for that job  
* ZIP filenames are disambiguated to avoid collisions (e.g., prefixed with applicant name or application ID: \`001\_Dilnoza\_Perera\_CV.pdf\`)  
* ZIP generation handles large batches gracefully; for jobs with more than 100 applicants, the ZIP is streamed rather than buffered entirely in memory  
* If a CV file is missing from object storage (orphaned reference), the download returns a clear error for individual downloads; for batch ZIP, the missing file is skipped and a manifest of skipped files is included in the ZIP

## Applicant Status Management

### Description

Admins can assign a review status to each application. Status is per-application (i.e., per job \+ applicant pair), not per-person. A candidate who applied to three jobs has three independent statuses \- they can be "Shortlisted" for one role and "Rejected" for another simultaneously. This enables basic tracking of where each applicant stands in the review process without requiring a full ATS.

**Status Values (fixed enum):**  
**New** \- Default status assigned when an application is submitted  
**Reviewed** \- Admin has looked at the application  
**Shortlisted** \- Candidate is being considered for the role  
**Rejected** \- Candidate is not being considered  
**Selected** \- Candidate has been chosen for the role

### User Value

Prevents duplicate review effort and provides a shared view of progress across the admin team.

### Acceptance Criteria

* Each applicant row displays the current status as a coloured badge (e.g., New \= grey, Reviewed \= blue, Shortlisted \= green, Rejected \= red, Selected \= orange)  
* The status badge is a clickable dropdown or inline selector allowing the admin to change the status  
* Status changes take effect immediately (no separate save button) and persist to the database  
* Status changes are auditable.  
* The applicants can be filtered by status (e.g., show only "Shortlisted" applicants)  
* Applicant count on the job list distinguishes new applicants (e.g., "3 new / 12 total")

## Applicant Deep-Dive Panel (Notes \+ CV History)

### Description

The applicant panel is a slide-out panel with three tabs providing a complete picture of a candidate:

* Application-level notes ("This Application") — tied to a specific application (job \+ applicant pair). Use case: "Good fit for this senior role specifically," "Interview for this position went well." These notes are relevant only in the context of a particular job.  

* Applicant-level notes ("Applicant: \[Name\]") — tied to the person (user), shared across all their applications. Use case: "Strong communicator," "Has 5 years of React experience," "Salary expectation: 500K LKR." These notes are relevant regardless of which job the candidate applied to.  

* CV History ("CVs") — a chronological list of every CV the person has ever uploaded, sourced from the \`cv\_uploads\` table. Shows filename, upload date, file size, and a download link for each. Highlights which CV was used for which application.

A candidate who applied to 3 jobs has 3 separate application-level note threads (one per application), 1 shared applicant-level note thread (visible from all 3 applications), and 1 shared CV upload history. Notes at both levels are visible only to admins and never shown to applicants.

### User Value

* Application notes capture role-specific feedback (interview results, fit assessment for a particular role).  
* Applicant notes capture person-level observations that carry across roles, preventing admins from re-discovering the same information when the same candidate applies to a different job.  
* CV History lets admins see every version of a candidate's CV — when they uploaded it, which version they used for which application, and whether they've recently updated their CV. This is critical when a candidate applies to multiple roles over time with evolving CVs.

### Acceptance Criteria

* Each applicant row has a "Notes" indicator showing the combined note count (application notes \+ applicant notes)  

* Clicking the notes indicator opens a panel with three tabs: "This Application" (application-level notes), "Applicant" (applicant-level notes, shared across all their applications), and "CVs" (CV upload history)  

* The "This Application" tab displays notes tied to this specific application  

* The "Applicant" tab displays notes tied to the person (user\_id), visible from any job they applied to  

* Both tabs display notes in chronological order (oldest first), each showing: note text, author (admin name), and timestamp  

* Admins can add a new note to either tab via an Editor.js WYSIWYG editor and "Add Note" button  

* Notes use Editor.js (same block editor used for job descriptions), stored as Editor.js JSON in the database  

* Supported block types for notes: paragraph, header (h3–h6), list (ordered \+ unordered, flat \+ nested), code, quote. Table and delimiter blocks are not offered (overkill for notes).  

* Notes cannot be edited or deleted after creation (append-only) \-- ensures audit integrity  

* Application notes are stored in the \`application\_notes\` table; applicant notes in the \`applicant\_notes\` table  

* Notes are never exposed via the portal API or visible to job seekers  

* Maximum note size: 20 blocks per note (prevents excessively long notes; job descriptions allow 500\)  

* The "Applicant" tab header shows the person's name for clarity (e.g., "Applicant: Dilnoza Perera")  

* The "CVs" tab displays a chronological list (newest first) of every CV the person has uploaded, sourced from the \`cv\_uploads\` table  

* Each CV entry shows: filename, upload date/time, file size (human-readable, e.g., "1.2 MB"), MIME type indicator (PDF/DOCX/DOC icon), and a download link  

* CVs that are currently attached to an application are annotated with the job title (e.g., "Used for: Senior React Developer")  

* CVs that are not attached to any application are shown without annotation (the user may have uploaded but not completed an application)  

* The CV download in this tab uses the same pre-signed URL mechanism as UC-ADMIN-009

# Scope

## API Management

* Open API, Oauth Scopes, Devant and/or API Manager, API Design

## Integration/Backend

* Ballerina, Connectors, Database design

## Identity/Security

* Social Logins , MFA, B2B, Account Linking , JIT Provisioning, Asgardeo and/or Identity Server

## Internal developer platform

 Front and backend workloads, Containerization, Docker, Batch Jobs, Observablity

## Misc

 SaaS, Multi-tenancy, database design, UX design

# Deliverables

## Milestone 1

**Duration:** 1 \- 2 weeks

Define following:

* application architecture.  
* security architecture.  
* deployment architecture  
* Expanded use cases

## Milestone 2

**Duration:** 1 \- 2 weeks

Develop following:

* API design  
* Database design  
* UX design

## Milestone 3

**Duration:** 4 Weeks

1. Define an implementation plan with 1 week sprints.  
2. Implement public portal, admin portal and partner portal.

## Milestone 4

**Duration:** 1 Week  
 Deploy in Choreo, Devant, Bijira and Asgardeo

## Milestone 5

**Duration:** 1-2 Week

In this milestone, the focus is on deploying on-prem products on Kubernetes and understanding deployment patterns and observability capabilities with Moesif.

**Deployment:**

1. Deploy APIM on Kubernetes using Helm. (Distributed API-M Deployment with Gateway and Traffic Manager Separated from the Control Plane)  
   1. [https\://apim.docs.wso2.com/en/latest/install-and-setup/setup/kubernetes-deployment/kubernetes/am-pattern-3-acp-tm-gw/](https://apim.docs.wso2.com/en/latest/install-and-setup/setup/kubernetes-deployment/kubernetes/am-pattern-3-acp-tm-gw/)  
   2. ![][image1]  
2. Deploy Identity Server on Kubernetes using Helm  
   1. [https\://is.docs.wso2.com/en/latest/deploy/deploy-is-on-kubernetes/](https://is.docs.wso2.com/en/latest/deploy/deploy-is-on-kubernetes/)

**Observability**:

Moesif Analytics Integration with WSO2 API Manager

Integrate Moesif Analytics with WSO2 API Manager to collect and publish API analytics data to the Moesif dashboard. This integration provides near real-time insights into API usage, traffic patterns, and error tracking.  
     [https\://apim.docs.wso2.com/en/latest/monitoring/api-analytics/moesif-analytics/moesif-integration-guide/](https://apim.docs.wso2.com/en/latest/monitoring/api-analytics/moesif-analytics/moesif-integration-guide/)

Additional:

DataDog Based Analytics Solution For WSO2 API Manager

Implement a DataDog-based analytics solution for API Manager to monitor, collect, and visualize API performance and usage metrics.

[https\://apim.docs.wso2.com/en/latest/monitoring/api-analytics/on-prem/datadog-installation-guide/](https://apim.docs.wso2.com/en/latest/monitoring/api-analytics/on-prem/datadog-installation-guide/)  

[image1]: <data:image/png;base64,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>
