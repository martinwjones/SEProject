# Target Reference Architecture — WSO2 Product Mapping

## 1. Architectural Blueprint

The "Awesome Job Board" leverages a modern cloud-native pattern composed of a decoupled Frontend Single Page Application (React SPA), an event-driven Integration Layer, a secure multi-tenant Access Control model, and an AI-driven text indexing database pipeline.

```text
+-------------------------------------------------------+
|             Decoupled UI Layer (React SPA)            |
|   (Public Portal  |  Partner Portal  |  Admin Portal) |
+---------------------------+---------------------------+
|
v
+-------------------------------------------------------+
|             WSO2 API Manager (v4.x)                   |
|  +--------------------+       +--------------------+  |
|  |   API Gateway      |       |  Developer Portal  |  |
|  +---------+----------+       +--------------------+  |
+------------|------------------------------------------+
| (OIDC JWT Validation & Scopes)
v
+-------------------------------------------------------+
|             WSO2 Identity Server (v6.x / Asgardeo)    |
|  +--------------------+       +--------------------+  |
|  |  Enterprise B2B    |       |   Social Identity  |  |
|  |  (SAML/OIDC/LDAP)  |       |   (Google/LinkedIn)|  |
+--+---------+----------+-------+--------------------+--+
|
+--------------------+
|                    |
v                    v
+------------------------+  +---------------------------+
| Backend Integration    |  | AI Talent Processing Engine|
| (Ballerina Microserv.) |  | (Vector Index / LLM Guard)|
+------------+-----------+  +-------------+-------------+
|                            |
+──────────────┬─────────────+
|
v
+-------------------------------------------------------+
|              PostgreSQL Core Engine (v15+)            |
|   +-------------------+       +-------------------+   |
|   | Relational/JSONB  |       |  pgvector Index   |   |
|   +---------+---------+       +---------+---------+   |
+-------------|---------------------------|-------------+
v                           v
[ AWS S3 Bucket ]           [ Message Broker ]
(Binary CV Storage)         (RabbitMQ)
```

## 2. Core Technical Stack & WSO2 Product Alignment

### 2.1 Identity & Access Management (IAM) — WSO2 Identity Server / Asgardeo

* **Federated B2B Organizations:** Leveraging WSO2's native Multi-Tenant Organization Management architecture, partner firms are provisioned as isolated sub-organizations. 
  * *Federated Partner Routing:* Integrated with external Enterprise Identity Providers (e.g., LinkedIn, Google, Azure AD, Okta) utilizing custom Outbound Provisioning mappings. Note perhaps machineID's could be used to help users which login method they used?
  * *Native On-Premises Stores:* Interfaced directly to local partner directory environments (LDAP/Active Directory user stores) via secondary user store plugin modules.
* **Just-In-Time (JIT) Shadow Provisioning:** Upon successful credential assertion from an external enterprise provider, WSO2 dynamically provisions a local shadow identity profile. It intercepts claims attributes and maps the explicit parent corporate identifier (`organization_id`) and role profile configurations (`PartnerAdmin`, `PartnerRecruiter`) directly into downstream communication tokens.
* **Contextual Token Binding:** Binds tenant ownership fields directly inside signed cryptographic OIDC JSON Web Tokens (JWT) for downstream service parsing.
* **Single IdP, including the platform:** IS (Asgardeo on SaaS) is also the OIDC provider for OpenChoreo's console, CLI and service accounts on the self-managed track. OpenChoreo's bundled ThunderID is not deployed, because it is dev/test-only and lacks documented LDAP/AD, SAML and LinkedIn support. Platform operators live in a separate organization from job-board users.

### 2.2 API Management — WSO2 API Manager

* **Decoupled Security Brokerage:** Acts as an architectural gatekeeper validating explicit application boundaries. Translates authorization contexts into target execution bounds by cross-verifying active OAuth 2.0 scopes (e.g., `job:write`, `cv:download-all`, `applicant:search`).
* **Response & Performance Caching:** Implements response caching blocks directly on the API Gateway cluster for core public discovery endpoints. This offloads repetitive reads from public visitors, backed by internal OAuth2 token token-introspection caches to limit continuous transport calls to the core IAM systems.

* **Not replaced by OpenChoreo:** OpenChoreo's gateway (kgateway) handles in-cluster routing only. Subscriptions, per-subscription throttling (Traffic Manager), response caching, the Developer Portal, API versioning and Moesif analytics stay in API Manager (Bijira on SaaS). Every external request enters through the APIM Gateway.

### 2.2a Application Platform — Choreo (SaaS) / OpenChoreo (self-managed)

* **Same model on both tracks:** On SaaS, Ballerina services, workers and SPAs run as **Choreo** components. On the self-managed track they run as **OpenChoreo** components on Kubernetes. Projects, components, environments and build promotion work the same way in both.
* **Observability:** OpenChoreo's observability plane (logs, metrics, OpenTelemetry traces) covers the workloads. Choreo's built-in observability does the same on SaaS.
* **Endpoint exposure:** Component endpoints are never exposed externally by the platform. They are reachable only from the API Manager / Bijira gateway.

### 2.3 Backend Integration Services — Ballerina Language

* **Microservices Framework:** Ballerina is selected as the backend integration environment because of its structural network-native design, native compilation to container-ready code, and built-in handling of JSON schemas and relational endpoints.
* **Asynchronous Event-Driven CV Pipeline:** To protect web processing loops from blocking timeouts during multi-megabyte CV ingestion, Ballerina decouples execution via an event-driven message queue architecture (RabbitMQ broker, with a dead-letter queue for failed ingestions):
  1. The SPA pushes a document boundary to a Ballerina file API.
  2. Ballerina instantly commits the raw data structure directly into secure S3 bucket spaces, saving a baseline record marked `status: processing` into the PostgreSQL schema.
  3. Ballerina publishes a concise payload event (containing the unique `application_id` and `s3_object_key`) to an ingestion message topic.
  4. An isolated processing service thread consumes the message event asynchronously, handles text extraction, chunks text segments, calls embedding routines, and writes vectors to the database engine.
* **Dynamic Query Filtering:** Enforces strict multi-tenant database isolation by intercepting headers passing through the API Manager layer, decoding JWT custom attributes, and binding values inside SQL queries:

  ```ballerina
  string companyId = check jwtPayload.customClaims.get("organization_id").toString();
  sql:ParameterizedQuery query = `SELECT * FROM jobs WHERE company_id = ${companyId}`;
  ```

### 2.4 Data Persistence & Convergence Engine

* **PostgreSQL Engine Configuration:** Replaces standard legacy SQL engines with PostgreSQL (v15+) to manage relational columns, semi-structured logs, and high-dimensional vector profiles within a single engine.
* **Semantic Vector Indexes via pgvector:** Implements the native `pgvector` database extension to manage high-dimensional talent data models. Vector summaries are mapped inside a column space utilizing Hierarchical Navigable Small World (**HNSW**) indexes (`vector_cosine_ops`), guaranteeing semantic search lookups remain under 3 seconds across up to 10,000 documents.
* **Document Schema Storage:** Editor.js logs and dynamic job descriptions are handled via binary JSON formatting structures (`JSONB`) with specialized GIN indexing profiles to allow fast text search logic inside document structures.

## 3. Infrastructure Deployment Footprint (Kubernetes)

To satisfy the **Milestone 5 Distributed Deployment** parameters on local environments without causing hardware starvation, the infrastructure definitions explicitly budget and control runtime container blocks:

* **Cluster Host Configurations:** Development configurations mandate a baseline environment allocation using **k3d** (OpenChoreo's documented local setup; Minikube or Kind also work for the WSO2 charts alone). Running OpenChoreo, APIM Pattern 3 and IS together needs at least 6 CPU cores and 16GB of RAM (validate).
* **WSO2 Pattern 3 Helm Partitioning:** Following the distributed traffic separation guidelines, the Helm chart values are split to limit local footprints:
  * *Gateway & Traffic Manager:* Run inside an isolated namespace layer with thin resource boundaries, keeping individual horizontal scale parameters locked during standard build pipelines.
  * *Control Plane Core:* Provisioned with targeted memory limits to prevent Java Virtual Machine (JVM) thread contentions on shared host loops.
* **OpenChoreo Platform:** The application workloads are deployed through OpenChoreo (control, data and observability planes; k3d locally), with IS as its OIDC provider in place of ThunderID.
* **Analytics Shipping:** The APIM Gateway streams request logs, timing profiles, and endpoint error rates to **Moesif** (M5 required) and **Datadog** (M5 "Additional", using the WSO2 Datadog analytics guide). Workload telemetry goes to OpenChoreo's observability plane.
