# DevSecOps Assignment

This repo has a small Flask app, a Dockerfile, Terraform files, and a GitHub Actions pipeline.
## Architecture

```mermaid
flowchart LR
    Dev[Git Push / PR] --> CI[GitHub Actions CI]
    CI --> Checks[Ruff + Pytest + TruffleHog + pip-audit + Trivy + Terraform]
    Checks -->|main only| GHCR[GHCR SHA Image]
    Client[HTTP Client] --> Gunicorn[Non-root Docker Container :5000] --> Flask[app.py / /health /ready]
```

## How to run and test locally

You need Python 3.13+.

```bash
python -m venv .venv
source .venv/bin/activate        # on Windows: .venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
```

Run lint, tests, and dependency scan:

```bash
ruff check .
ruff format --check .
python -m pytest -q
pip-audit -r requirements-dev.txt
```

Run the app:

```bash
python app.py
```

Routes: `/`, `/health`, `/ready`

Run with Docker:

```bash
docker build -t assignment_demo:local .
docker run --rm -d --name assignment_demo -p 5000:5000 assignment_demo:local
curl -fsS http://127.0.0.1:5000/health
```

Check Terraform files (we don't run terraform apply for this assignment):

```bash
cd terraform
terraform fmt -check -diff -recursive
terraform init -backend=false -input=false
terraform validate
```

## CI/CD Pipeline

The workflow is in `.github/workflows/pipeline.yml`. It runs on push to main, pull requests, and manual runs. Actions are pinned to commit SHAs, and default permissions are `contents: read`.

What each job does:

1. lint test: Runs `ruff` (for code style and basic security checks) and `pytest` for unit tests.
2. secret scan: Runs TruffleHog on the full git history so old commits are checked too. Fails if any secret is found.
3. dependency scan: Runs `pip-audit` on `requirements-dev.txt` to check for vulnerable packages.
4. build scan: Builds the Docker image, scans it with Trivy (fails on fixable HIGH or CRITICAL CVEs), checks the container is not running as root, and tests `/health` (200) and `/config` (404).
5. iac scan: Scans the `terraform/` folder with Trivy and fails on HIGH or CRITICAL issues.
6. terraform validate: Checks formatting and validates the Terraform config.
7. release: Runs only on push to main after all 6 jobs pass. It builds and pushes the image tagged with the commit SHA to GHCR using `GITHUB_TOKEN`.

Note on OIDC: Pushing to GHCR uses `GITHUB_TOKEN` so we don't store any static keys. If this were deploying to AWS/GCP/Azure, I would add `id-token: write` permission and use OIDC to get temporary cloud credentials instead of saving long-lived access keys in secrets.

## Assumptions and what is not implemented

- This is a simple demo app with no database or secrets needed at runtime.
- `terraform apply` is not run so nothing gets deployed to a public cloud.
- Cloud deployment with OIDC and a `/metrics` endpoint are not implemented yet. For production, I would add `prometheus-flask-exporter` for metrics and set up OIDC role assumption for cloud deploys.

## Health checks, logs, rollback, and debugging

- Health checks and logs: `/health` is used for the Docker healthcheck and `/ready` for readiness. Logs go to stdout via Python logging (`LOG_LEVEL`) and Gunicorn (`--access-logfile -`).
- What to alert on: `/health` failing repeatedly, container restarts or out-of-memory errors, high 5xx error rates, and failed security checks on main.
- Rollback: Images are tagged with the git commit SHA instead of `latest`. To roll back, just redeploy the previous working SHA image from GHCR or revert the commit on main.
- If a build fails: Check which job failed in GitHub Actions, run that same command locally (`ruff`, `pytest`, `pip-audit`, or `docker build`), and fix the issue.
- If the app is unhealthy after deploy: Check `docker logs` for errors, test `/health` and `/ready` on port 5000, check recent env variable or memory changes, and roll back to the previous SHA image if needed.