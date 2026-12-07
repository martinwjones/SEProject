# API Contracts

OpenAPI 3.1 definitions for the three audience APIs described in [docs/api-design.md](../docs/api-design.md).

| File | Gateway context | Gateway | Notes |
| --- | --- | --- | --- |
| [public-api.yaml](public-api.yaml) | `/public/v1` | Public | Anonymous discovery + job-seeker scopes (`seeker:*`). Self-contained. |
| [partner-api.yaml](partner-api.yaml) | `/partner/v1` | Public | Tenant comes from the token. Holds the shared job, application, note and CV schemas. Self-contained. |
| [admin-api.yaml](admin-api.yaml) | `/admin/v1` | **Internal only** | References shared components in `partner-api.yaml` (`$ref: './partner-api.yaml#/…'`). Bundle it before importing into APIM. |
| [.spectral.yaml](.spectral.yaml) | — | — | Lint ruleset (`spectral:oas` recommended, plus: every operation must declare security) |

`x-wso2-*` top-level keys (`x-wso2-basePath`, `x-wso2-throttling-tier`, `x-wso2-response-cache`, `x-wso2-cors`, …) are read by `apictl import api` when the API project is created. Other tools ignore them. Operation-level `x-wso2-throttling-tier` sets tighter limits on uploads, ZIP downloads and AI search.

## Lint, bundle, preview

Run these **inside the dev container** (or anywhere with Docker). Nothing is installed on the host.

```bash
# Lint (must report no errors; CI gate)
docker run --rm -v "$PWD":/w -w /w stoplight/spectral:6 \
  lint apis/*-api.yaml --ruleset apis/.spectral.yaml

# Cross-check with Redocly
docker run --rm -v "$PWD":/w -w /w redocly/cli lint apis/*-api.yaml

# Bundle admin-api.yaml into one file for apictl / Bijira import
docker run --rm -v "$PWD":/w -w /w redocly/cli \
  bundle apis/admin-api.yaml -o apis/dist/admin-api.bundled.yaml

# Preview interactive docs at http://localhost:8080
docker run --rm -p 8080:8080 -v "$PWD/apis":/usr/share/nginx/html/apis \
  -e URLS='[{"url":"apis/public-api.yaml","name":"Public"},{"url":"apis/partner-api.yaml","name":"Partner"},{"url":"apis/admin-api.yaml","name":"Admin"}]' \
  swaggerapi/swagger-ui
```

On Apple Silicon, add `--platform linux/amd64` to the Spectral command if the image has no arm64 build.

`apis/dist/` is a build output and should be git-ignored.
