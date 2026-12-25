# AGENTS.md

## Project Overview

pptx2txt is a Python tool that converts PowerPoint `.pptx` files to text format. It extracts text from slides including regular text, tables, and grouped shapes.

## Key Commands

Run `make help` to list all targets.

Run `make hooks` once after cloning. It installs a pre-commit hook that automatically updates the version number in `pptx2txt.py` to the current date (YYYY-MM-DD format) whenever `pptx2txt.py` is modified and committed.

When `make trivy` reports vulnerabilities whose fixed versions the distribution already ships, run `NO_CACHE=1 make trivy` to rebuild the cached layers that still hold the old packages.

To add or remove dependencies, edit `pyproject.toml`, then run `make update_uv_lock` to regenerate `uv.lock` and `requirements.txt` with pinned versions.

## Architecture Notes

- **Main Script**: `pptx2txt.py` - Core conversion logic using python-pptx library
- **Shell Wrappers**: `pptx2txt` (production) and `pptx2txt_dev` (development) - Convenient wrapper scripts for running the tool via Docker; `pptx2txt` is self-contained so it can be copied and used on its own, and must not source `tools/`
- **Docker Support**: Two Dockerfiles - production (`Dockerfile`) and development (`dev.Dockerfile`)
- **Testing**: Shell scripts in `test/` run the production image through the `pptx2txt` wrapper; `test_basic.sh` checks that the image itself does not run as root and compares the converted text with `test/expected/`, and `test_error_scenarios.sh` checks exit codes and messages of error cases. `test_basic.bat` runs the basic test on Windows with the host Python

## Development Workflow

1. The project uses containerized tools for consistency - most development tools (ruff, ty, shellcheck, etc.) run inside Docker containers
2. When running Python code for testing or verification, always use `./pptx2txt_dev python3` instead of the host's `python3` to ensure correct dependencies and environment
3. Shell scripts meant to be run directly (with a shebang and execute permission) follow strict error handling (`set -Eeu -o pipefail`); files meant to be sourced leave shell options to the caller

## Decisions

- **Dependencies pinned in `uv.lock`**: The container images install from `uv.lock`, and local installs without containers (see README) install from `requirements.txt` exported from it, so every environment runs the tested versions. Runtime and development dependencies are resolved together, so a development tool may constrain a runtime version; this is accepted as keeping the tested and shipped versions identical
- **Exported `requirements.txt` committed**: Windows users install with pip through `setup.bat` instead of uv, because the SendTo shortcut records the interpreter path and a system Python is less likely to disappear from under it than the uv-managed Python behind a project venv; the exported file gives them the pinned versions without uv
- **Development dependencies as an extra**: `dev` stays in `[project.optional-dependencies]` rather than `[dependency-groups]`, because `uv sync` installs the `dev` group by default but not extras, so a plain `uv sync` installs only what the application needs
- **No platform restriction in `uv.lock`**: `[tool.uv] environments` is left unset because narrowing it drops only wheels, not packages, while making installs fail on unlisted platforms; revisit if the daily update check keeps reporting lock changes caused only by platforms nobody uses
- **Permanent package upgrade in the image**: The Dockerfile always runs `apt-get upgrade` instead of upgrading only the packages a CVE names, so Debian security fixes reach the image without a commit: when the published image has a CVE with a fixed version, run the CI workflow manually from GitHub to rebuild it, and tell rebuilds of the same commit apart by the `org.opencontainers.image.created` label; the cost is a slightly larger image and builds that depend on the Debian mirrors
- **System Python in images**: The Dockerfiles run `uv sync` with `UV_PROJECT_ENVIRONMENT=/usr/local` instead of creating a venv, so the installed commands stay on the default `PATH`
