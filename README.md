# CI/CD Pipeline

Azure DevOps pipeline that lints, scans, tests, builds, and containerizes the Angular app, pushes the image to Azure Container Registry (ACR), and deploys it to Kubernetes (AKS).

Pipeline file: `azure-pipelines.yaml`

## Branching and environments

| Branch | Environment | Namespace | Azure DevOps Environment | Deploy |
|---|---|---|---|---|
| `develop` | dev | `dev` | `dev.dev` | Automatic |
| `uat` | uat | `uat` | `uat.uat` | Automatic |
| `release` | stage | `stage` | `stage.stage` | Automatic |
| (future) | prod | `prod` | `prod` | Manual approval, separate cluster |

- All three environments run on the AKS cluster `aks-angular-nonprod`, one namespace each.
- A merge to one branch deploys to **only** its matching environment.
- Any other branch (manual run) builds and pushes an image but does not deploy.
- Production is not part of the pipeline.

## Triggers

- **CI trigger:** pushes (including merged PRs) to `develop`, `uat`, and `release`.
- **PR validation:** disabled (`pr: none`).
- Manual runs are possible from any branch via **Pipelines > Run pipeline**.

## Pipeline stages and steps

### Stage 1: Build (runs on every trigger)

Runs on `ubuntu-24.04` with Node.js 14.

| # | Step | Purpose | Blocks the build? |
|---|---|---|---|
| 1 | Install Node.js 14 | Matches the Angular 11 toolchain | Yes |
| 2 | `npm ci` | Install locked dependencies | Yes |
| 3 | `ng lint` | Style and rule checks | Yes |
| 4 | Semgrep | Static analysis for security and bug patterns | No (warning) |
| 5 | `npm audit` | Known dependency vulnerabilities (high and above) | No (warning) |
| 6 | `ng test` | Unit tests (Karma, ChromeHeadless, single run) | Yes |
| 7 | `ng build --configuration production` | Produces `dist/angular11-testing-examples` | Yes |
| 8 | Docker build | nginx image containing the built app | Yes |
| 9 | Docker push | Pushes the image to ACR | Yes |

Steps 4 and 5 use `continueOnError: true`, so findings show as "succeeded with issues". Remove it from a step to turn it into a hard gate.

### Stage 2: Deploy (one of three, chosen by branch)

| Stage | Condition | Environment | Namespace |
|---|---|---|---|
| `DeployDev` | branch is `develop` | `dev.dev` | `dev` |
| `DeployUat` | branch is `uat` | `uat.uat` | `uat` |
| `DeployStage` | branch is `release` | `stage.stage` | `stage` |

Each deploy stage checks out the repo and applies `k8s/deployment.yml` and `k8s/service.yml` with the `KubernetesManifest@1` task. The task substitutes the image tag built in the same run.

## Image tagging

Images are pushed to `admacr202611xx-byexdpcpfee7axfy.azurecr.io/angular-unit-testing` with two tags:

| Tag | Example | Notes |
|---|---|---|
| `<branch>-<yyyyMMddHHmm>` | `develop-202611300717` | Unique per run, includes the source branch. Timestamp is **UTC**. This is the tag that gets deployed. |
| `<short commit SHA>` | `a1b2c3d` | Traces an image back to the code |

The image also carries labels `org.opencontainers.image.version` and `org.opencontainers.image.revision`.

The pipeline run name uses the same `<branch>-<timestamp>` format, so a run can be matched to its image.

## Prerequisites

**Azure DevOps**
- Docker Registry service connection named `acr-connection`, pointing at the ACR.
- Environments `dev`, `uat`, and `stage`, each with a Kubernetes resource on `aks-angular-nonprod` and the matching namespace.
- The pipeline must have permission to use those connections and environments (click **Permit** on the first run).

**Azure**
- AKS cluster `aks-angular-nonprod` with namespaces `dev`, `uat`, and `stage`.
- ACR attached to the cluster (otherwise pods fail with `ImagePullBackOff`).

**Repository**
- `Dockerfile`, `nginx.conf`, `.dockerignore` in the repo root.
- `k8s/deployment.yml` and `k8s/service.yml`.
- `azure-pipelines.yaml` must exist on `develop`, `uat`, and `release`, since each branch runs its own copy.

## Verifying a deployment

1. **Pipelines > Environments > (dev / uat / stage):** the latest deployment appears.
2. **Azure Portal > `aks-angular-nonprod` > Workloads:** filter by namespace, and confirm `angular-unit-testing` is ready.
3. **Services and ingresses:** copy the External IP for the namespace and open `http://<external-ip>`.

Each namespace has its own LoadBalancer Service and therefore its own public IP.
