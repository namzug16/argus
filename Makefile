PREFIX ?= $(HOME)/.local
BINDIR := $(PREFIX)/bin
RELEASE_BIN := .build/release/argus
FIXTURE_APP := .build/fixture/ArgusFixture.app

.PHONY: help build release install uninstall test fixture e2e clean

help: ## List targets
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

build: ## Debug build
	swift build

release: ## Optimized build
	swift build -c release --product argus

install: release ## Build and install argus into $(BINDIR) (override with PREFIX=...)
	install -d "$(BINDIR)"
	install -m 755 "$(RELEASE_BIN)" "$(BINDIR)/argus"
	@echo "installed $(BINDIR)/argus"

uninstall: ## Remove the installed binary
	rm -f "$(BINDIR)/argus"

test: ## Unit tests (no GUI or permissions needed)
	swift test

fixture: ## Build the SwiftUI fixture app bundle used by the E2E suite
	swift build --product ArgusFixture
	rm -rf "$(FIXTURE_APP)"
	mkdir -p "$(FIXTURE_APP)/Contents/MacOS"
	cp .build/debug/ArgusFixture "$(FIXTURE_APP)/Contents/MacOS/ArgusFixture"
	cp e2e/fixture/Info.plist "$(FIXTURE_APP)/Contents/Info.plist"
	codesign --force --sign - "$(FIXTURE_APP)"

e2e: build fixture ## Run the E2E suite against the fixture app (needs Accessibility + Screen Recording)
	./e2e/run.sh

clean: ## Remove build outputs and artifacts
	rm -rf .build artifacts
