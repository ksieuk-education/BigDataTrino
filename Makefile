COMPOSE := docker compose
.DEFAULT_GOAL := help
.PHONY: help up run check down
help:
	@echo 'make run   — 5000+5000 исходных строк, Trino ETL и шесть витрин'
	@echo 'make check — независимая проверка источников, звезды и каждого поля витрин'
	@echo 'make down  — остановить с сохранением данных'
up:
	$(COMPOSE) up -d --wait postgres clickhouse trino
run: up
	$(COMPOSE) build runner
	$(COMPOSE) run --rm --entrypoint python3 runner /app/scripts/load.py
	$(COMPOSE) run --rm runner
check:
	$(COMPOSE) run --rm --entrypoint python3 runner /app/scripts/check.py
down:
	$(COMPOSE) down
