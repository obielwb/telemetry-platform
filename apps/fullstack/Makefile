# Local development for the public, synthetic-only application.
.DEFAULT_GOAL := help
UV ?= uv
PUBLIC_PG_PORT ?= 55433
DATABASE_URL ?= postgresql://argus:argus@127.0.0.1:$(PUBLIC_PG_PORT)/argus_public
TEST_DATABASE_URL ?= postgresql://argus:argus@127.0.0.1:$(PUBLIC_PG_PORT)/argus_public_test
API_PORT ?= 5001
WEB_PORT ?= 3000
ARGUS_API_URL ?= http://127.0.0.1:$(API_PORT)
PYTHON_APPS := common worker simulator processing loader authorizer backend agente tools
export PUBLIC_PG_PORT
.PHONY: help setup db-up db-stop migrate seed backend frontend test lint frontend-build privacy-check check

help: ## List supported local commands
	@awk 'BEGIN {FS = ":.*## "}; /^[a-z-]+:.*## / {printf "  %-18s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

setup: ## Install locked Python and frontend dependencies
	@set -e; for app in $(PYTHON_APPS); do (cd $$app && $(UV) sync --frozen --all-extras); done
	cd frontend && npm ci

db-up: ## Start the dedicated database and create its separate test database
	docker compose up -d --wait db
	@docker compose exec -T db sh -c 'psql -U argus -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = '\''argus_public_test'\''" | grep -q 1 || createdb -U argus argus_public_test'

db-stop: ## Stop the public demo database while preserving its volume
	docker compose stop db

migrate: ## Apply the public schema to the local demo database
	cd tools && DATABASE_URL="$(DATABASE_URL)" $(UV) run --frozen python migrate.py aplicar

seed: ## Load deterministic synthetic events and run the ETL
	cd tools && DATABASE_URL="$(DATABASE_URL)" $(UV) run --frozen python seed_demo.py

backend: ## Serve the unauthenticated demo API on loopback only
	cd backend && DATABASE_URL="$(DATABASE_URL)" AUTH_REQUIRED=0 \
	  CORS_ORIGINS="http://127.0.0.1:$(WEB_PORT),http://localhost:$(WEB_PORT)" \
	  $(UV) run --frozen --all-extras flask --app telemetry:create_app run --host 127.0.0.1 --port $(API_PORT)

frontend: ## Serve the dashboard against the local API
	cd frontend && NEXT_PUBLIC_API_URL="$(ARGUS_API_URL)" \
	  NEXT_PUBLIC_HYPOTHESES_SOURCE=api npm run dev -- --hostname 127.0.0.1 --port $(WEB_PORT)

test: ## Run Python and frontend suites; database suites require db-up
	@set -e; for app in worker simulator processing authorizer backend agente tools; do \
	  (cd $$app && TEST_DATABASE_URL="$(TEST_DATABASE_URL)" $(UV) run --frozen --all-extras python -m pytest); \
	 done
	cd frontend && npm test

lint: ## Check Python style and frontend ESLint
	@set -e; for app in $(PYTHON_APPS); do (cd $$app && $(UV) run --frozen --all-extras ruff check .); done
	cd frontend && npm run lint

frontend-build: ## Type-check and export the static dashboard
	cd frontend && NEXT_PUBLIC_API_URL="$(ARGUS_API_URL)" \
	  NEXT_PUBLIC_HYPOTHESES_SOURCE=api npm run build

privacy-check: ## Check forbidden material and documentation links
	$(UV) run --project tools --frozen python tools/check_publication.py

check: lint test frontend-build privacy-check ## Run local release checks
