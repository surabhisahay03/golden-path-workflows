# golden-path-workflows

Reusable GitHub Actions workflows and standard image builds. Application repositories
contain code, a Makefile and two short caller workflows. All check, scan, build and release
logic is here.

## Use it in an application

Copy [templates/python](templates/python). Its caller workflows name the language and
version:

```yaml
jobs:
  checks:
    uses: surabhisahay03/golden-path-workflows/.github/workflows/pr-checks.yml@v1
    with:
      language: python
      version: "3.14"
```

Require one check in the branch rules: `checks / gate`.

| Job | What it does |
|---|---|
| `validate` | Rejects a language or version that is not supported |
| `make-targets` | Runs the make targets and requires 80% line coverage |
| `dependencies` | Creates an SBOM from the lock file and scans it |
| `image` | Builds the image with the standard Dockerfile and scans it |
| `gate` | Succeeds only if every other job succeeded |

## What your application needs

- A repository name with lowercase letters, digits and single hyphens.
- A `Makefile` with `format-check`, `lint` and `test`. They run in a container without a
  token or secrets.
- `make test` writes a Cobertura report to `coverage.xml`.
- No Dockerfile. One in the repository is ignored.
- For Python: `pyproject.toml`, `uv.lock`, and `app/main.py` with an ASGI application named
  `app`.

The container listens on port 8080 as user 10001, with a read-only root file system.

## Release and weekly rescan

A push to `main` starts two workflows. Only repositories in
[config/release.json](config/release.json) can release.

| Workflow | Azure access | What it does |
|---|---|---|
| `build.yml` | Writes `candidates/*` | Repeats all pull request checks, builds and pushes |
| `release.yml` | Reads `candidates/*`, writes `releases/*`, signs | Scans, copies by digest, signs, attests, verifies, then moves the `main` tag |
| `rescan.yml` | Reads `releases/*` | Every Monday, scans the images that run in `dev` again |

- The image name and commit come from GitHub, never from the caller.
- Each release has a signature, an SBOM and SLSA provenance. Deploy it by digest.
- A candidate must be a single image, because the scan checks only one platform.
- The release keeps the image as an artifact for one day. Everyone who can read the
  application repository can download it.
- A failed rescan means that an image is vulnerable or could not be scanned.

```bash
scripts/verify-release.sh IMAGE@DIGEST BUILDER_ID OWNER/REPOSITORY COMMIT
gh workflow run rescan.yml
```

## Exceptions

Trivy reports high and critical vulnerabilities. A critical one with a fix blocks. An
exception in [trivy/exceptions.trivyignore.yaml](trivy/exceptions.trivyignore.yaml) needs a
reason and an end date. Trivy settings in application repositories have no effect.

## Add a language

1. Add `builds/LANGUAGE/Dockerfile` and `Dockerfile.dockerignore`. The first line is
   `# golden-path-version: VERSION`. The stage `toolchain` contains make and the language
   tools. The last stage is named `runtime`.
2. Add `templates/LANGUAGE` with a Makefile and the caller workflows.

## Versions

Callers use the tag `v1`. It is locked, so nobody can move it. An administrator must change the
tag rules first, and only for a compatible change. An incompatible change gets a new tag.
