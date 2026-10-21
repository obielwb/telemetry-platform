# Run the same developer commands from the repository root or apps/fullstack.
.DEFAULT_GOAL := help
.PHONY: help setup db-up db-stop migrate seed backend frontend test lint frontend-build privacy-check check
help setup db-up db-stop migrate seed backend frontend test lint frontend-build privacy-check check:
	$(MAKE) --no-print-directory -C apps/fullstack $@
