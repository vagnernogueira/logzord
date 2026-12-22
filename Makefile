.DEFAULT_GOAL := help
.PHONY: help
help:
	@echo "help - Lista os alvos e seus parâmetros"
	@echo "dev - Executa o projeto em desenvolvimento"
	@echo "test - Executa os testes"
	@echo "check - Executa testes e verificações do projeto"
	@echo "check-backend - Valida o backend"
	@echo "check-frontend - Valida e compila o frontend"
	@echo "build-local - Compila o frontend localmente"
	@echo "test-image - Testa IMAGE com COMPONENT, VERSION e OUTPUT"
	@echo "run - Inicia os serviços com a imagem publicada e VERSION"
	@echo "status - Exibe o estado dos serviços"
	@echo "stop - Para os serviços sem excluir volumes"
	@echo "build - Constrói a imagem local com GITHUB_TOKEN"
	@echo "logs - Acompanha os logs"
	@echo "clean - Remove contêineres e volumes, inclusive órfãos"
	@echo "log-gen - Inicia o gerador de logs de teste"
	@echo "stop-log-gen - Para o gerador de logs"
	@echo "reset-log-gen - Esvazia o log de teste"

.PHONY: dev test check check-backend check-frontend build-local test-image run status stop build logs clean log-gen stop-log-gen reset-log-gen

# Como estamos operando com podman, usaremos podman-compose ou o comando nativo podman compose
COMPOSE ?= podman compose -p $(LOGZORD_NAME)
CONTAINER_ENGINE ?= podman
LOG_GENERATOR_SCRIPT ?= ./wkr/generate-logs.sh
LOG_GENERATOR_PIDFILE ?= ./wkr/generate-logs.pid
LOG_GENERATOR_OUT ?= ./wkr/generate-logs.out

VERSION ?= latest
REGISTRY := ghcr.io/vagnernogueira/logzord
export LOGZORD_IMAGE := $(REGISTRY)$(if $(filter sha256:%,$(VERSION)),@,:$(if $(filter latest v%,$(VERSION)),,v))$(VERSION)
export LOGZORD_PORT ?= 3001
export LOGZORD_NAME ?= logzord

dev:
	npm run dev

test:
	sh scripts/test-health.sh
	npm --workspace=backend run test
	npm --workspace=frontend run test

# O runner compartilhado chega sem dependências ou secrets. O job frontend
# instala o workspace privado e completa as verificações na mesma revisão.
check:
	node scripts/check-version.cjs
	sh scripts/test-health.sh
ifeq ($(GITHUB_ACTIONS),true)
	npm ci --workspace=backend --include-workspace-root=false
	$(MAKE) check-backend
else
	$(MAKE) check-backend
	$(MAKE) check-frontend
endif

check-backend:
	npm --workspace=backend run lint
	npm --workspace=backend run test

check-frontend:
	npm --workspace=frontend run lint
	npm --workspace=frontend run typecheck
	npm --workspace=frontend run test
	$(MAKE) build-local

build-local:
	npm --workspace=frontend run build

test-image:
	@test "$(COMPONENT)" = logzord && test "$(OUTPUT)" = logzord && test -n "$(IMAGE)"
	@CONTAINER_ENGINE="$(CONTAINER_ENGINE)" sh scripts/test-image.sh "$(IMAGE)" "$(VERSION)"

run:
	$(CONTAINER_ENGINE) pull "$(LOGZORD_IMAGE)"
	@set -eu; \
	expected=$$($(CONTAINER_ENGINE) image inspect --format '{{.Id}}' "$(LOGZORD_IMAGE)"); \
	current=$$($(CONTAINER_ENGINE) inspect --type container --format '{{.Image}} {{.State.Running}} {{index .Config.Labels "com.docker.compose.project"}}' "$(LOGZORD_NAME)" 2>/dev/null || true); \
	case "$$current" in ""|*" $(LOGZORD_NAME)") ;; *) echo "Contêiner de outro projeto" >&2; exit 1 ;; esac; \
	if [ -z "$$current" ]; then \
		$(COMPOSE) up -d; \
	elif [ "$$current" != "$$expected true $(LOGZORD_NAME)" ] || \
	   [ "$$($(CONTAINER_ENGINE) port "$(LOGZORD_NAME)" 3001/tcp)" != "127.0.0.1:$(LOGZORD_PORT)" ]; then \
		$(COMPOSE) up -d --force-recreate; \
	fi
	@sh scripts/health.sh "$(LOGZORD_PORT)"
	@test "$$($(CONTAINER_ENGINE) inspect --format '{{.Image}}' "$(LOGZORD_NAME)")" = "$$($(CONTAINER_ENGINE) image inspect --format '{{.Id}}' "$(LOGZORD_IMAGE)")"

status:
	$(COMPOSE) ps
	$(CONTAINER_ENGINE) inspect --format '{{.ImageName}} {{.ImageDigest}} {{index .Config.Labels "org.opencontainers.image.revision"}}' "$(LOGZORD_NAME)"
	@sh scripts/health.sh "$(LOGZORD_PORT)"

stop:
	@echo "Parando os serviços do Logzord..."
	$(COMPOSE) down

build:
	@set -eu; \
	if [ -z "$${GITHUB_TOKEN:-}" ]; then \
		echo "GITHUB_TOKEN precisa estar configurado para o build (instalação de @vagnernogueira/vsshellcode)." >&2; \
		exit 1; \
	fi; \
	secret_file="$$(mktemp)"; \
	trap 'rm -f "$$secret_file"' EXIT; \
	chmod 600 "$$secret_file"; \
	printf '%s' "$$GITHUB_TOKEN" > "$$secret_file"; \
	echo "Construindo a imagem do Logzord..."; \
	$(CONTAINER_ENGINE) build --build-arg NODE_VERSION="$$(node -p 'require("./delivery.json").nodeVersion')" --secret id=GITHUB_TOKEN,src="$$secret_file",type=file -f Dockerfile.logzord -t logzord .

logs:
	$(COMPOSE) logs -f

clean:
	@echo "Limpando os containers e volumes órfãos..."
	$(COMPOSE) down -v --remove-orphans

log-gen:
	@mkdir -p ./wkr
	@if [ -f "$(LOG_GENERATOR_PIDFILE)" ] && kill -0 "$$(cat "$(LOG_GENERATOR_PIDFILE)")" 2>/dev/null; then \
		echo "Gerador de logs já está em execução."; \
	else \
		echo "Iniciando gerador de logs..."; \
		nohup "$(LOG_GENERATOR_SCRIPT)" > "$(LOG_GENERATOR_OUT)" 2>&1 & \
		echo $$! > "$(LOG_GENERATOR_PIDFILE)"; \
		echo "PID salvo em $(LOG_GENERATOR_PIDFILE)"; \
	fi

stop-log-gen:
	@pidfile="$(LOG_GENERATOR_PIDFILE)"; \
	if [ ! -f "$$pidfile" ]; then \
		echo "Nenhum PID file encontrado em $$pidfile."; \
	elif kill -0 "$$(cat "$$pidfile")" 2>/dev/null; then \
		kill "$$(cat "$$pidfile")"; \
		rm -f "$$pidfile"; \
		echo "Gerador de logs encerrado."; \
	else \
		rm -f "$$pidfile"; \
		echo "PID file removido; gerador não estava em execução."; \
	fi

reset-log-gen:
	@mkdir -p ./wkr
	@: > ./wkr/sample.log
	@echo "Arquivo ./wkr/sample.log reiniciado."
