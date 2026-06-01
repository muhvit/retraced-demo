# Kubernetes Deployment with Terraform and Terragrunt

This directory contains a reusable Terraform module plus two Terragrunt environment wrappers:

- `environments/dev`
  - Targets a local `k3d` Kubernetes cluster that runs inside Docker on developer machines.
- `environments/local-test`
  - Targets a dedicated Linux host that runs MicroK8s on the internal company network.

## Table Of Contents

- [Layout](#layout)
- [What gets deployed](#what-gets-deployed)
- [Environment assumptions](#environment-assumptions)
- [dev on k3d](#dev-on-k3d)
- [local-test on MicroK8s](#local-test-on-microk8s)
- [Apply](#apply)
- [Destroy](#destroy)
- [Notes](#notes)

## Layout

- `terraform/modules/retraced-demo`
  - Reusable Kubernetes module for the full demo stack.
- `root.hcl`
  - Shared inputs and local state configuration.
- `environments/dev/terragrunt.hcl`
  - `k3d`-specific provider and scaling choices.
- `environments/local-test/terragrunt.hcl`
  - MicroK8s-specific provider and scaling choices.
- `k3d/retraced-demo.yaml`
  - Checked-in `k3d` cluster definition for the dev target.
- `../docs/terraform-terragrunt-solution-architecture.puml`
  - Solution-level deployment architecture diagram.

## What gets deployed

The module translates the Docker Compose setup into Kubernetes resources:

- `StatefulSet`
  - `postgres`
  - `elasticsearch`
  - `nsqd`
- `Deployment`
  - `retraced-api`
  - `retraced-processor`
  - `retraced-cron`
  - `demo-ui`
- `Job`
  - `postgres-migration`
  - `elastic-migration`
  - `retraced-bootstrap`
  - `demo-seed`
- `Service`
  - Internal service discovery for each workload
- `Ingress`
  - External entrypoint to the demo UI

The demo UI code is mounted from a ConfigMap so the checked-in JavaScript in this repo remains the source of truth.

## Environment assumptions

### `dev` on `k3d`

- Expected kube context: `k3d-retraced-demo`
- Expected storage class: `local-path`
- Expected ingress class: `traefik`
- Default host: `retraced-demo.localhost`

Example cluster creation:

```sh
k3d cluster create --config infra/k3d/retraced-demo.yaml
```

After the cluster exists, deployment is just:

```sh
cd infra/environments/dev
terragrunt apply
```

The checked-in dev target was tested successfully on June 1, 2026.
The checked-in `k3d` cluster config keeps the default `k3s` service load balancer enabled so Traefik is reachable through the mapped host port.

Ingress-exposed endpoints:

- `http://retraced-demo.localhost/`
  - demo UI
- `http://retraced-demo.localhost/api/session`
  - viewer-session bootstrap endpoint
- `http://retraced-demo.localhost/auditlog/*`
  - proxied Retraced API routes used by the UI

To remove the Kubernetes deployment:

```sh
cd infra/environments/dev
terragrunt destroy
```

To remove the whole local cluster:

```sh
k3d cluster delete retraced-demo
```

### `local-test` on MicroK8s

- Expected kube context: `microk8s`
- Expected storage class: `microk8s-hostpath`
- Default ingress class: `public`
- Default host: `retraced-demo.local-test.internal`

Recommended MicroK8s addons:

```bash
microk8s enable dns ingress hostpath-storage
```

After the cluster is ready, use the same Terragrunt flow as the dev target and just switch to the `local-test` environment directory:

```sh
cd infra/environments/local-test
terragrunt apply
```

The configured ingress host must resolve to the MicroK8s ingress node.
If your MicroK8s ingress class uses a different name, update the environment Terragrunt file before applying.

## Apply

From the repository root:

```sh
cd infra/environments/dev
terragrunt init
terragrunt apply
```

Or for MicroK8s:

```sh
cd infra/environments/local-test
terragrunt init
terragrunt apply
```

## Destroy

Remove the `dev` deployment:

```sh
cd infra/environments/dev
terragrunt destroy
```

Remove the `local-test` deployment:

```sh
cd infra/environments/local-test
terragrunt destroy
```

If you also want to remove the local `k3d` cluster itself:

```sh
k3d cluster delete retraced-demo
```

## Notes

- Terraform state is configured with the local backend and is stored per environment directory.
- Terragrunt uses [root.hcl](/c:/Dev/Git/GitHub/retraced-demo/infra/root.hcl) as the shared parent config to avoid the deprecated root `terragrunt.hcl` pattern.
- Both targets now inject `NO_PROXY` and clear broken proxy variables for Terraform and the Kubernetes provider, so `terragrunt apply` does not depend on manual proxy cleanup.
- The demo keeps the same development-friendly secrets as the Docker Compose setup. Replace them before sharing beyond trusted internal use.
- `demo-ui`, `retraced-api`, and `retraced-processor` are the main horizontal scale targets.
- `retraced-cron`, bootstrap, and migration jobs are intentionally single-instance.
- `postgres`, `elasticsearch`, and `nsqd` are stateful and should be scaled with cluster-aware strategies rather than by blindly increasing replicas.
