# golden-path-workflows

Reusable GitHub Actions workflows and standard image builds. Application
repositories contain code, a Makefile and a short caller workflow. This
repository contains all check, scan and build logic.

## Pull request checks

```yaml
jobs:
  checks:
    uses: surabhisahay03/golden-path-workflows/.github/workflows/pr-checks.yml@v1
    with:
      language: python
      version: "3.14"
```

| Job | What it does |
|---|---|
| `validate` | Rejects a language or version that is not supported |
| `make-targets` | Runs `format-check`, `lint` and `test`, then requires 80% line coverage |
| `dependencies` | Creates an SBOM from the lock file and scans it |
| `image` | Builds the image with the standard Dockerfile and scans it. Nothing is pushed. |
| `gate` | Succeeds only if every other job succeeded |

Require one check in branch rules: `checks / gate`.

The make targets run in a container that receives the application files only. It
has no token, no secrets and no runner environment variables.

## Build and release

A push to `main` runs two more reusable workflows. See
[templates/python](templates/python/.github/workflows/release.yml) for the caller.

| Workflow | Azure identity | What it does |
|---|---|---|
| `build.yml` | Writes `candidates/*` | Checks the allow-list, repeats all pull request checks, builds and pushes |
| `release.yml` | Reads `candidates/*`, writes `releases/*`, signs | Scans without Azure access, copies by digest, signs, attests, verifies, then moves the `main` tag |

Only repositories in [config/release.json](config/release.json) can release. The
image name and commit come from GitHub, never from the caller. Each release has a
signature, a CycloneDX SBOM and SLSA provenance. To check one:

```bash
scripts/verify-release.sh IMAGE@DIGEST BUILDER_ID OWNER/REPOSITORY COMMIT
```

A candidate must be a single image. The release refuses a multi-platform index,
because the scan would check only one of its images.

The release passes the image to its scan job as an artifact that is kept for one
day. Everyone who can read the calling repository can download it.

The `main` tag marks the newest verified release. Deployments must use its digest.

## Application contract

- `Makefile` with the targets `format-check`, `lint` and `test`
- `make test` writes a Cobertura report to `coverage.xml`
- No Dockerfile. One in the repository is ignored.

Python applications also need:

| Path | Content |
|---|---|
| `pyproject.toml`, `uv.lock` | Dependencies, locked with uv |
| `app/main.py` | ASGI application named `app` |

The container listens on port 8080 as user 10001 and supports a read-only root
file system. Start from [templates/python](templates/python).

## Vulnerability scans

Trivy is the only scanner. High and critical vulnerabilities are reported. A
critical vulnerability that has a fix blocks the pull request.

Exceptions are listed in
[trivy/exceptions.trivyignore.yaml](trivy/exceptions.trivyignore.yaml). Each one
needs a reason and an end date. Trivy settings in application repositories have
no effect.

Every Monday, `rescan.yml` scans the images that run in `dev` again with a current
database. A failed run means that an image has a critical vulnerability with a fix,
or that it could not be scanned. To start it by hand:

```bash
gh workflow run rescan.yml
```

## Adding a language

1. Add `builds/LANGUAGE/Dockerfile` and `Dockerfile.dockerignore`. The first
   line is `# golden-path-version: VERSION`. A `toolchain` stage contains make
   and the language tools. The last stage is named `runtime`.
2. Add `templates/LANGUAGE` with a Makefile and the caller workflow.

The workflow does not change.

## Versions

Callers use the `v1` tag. It moves to a new commit for compatible changes. Only
repository administrators can move it. An incompatible change gets a `v2` tag.
