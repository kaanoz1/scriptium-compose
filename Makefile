# Usage: make <command> [ENV=pre|prod] [S=service]
# ENV defaults to pre. S limits a command to one service (db, backend, frontend, discord-bot, ollama).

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

# Without build attestations a cached rebuild keeps its image ID, so `up` only recreates containers that really changed.
export BUILDX_NO_DEFAULT_ATTESTATIONS := 1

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

.PHONY: config pull rebuild deploy shell ollama-models

config: ## Validate the merged compose configuration
	$(COMPOSE) config -q && echo "$(STAGE) config OK"

pull: ## Pull the latest prebuilt images (db, ollama)
	$(COMPOSE) pull --ignore-buildable $(S)

rebuild: ## Build images without cache
	$(COMPOSE) build --no-cache $(S)

deploy: ## Pull, build and start everything, removing stale containers
	$(COMPOSE) pull --ignore-buildable
	$(COMPOSE) build
	$(COMPOSE) up -d --remove-orphans

REPOS := . ../scriptium-backend ../scriptium-frontend ../scriptium-discord-bot
APP_SERVICES := backend frontend discord-bot
.PHONY: update

update: ## Pull every repo, rebuild the app images and recreate the containers that changed (keeps data)
	@for r in $(REPOS); do \
		echo "Pulling $$r"; \
		git -C $$r pull --ff-only || { echo "Could not fast-forward $$r. Commit, stash or rebase it first."; exit 1; }; \
	done
	$(COMPOSE) build $(or $(S),$(APP_SERVICES))
	$(COMPOSE) up -d $(or $(S),$(APP_SERVICES))

shell: ## Open a shell in a container (S=backend by default)
	$(COMPOSE) exec $(or $(S),backend) sh

ollama-models: ## List the models Ollama has pulled
	$(COMPOSE) exec ollama ollama list

.PHONY: setup

setup: ## Create missing env files from envs/.env.example
	@for e in preproduction production; do \
		if [ -f envs/.env.$$e ]; then echo "envs/.env.$$e exists, skipped"; \
		else cp envs/.env.example envs/.env.$$e && echo "envs/.env.$$e created, fill in its values"; fi; \
	done

BACKUP_DIR := backups
.PHONY: psql db-backup db-restore

psql: ## Open a psql shell in the database
	$(COMPOSE) exec db sh -c 'psql -U "$$POSTGRES_USER" "$$POSTGRES_DB"'

db-backup: ## Dump the database to backups/
	@mkdir -p $(BACKUP_DIR)
	@f=$(BACKUP_DIR)/$(STAGE)-$$(date +%Y%m%d-%H%M%S).dump; \
	$(COMPOSE) exec -T db sh -c 'pg_dump -U "$$POSTGRES_USER" -Fc "$$POSTGRES_DB"' > "$$f.part" \
		&& mv "$$f.part" "$$f" && echo "Saved $$f" \
		|| { rm -f "$$f.part"; echo "Backup failed."; exit 1; }

db-restore: ## Restore a dump (FILE=backups/<file>.dump)
	@[ -f "$(FILE)" ] || { echo "Usage: make db-restore FILE=backups/<file>.dump [ENV=pre|prod]"; exit 1; }
	$(call confirm,This overwrites the $(STAGE) database with $(FILE). Continue?)
	$(COMPOSE) exec -T db sh -c 'pg_restore -U "$$POSTGRES_USER" -d "$$POSTGRES_DB" --clean --if-exists --no-owner' < $(FILE)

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
