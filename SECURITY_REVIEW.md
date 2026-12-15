# Security Review

| ID | Finding | Severity | Impact | Remediation | Status / residual risk |
|---|---|---|---|---|---|
| F-01 | Container running as root and keeping pip/setuptools inside runtime | High | If someone breaks into the app, they could get root inside the container or use packaging tools (likelihood: low-medium). | Added non-root user app (UID 10001) in Dockerfile, used a multi-stage python:3.13-slim build, added a healthcheck, and uninstalled pip, setuptools, and ensurepip from runtime. | Fixed. Base OS zero-days can still happen, so regular rebuilds are needed. |
| F-02 | Missing security headers and risk of running Flask dev server | Medium | Browser attacks like MIME sniffing or caching sensitive responses, plus Flask dev server is not meant for production (likelihood: medium). | Used Gunicorn in the container, kept debug=False, and added X-Content-Type-Options, Cache-control, and Content-Security-Policy headers in app.py. | Fixed. Low residual risk; headers can be adjusted if HTML pages are added later. |
| F-03 | Outdated or unscanned OS and Python packages | High | Known CVEs in Python libraries or Debian packages could be exploited (likelihood: medium). | Pinned package versions, ran apt-get upgrade in Dockerfile, added pip-audit in CI, and added Trivy scan failing on fixable HIGH or CRITICAL issues. | Fixed. Unfixed upstream CVEs are ignored via ignore-unfixed until a patch is released. |
| F-04 | Secrets could get pushed to git | Critical | Leaked tokens or keys in code or commit history can expose the repo or registry (likelihood: medium). | Used .gitignore, kept secrets out of code/image, and added TruffleHog in CI scanning the full git history on every push and PR. | Fixed. If a secret is pushed before detection, it still needs to be rotated manually. |
| F-05 | Unpinned GitHub Actions, broad token permissions, and ungated release | High | A compromised action or PR could change the build or push bad images (likelihood: low-medium). | Pinned all actions to commit SHAs, set default permissions to contents: read, set persist-credentials: false, and made release run only on main after all 6 jobs pass using GITHUB_TOKEN. | Fixed. Dependabot SHA updates still need a quick check before merging. |
| F-06 | Risky Terraform defaults and no IaC checks | High | Open network rules or broad IAM permissions if applied to cloud (likelihood: medium). | Split inputs/outputs into variables.tf, outputs.tf, and terraform.tfvars.example, kept real tfvars out of git, and added terraform fmt, validate, and Trivy config scan in CI. | Fixed statically. Since terraform apply is not run, cloud drift is not checked. |

## Threat model
- Assets: Flask API app, Docker images in GHCR, GitHub repo and git history, CI tokens (GITHUB_TOKEN), and Terraform files.
- Trust boundaries: Public HTTP requests to port 5000, pull requests from contributors vs main branch and production environment, and CI runner vs GHCR.
- Threat actors: External users hitting the API, compromised dependencies or GitHub Actions, and unauthorized or careless repo contributors.
- Entry points: HTTP routes (/, /health, /ready), pull requests running CI, Python packages and base Docker image, and Terraform files.
- Key abuse cases:
  - Exploiting a vulnerable package in the container and using root or pip inside it.
  - Pushing an API key or password into git history.
  - Using a PR or an unpinned GitHub Action to steal tokens or push a bad image to GHCR.
  - Deploying Terraform with open firewall rules or broad IAM permissions.

## Incident response: leaked credential
1. Contain: Disable the workflow or environment right away so the leaked credential cannot be used in CI.
2. Revoke / rotate: Revoke or delete the leaked token/key at the provider immediately and create a new one. Deleting it from git is not enough.
3. Scope and investigate: Check provider logs, GHCR logs, and GitHub Actions logs to see if anyone used it while it was exposed.
4. Recover: Remove it from the repo, clean git history if needed (using git filter-repo), force push, and clear any CI logs or caches where it appeared.
5. Prevent recurrence: Re-run TruffleHog on full git history, update .gitignore, and use short-lived tokens or OIDC instead of static keys.

## Incident response: suspicious deployment activity
1. Contain: Pause the production environment or disable the release job right away, and revoke active tokens if needed.
2. Investigate: Check GitHub Actions logs to see who triggered the run, which commit ran, and what image was pushed to GHCR.
3. Recover: Check what is running and roll back to the last working commit SHA image from GHCR.
4. Harden: Check repo access, branch protection rules, pinned action SHAs, and secrets before turning deployments back on.

## Unimplemented items
- Cloud terraform apply and OIDC login (id-token: write) are not implemented here; OIDC would be used before deploying to any cloud account.
- Image signing (like cosign) and attaching a release SBOM are not added yet.