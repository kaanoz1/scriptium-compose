# Usage: make <command> [ENV=pre|prod] [S=service]
# ENV defaults to pre. S limits a command to one service (db, backend, frontend, ollama).

ifneq ($(origin ENV),command line)
  ENV := pre
endif

ifeq ($(ENV),prod)
  STAGE := production
else ifeq ($(ENV),pre)
  STAGE := preproduction
else
  $(error ENV must be pre or prod, got '$(ENV)')
endif

COMPOSE := docker compose -f compose.base.yaml -f compose.$(STAGE).yaml --env-file envs/.env.$(STAGE)
S ?=

# Asks before destructive commands. Pass YES=1 to skip the prompt.
define confirm
	@[ "$(YES)" = 1 ] || { printf '%s [y/N] ' "$(1)"; read ans; [ "$$ans" = y ] || { echo "Aborted."; exit 1; }; }
endef

.DEFAULT_GOAL := help
.PHONY: help build up down down-v restart reboot logs ps clean

help: ## Show this help
	@echo "Usage: make <command> [ENV=pre|prod] [S=service]"
	@echo
	@grep -hE '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "} {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

build: ## Build images
	$(COMPOSE) build $(S)

up: ## Start services in the background
	$(COMPOSE) up -d $(S)

down: ## Stop and remove containers
	$(COMPOSE) down

down-v: ## Stop and remove containers and volumes (deletes the database and models)
	$(call confirm,This deletes the $(STAGE) database and Ollama models. Continue?)
	$(COMPOSE) down -v

restart: ## Restart services
	$(COMPOSE) restart $(S)

reboot: ## Recreate all services (down, then up)
	$(COMPOSE) down
	$(COMPOSE) up -d

logs: ## Follow logs
	$(COMPOSE) logs -f $(S)

ps: ## List containers
	$(COMPOSE) ps

clean: ## Remove unused Docker data (affects every project on this machine)
	docker system prune -f

# Older command names, kept so existing scripts and docs keep working.
LEGACY := build-pre build-prod up-pre up-prod reboot-pre
LEGACY_SVC := $(foreach c,build up restart,$(foreach s,db backend frontend ollama,$(foreach e,pre prod,$(c)-$(s)-$(e))))
LEGACY_LOGS := $(addprefix logs-,db backend frontend ollama)
.PHONY: $(LEGACY) $(LEGACY_SVC) $(LEGACY_LOGS)

$(LEGACY):
	@$(MAKE) --no-print-directory $(word 1,$(subst -, ,$@)) ENV=$(word 2,$(subst -, ,$@))

$(LEGACY_SVC):
	@$(MAKE) --no-print-directory $(word 1,$(subst -, ,$@)) S=$(word 2,$(subst -, ,$@)) ENV=$(word 3,$(subst -, ,$@))

$(LEGACY_LOGS):
	@$(MAKE) --no-print-directory logs S=$(@:logs-%=%)
