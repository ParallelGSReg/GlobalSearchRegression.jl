# GlobalSearchRegression.jl - Makefile
# The entry point for the repo's commands; `make` alone prints the help. Needs git, Julia through
# juliaup (https://github.com/JuliaLang/juliaup: `juliaup add release` and `juliaup add lts`) and
# uv (https://docs.astral.sh/uv/), which runs pre-commit at a pinned version with no install step.

# pre-commit, pinned like every other tool version; Dependabot bumps the hook revs it runs.
PRE_COMMIT := uvx pre-commit@4.7.0
# The Julia that `make test` runs: `make test JULIA="julia +lts"` runs the oldest supported one.
JULIA ?= julia

# Green OK.
define ECHO_OK
	@printf '\033[32m%s\033[0m\n' "$(1)"
endef

# The help, the same block in every Makefile of the repo: `$(call HELP,<title>)`. It is built from
# the comments next to each target, so a new target shows up in it by itself:
#   ##@ TITLE           starts a group
#   target: ## text     the target and what it does
#   ##| text            one more line for the target above it
#   ##> make …          an example, listed at the end
define HELP
	@printf '\n\033[1;36m%s\033[0m\n' "$(1)"; printf '%s\n' "$(1)" | sed 's/./=/g'
	@awk 'BEGIN { FS = ":.*## " } \
		/^##@ / { printf "\n\033[36m%s\033[0m\n", substr($$0, 5); next } \
		/^[a-z][a-z0-9-]*:.*## / { printf "  \033[1m%-22s\033[0m %s\n", $$1, $$2; t++; next } \
		/^##\| / { printf "  %-22s %s\n", "", substr($$0, 5); next } \
		/^##> / { examples[n++] = substr($$0, 5); next } \
		END { \
			if (!t) printf "\n  No targets yet.\n"; \
			if (n) { printf "\n  Examples:\n"; for (i = 0; i < n; i++) printf "    %s\n", examples[i] } \
			print "" \
		}' $(firstword $(MAKEFILE_LIST))
endef


.DEFAULT_GOAL := help
.PHONY: help setup check test test-tooling lint-docs check-docs check-pins lint-workflows megalinter \
	sync-agents check-agents

help:
	$(call HELP,GlobalSearchRegression.jl - repo commands)

##@ SETUP

setup: ## once per clone: the git hooks (pre-commit, commit-msg) and the
##| package's dependencies; needs juliaup and uv
	@echo "INFO: Installing the git hooks (pre-commit, commit-msg)..."
	@$(PRE_COMMIT) install --install-hooks
	@echo "INFO: Instantiating the package environment..."
	@$(JULIA) --project=. -e 'using Pkg; Pkg.instantiate()'
	$(call ECHO_OK,OK: Setup complete. Run make check and make test.)

##@ CHECKS

check: ## THE GATE: every hook of .pre-commit-config.yaml over the whole repo,
##| exactly what checks.yaml runs in CI
	@echo "INFO: Running every pre-commit hook on the whole repository..."
	@$(PRE_COMMIT) run --all-files --show-diff-on-failure
	$(call ECHO_OK,OK: All checks passed.)
##> make check

test: ## the test suite (Aqua included), what tests.yaml runs; a few minutes
##| JULIA="julia +lts" runs it on the oldest supported Julia
	@echo "INFO: Running the test suite with $(JULIA)..."
	@# The Manifest is git-ignored and per Julia version: drop it so each run resolves its own.
	@rm -f Manifest.toml
	@$(JULIA) --project=. -e 'using Pkg; Pkg.test()'
	$(call ECHO_OK,OK: Tests passed.)
##> make test JULIA="julia +lts"

test-tooling: ## the tests of tooling/ and of the auditors' workflow (needs Node.js)
	@python3 -m unittest discover -s tooling/tests
	$(call ECHO_OK,OK: Tooling tests passed.)

lint-docs: ## Markdown (markdownlint)
	@$(PRE_COMMIT) run markdownlint-cli2 --all-files

check-docs: ## fail on a broken relative link or #anchor in the Markdown docs,
##| or an ADR that is not in the index
	@python3 tooling/check_docs.py

check-pins: ## fail if a version written in two files is not the same in both
	@python3 tooling/check_pins.py

lint-workflows: ## the GitHub workflows: actionlint, and zizmor for their security
	@$(PRE_COMMIT) run actionlint --all-files
	@$(PRE_COMMIT) run zizmor --all-files

megalinter: ## the wider linters of code-quality.yaml; needs Docker
	@docker run --rm --platform linux/amd64 -v "$(CURDIR):/tmp/lint" -e VALIDATE_ALL_CODEBASE=true \
		ghcr.io/oxsecurity/megalinter-python:v10.2.0

##@ AGENTS

sync-agents: ## regenerate the agent pointers in .claude/skills/ from .agents/
	@python3 tooling/sync_agents.py

check-agents: ## fail if the agent pointers drifted from .agents/
	@python3 tooling/sync_agents.py --check
