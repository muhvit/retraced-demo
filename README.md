# Retraced Demo

A self-contained proof of concept for running [Retraced](https://github.com/retracedhq/retraced) on local Kubernetes, seeding sample audit events, and browsing them through a lightweight local UI.
The primary local developer target is `k3d` through Terragrunt and Terraform. Docker Compose remains available as a secondary path and is clearly marked below where relevant.

## Table Of Contents

- [Architecture At A Glance](#architecture-at-a-glance)
- [Kubernetes Deployment](#kubernetes-deployment)
- [Dev Target](#dev-target)
- [MicroK8s Target](#microk8s-target)
- [Uninstall](#uninstall)
- [Docker Compose Only](#docker-compose-only)
- [Components](#components)
- [Runtime Flow](#runtime-flow)
- [Configuration](#configuration)

## Architecture At A Glance

```text
Browser
  |
  v
demo-ui (localhost:4000)
  - serves static HTML/CSS/JS
  - creates viewer sessions
  - proxies /auditlog/* to Retraced API
  |
  v
retraced-api (localhost:3000/auditlog)
  - publisher APIs
  - viewer APIs
  - bootstrap-backed project/environment
  |
  +--> postgres
  |     - relational system data
  |     - viewer/session and app metadata
  |
  +--> nsqd
  |     - event queue between API and processor
  |
  +--> retraced-processor
  |     - normalizes queued events
  |     - writes searchable event data
  |
  +--> opensearch
        - audit event search index
        - backing store for log queries
```

For a bird's-eye architecture view, see [docs/birds-eye-architecture.puml](docs/birds-eye-architecture.puml).
For Terraform and Terragrunt deployment scaffolding for `k3d` and MicroK8s, see [infra/README.md](infra/README.md).
For a solution-level diagram of the Terraform and Terragrunt layout, see [docs/deployment-architecture.puml](docs/deployment-architecture.puml).

## Kubernetes Deployment

The repository now includes a Terragrunt-wrapped Terraform module for two Kubernetes targets:

- `dev`
  - local `k3d` running inside Docker on a developer machine
- `local-test`
  - internal MicroK8s running on a dedicated Linux host

The checked-in configuration is prewired so `terragrunt apply` does not require ad hoc environment variables for kubeconfig path escaping or proxy bypass.

### Dev Target

- Cluster config: [infra/k3d/retraced-demo.yaml](infra/k3d/retraced-demo.yaml)
- Terragrunt target: [infra/environments/dev/terragrunt.hcl](infra/environments/dev/terragrunt.hcl)
- Runtime diagram: [docs/retraced-k8s-architecture.puml](docs/retraced-k8s-architecture.puml)
- Solution diagram: [docs/deployment-architecture.puml](docs/deployment-architecture.puml)

Create the cluster once:

```sh
k3d cluster create --config infra/k3d/retraced-demo.yaml
```

Deploy it:

```sh
cd infra/environments/dev
terragrunt apply
```

The `dev` target was tested on June 1, 2026 and verified to serve the UI at `http://retraced-demo.localhost`.
The `k3d` cluster config intentionally keeps the default `k3s` service load balancer enabled so Traefik can actually expose the ingress on host port `80`.

Ingress-exposed endpoints for the dev target:

- `http://retraced-demo.localhost/`
  - main demo UI
- `http://retraced-demo.localhost/api/session`
  - viewer-session bootstrap used by the UI
- `http://retraced-demo.localhost/auditlog/*`
  - proxied Retraced API surface used by the UI

The Kubernetes deployment does not expose Postgres, OpenSearch, or NSQ directly on host ports by default.

Remove the deployment:

```sh
cd infra/environments/dev
terragrunt destroy
```

Delete the local `k3d` cluster when you no longer need it:

```sh
k3d cluster delete retraced-demo
```

### MicroK8s Target

- Terragrunt target: [infra/environments/local-test/terragrunt.hcl](infra/environments/local-test/terragrunt.hcl)
- Detailed notes: [infra/README.md](infra/README.md)

Use the same deployment flow as the dev target, but start in the `local-test` environment directory instead of `dev`.
Only the environment-specific configuration differs.

Prepare the cluster:

```sh
microk8s enable dns ingress hostpath-storage
```

Deploy it:

```sh
cd infra/environments/local-test
terragrunt apply
```

The configured ingress host is `retraced-demo.local-test.internal`, so that hostname must resolve to the MicroK8s node that runs the ingress controller.
If your MicroK8s ingress class is not `public`, update the target file before applying.

Remove the deployment:

```sh
cd infra/environments/local-test
terragrunt destroy
```

## Uninstall

Use Terragrunt from the target directory to remove Kubernetes resources:

```sh
cd infra/environments/dev
terragrunt destroy
```

```sh
cd infra/environments/local-test
terragrunt destroy
```

For local developer machines using `k3d`, you can also remove the whole cluster:

```sh
k3d cluster delete retraced-demo
```

## Docker Compose Only

The sections below this point describe the lightweight Docker Compose path rather than the primary Kubernetes dev target.
Note, the endpoint urls differ from the ones listed above.

## Components

- `demo-ui`
  - The actual browser entrypoint.
  - Serves the small local demo application on `http://localhost:4000`.
  - Calls Retraced viewer APIs through `/auditlog/*`.
  - Creates a real viewer session token, so viewing the audit log also produces a read event.

- `demo-seed`
  - One-shot container that publishes realistic demo events into Retraced.
  - Waits for the core services to be available, then sends sample publisher events.

- `retraced-api`
  - Main Retraced HTTP API.
  - Exposes publisher and viewer routes under the `/auditlog` base path.
  - Accepts published events, issues viewer tokens/sessions, and serves search queries.

- `retraced-processor`
  - Background worker for event processing.
  - Consumes queued raw events from `nsqd`, normalizes them, and writes searchable records.

- `retraced-cron`
  - Background scheduled maintenance jobs used by Retraced.

- `postgres`
  - Primary relational datastore for Retraced application data.
  - Holds project/environment metadata, tokens, sessions, and other structured state needed by the API.

- `opensearch`
  - Search-oriented datastore for audit events.
  - Holds the indexed event documents used by viewer GraphQL search and filtering.

- `nsqd`
  - Internal queue between the synchronous API layer and asynchronous processing layer.
  - Decouples event ingestion from indexing.

- `postgres-migration`, `opensearch-migration`
  - One-shot schema/index setup jobs for Postgres and OpenSearch.

- `retraced-bootstrap`
  - One-shot initialization job that creates the demo `dev` project/environment and publisher key.

## Runtime Flow

When you start the stack it will:

1. Start Postgres, OpenSearch, and NSQ.
2. Run Postgres and OpenSearch migration jobs.
3. Bootstrap a `dev` project with a publisher API key of `dev`.
4. Start the Retraced API, processor, and cron services.
5. Publish a handful of realistic audit events for a sample tenant called `Acme Co`.
6. Launch the local browser UI on port `4000`.

The browser UI still uses a real Retraced viewer token and viewer session, so browsing the audit log also creates a read event with the action `demo.auditlog.view`.

## Storage Model

The demo uses two different storage modes because Retraced itself is split into operational data and searchable event data:

- Postgres stores relational application data.
  - This is the system of record for structured Retraced state such as project metadata, environment metadata, viewer/session state, and supporting application records.

- OpenSearch stores searchable audit event documents.
  - This is optimized for retrieval, filtering, and text-style search over audit events.
  - The UI's audit log queries ultimately read from this index.

- NSQ is not durable long-term storage in this demo.
  - It is the in-flight message bus between event acceptance and event processing.

## Security And Protection Mode

This repository is intentionally configured for local development convenience, not production hardening.

What is protected in this demo:

- Retraced still uses its normal application-level auth concepts.
  - Publisher calls use the demo API key.
  - Viewer access is mediated through viewer tokens and viewer sessions.
  - Admin and viewer token signing use `HMAC_SECRET_ADMIN` and `HMAC_SECRET_VIEWER`.

- Internal service-to-service communication mostly happens on the private Docker network.
  - Containers resolve each other by service name such as `postgres`, `opensearch`, and `nsqd`.

What is not hardened in this demo:

- OpenSearch security is explicitly disabled for local development.
  - `DISABLE_SECURITY_PLUGIN: "true"`
  - `DISABLE_INSTALL_DEMO_CONFIG: "true"`
  - No OpenSearch authentication is configured in this compose file.

- HTTP is used instead of HTTPS.
  - The Retraced API logs indicate it serves plain HTTP because no TLS certificate or key is configured.

- The shipped credentials and secrets are development-friendly defaults.
  - Examples include `POSTGRES_PASSWORD=password`, `ADMIN_ROOT_TOKEN=dev`, and demo HMAC secrets.

- Data-at-rest encryption is not configured by this repository.
  - The compose file does not enable Postgres encryption, OpenSearch encryption, or disk-level encryption.
  - Persistence relies on Docker-managed container storage/volumes and whatever protection the host machine provides.

- Published ports are for local demo convenience.
  - Postgres, OpenSearch, NSQ, the Retraced API, and the demo UI are exposed on host ports.
  - You should assume anything bound this way is only appropriate for a trusted local machine.

Because of those choices, this setup should not be reused for production or shared environments without adding real secret management, TLS, tighter network exposure, stronger credentials, and datastore security controls.

## Requirements

- Docker Desktop or Docker Engine with Compose support

## Quick Start (Docker Compose Only)

Copy the example environment file if you want to override ports or credentials:

```powershell
Copy-Item .env.example .env
```

Then start the demo:

```powershell
docker compose up
```

## Endpoints (Docker Compose Only)

- Demo UI: `http://localhost:4000`
  - This is the actual browser entrypoint.

- Retraced API base: `http://localhost:3000/auditlog`
  - This is the backend API base path used by the UI and seed script.
  - Visiting `http://localhost:3000/auditlog` directly may return an empty `200` response.
  - That blank response is expected and does not mean the stack is broken.

- OpenSearch: `http://localhost:9200`
- Postgres: `localhost:5434`

If you want to check that the Docker Compose demo is healthy in a browser, use `http://localhost:4000`, not port `3000`.

## What To Try In The UI

The demo page suggests a few searches, but these are good first checks:

- `action:document.*`
- `actor.id:sophia.admin@acme-co.demo`
- `crud:r`
- `action:demo.auditlog.view`

The lightweight UI is intentionally dependency-free and focused on the demo use case: seeded data, quick search, and simple pagination.

## Useful Commands (Docker Compose Only)

Start in the background:

```powershell
docker compose up -d
```

Watch the seeding step:

```powershell
docker compose logs -f demo-seed
```

Watch the processor ingest events:

```powershell
docker compose logs -f retraced-processor
```

Stop the stack:

```powershell
docker compose down
```

Remove containers and data for a clean rerun:

```powershell
docker compose down -v
```

## Configuration

The root `.env.example` file exposes the main knobs:

- `RETRACED_IMAGE_TAG`
- `ADMIN_ROOT_TOKEN`
- `HMAC_SECRET_ADMIN`
- `HMAC_SECRET_VIEWER`
- `POSTGRES_USER`
- `POSTGRES_PASSWORD`
- `POSTGRES_DATABASE`
- `POSTGRES_PORT`
- `RETRACED_PORT`
- `DEMO_UI_PORT`
- `OPENSEARCH_PORT`
- `NSQD_TCP_PORT`
- `NSQD_HTTP_PORT`
- `DEMO_PROJECT_ID`
- `DEMO_PUBLISHER_API_KEY`
- `DEMO_GROUP_ID`
- `DEMO_GROUP_NAME`
- `DEMO_VIEWER_ACTOR_ID`
- `DEMO_VIEW_LOG_ACTION`

The defaults are intentionally development-friendly and should not be reused for production.

## Notes

- This repository pins Retraced to `1.13.1` to stay aligned with the upstream image-based local setup I inspected while building the demo.
- The compose layout mirrors the upstream local Docker setup, but replaces app-specific build steps with published images plus checked-in JavaScript so there is no `npm install` during `docker compose up`.
- Retraced still expects the compatibility setting `ELASTICSEARCH_NODES`, so this repository points that variable at the `opensearch` service.
