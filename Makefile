# TemplateRepository — onyks's layer over OpenSSFTemplate (upstream/).
.DEFAULT_GOAL := help
.PHONY: help new dry-run test upstream

# Passed through to upstream's bootstrap.sh when set.
OPTS = $(if $(PROFILE),--profile $(PROFILE)) $(if $(PRESET),--preset $(PRESET)) \
       $(if $(filter command line,$(origin FEATURES)),--features "$(FEATURES)") \
       $(if $(WITH),--with $(WITH)) $(if $(WITHOUT),--without $(WITHOUT))

help: ## Show this help
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

new: ## Scaffold a repository: make new TARGET=../Tool PROFILE=python [PRESET= FEATURES= WITH= WITHOUT=]
	@test -n "$(TARGET)" || { echo "usage: make new TARGET=../Tool PROFILE=python"; exit 2; }
	@scripts/new.sh --target "$(TARGET)" $(OPTS)

dry-run: ## Preview what make new would write
	@scripts/new.sh --target "$(TARGET)" $(OPTS) --dry-run

test: ## Run the end-to-end tests and ShellCheck
	@tests/run-tests.sh

upstream: ## Move upstream/ to OpenSSFTemplate's latest main (then commit the new pin)
	@git submodule update --init --remote upstream
	@git -C upstream log --oneline -1
