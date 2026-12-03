MAKEFLAGS += --no-builtin-rules
MAKEFLAGS += --warn-undefined-variables
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
ALL_TARGETS := $(shell grep -E -o ^[0-9A-Za-z_-]+: $(MAKEFILE_LIST) | sed 's/://')
.PHONY: $(ALL_TARGETS)
.DEFAULT_GOAL := help

actionlint: ## Lint GitHub Actions workflow files
	@echo -e "\033[36m$@\033[0m"
	@./tools/actionlint.sh

all: check_for_updates format lint update_uv_lock mypy pip_licenses dive trivy test ## Check for updates, format, lint, update uv.lock, mypy, check licenses, build, scan image, and test

build: ## Build image 'shakiyam/pptx2txt' from Dockerfile
	@echo -e "\033[36m$@\033[0m"
	@./tools/build.sh ghcr.io/shakiyam/pptx2txt Dockerfile

build_dev: ## Build image 'shakiyam/pptx2txt_dev' from dev.Dockerfile
	@echo -e "\033[36m$@\033[0m"
	@./tools/build.sh ghcr.io/shakiyam/pptx2txt_dev dev.Dockerfile

check_for_action_updates: ## Check for GitHub Actions updates
	@echo -e "\033[36m$@\033[0m"
	@./tools/check_for_action_updates.sh actions/checkout
	@./tools/check_for_action_updates.sh docker/build-push-action
	@./tools/check_for_action_updates.sh docker/login-action
	@./tools/check_for_action_updates.sh docker/setup-buildx-action
	@./tools/check_for_action_updates.sh docker/setup-qemu-action

check_for_image_updates: ## Check for image updates
	@echo -e "\033[36m$@\033[0m"
	@./tools/check_for_image_updates.sh "$$(awk '/^FROM /{print $$2; exit}' Dockerfile)" python:slim
	@./tools/check_for_image_updates.sh "$$(awk 'match($$0, /ghcr\.io\/astral-sh\/uv:[^ ,]+/){print substr($$0, RSTART, RLENGTH); exit}' Dockerfile)" ghcr.io/astral-sh/uv:latest
	@./tools/check_for_image_updates.sh "$$(awk -F'"' '/readonly UV_IMAGE=/{print $$2; exit}' tools/uv.sh)" ghcr.io/astral-sh/uv:python3.15-trixie-slim

check_for_updates: check_for_action_updates check_for_image_updates ## Check for updates to all dependencies

dive: build ## Analyze Docker image layers
	@echo -e "\033[36m$@\033[0m"
	@./tools/dive.sh --ci ghcr.io/shakiyam/pptx2txt:latest | awk '/Inefficient Files:/{skip=1} /Results:/{skip=0} !skip'

# --space-redirects=false writes redirects like shfmt does (>/dev/null); dockerfmt 1.0 adds a space by default
dockerfmt: ## Format Dockerfile
	@echo -e "\033[36m$@\033[0m"
	@./tools/dockerfmt.sh -i 2 -n --space-redirects=false -w Dockerfile dev.Dockerfile

format: dockerfmt ruff_format shfmt yamlfmt ## Run all formatting

hadolint: ## Lint Dockerfile
	@echo -e "\033[36m$@\033[0m"
	@./tools/hadolint.sh Dockerfile dev.Dockerfile

help: ## Print this help
	@echo 'Usage: make [target]'
	@echo ''
	@echo 'Targets:'
	@awk 'BEGIN {FS = ":.*?## "} /^[0-9A-Za-z_-]+:.*?## / {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

hooks: ## Install git hooks
	@echo -e "\033[36m$@\033[0m"
	@ln -sf ../../hooks/pre-commit .git/hooks/pre-commit
	@echo "Git hooks installed"

lint: actionlint hadolint markdownlint ruff shellcheck zizmor ## Run all linting

markdownlint: ## Lint Markdown files
	@echo -e "\033[36m$@\033[0m"
	@./tools/markdownlint-cli2.sh "*.md"

mypy: build_dev ## Check Python types
	@echo -e "\033[36m$@\033[0m"
	@[[ -d .mypy_cache ]] || mkdir .mypy_cache
	@./pptx2txt_dev mypy *.py

# Weak copyleft (e.g. MPL 2.0, LGPL) is allowed for unmodified dependencies;
# --with-system keeps pip-licenses' own dependencies, which the application may share, in the check
pip_licenses: build_dev ## Check licenses of Python dependencies
	@echo -e "\033[36m$@\033[0m"
	@./pptx2txt_dev pip-licenses --with-system --allow-only="BSD License;BSD-2-Clause;BSD-3-Clause;MIT;MIT License;MIT-CMU;Mozilla Public License 2.0 (MPL 2.0);PSF-2.0"

ruff: ## Lint Python code
	@echo -e "\033[36m$@\033[0m"
	@./tools/ruff.sh check

ruff_format: ## Format Python code
	@echo -e "\033[36m$@\033[0m"
	@./tools/ruff.sh format

shellcheck: ## Lint shell scripts
	@echo -e "\033[36m$@\033[0m"
	@./tools/shellcheck.sh pptx2txt pptx2txt_dev test/*.sh tools/*.sh hooks/*

shfmt: ## Format shell scripts
	@echo -e "\033[36m$@\033[0m"
	@./tools/shfmt.sh -l -w -i 2 -ci -bn pptx2txt pptx2txt_dev test/*.sh tools/*.sh hooks/*

test: build ## Test pptx2txt
	@echo -e "\033[36m$@\033[0m"
	@./test/test_basic.sh
	@./test/clean.sh
	@./test/test_error_scenarios.sh

trivy: build ## Scan Docker image for vulnerabilities
	@echo -e "\033[36m$@\033[0m"
	@./tools/trivy.sh image --quiet --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 ghcr.io/shakiyam/pptx2txt | sed -n '/^Total:/,$$p'

# --image-src remote skips a same-named local build, which trivy prefers by default
trivy_published: ## Scan published Docker image for vulnerabilities
	@echo -e "\033[36m$@\033[0m"
	@./tools/trivy.sh image --quiet --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 --image-src remote ghcr.io/shakiyam/pptx2txt:latest | sed -n '/^Total:/,$$p'

# Exporting in the same recipe keeps requirements.txt, which pip installs without containers, in step with uv.lock
update_uv_lock: ## Update uv.lock and export requirements.txt from it
	@echo -e "\033[36m$@\033[0m"
	@./tools/uv.sh lock --upgrade
	@./tools/uv.sh export --locked --no-emit-project --output-file requirements.txt

yamlfmt: ## Format YAML files
	@echo -e "\033[36m$@\033[0m"
	@./tools/yamlfmt.sh .github/zizmor.yml .github/workflows/*.yml

zizmor: ## Lint GitHub Actions workflows for security issues
	@echo -e "\033[36m$@\033[0m"
	@./tools/zizmor.sh --strict-collection --persona=auditor .
