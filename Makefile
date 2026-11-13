PREFIX ?= $(HOME)/.local
BINDIR := $(PREFIX)/bin
RELEASE_BIN := .build/release/argus
FIXTURE_APP := .build/fixture/ArgusFixture.app
ARGUS := .build/debug/argus
E2E_OUT := artifacts/e2e
FIXTURE_OUTPUT := $(HOME)/Library/Caches/dev.namzug.argus.fixture/saved.txt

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

# $(1)=test name, $(2)=expected exit code, $(3)=error code that must appear in the report.
define expect_failure
	@$(ARGUS) run e2e/expected-failures/$(1).test.json --artifacts $(E2E_OUT)/$(1) --quiet > $(E2E_OUT)/$(1).json; \
	status=$$?; test $$status -eq $(2) || { echo "$(1): expected exit $(2), got $$status"; exit 1; }; \
	grep -q '"code" : "$(3)"' $(E2E_OUT)/$(1).json || { echo "$(1): report lacks $(3)"; exit 1; }; \
	echo "ok $(1): exit $(2), $(3)"
endef

e2e: build fixture ## Run the E2E suite against the fixture app (needs Accessibility + Screen Recording)
	rm -rf $(E2E_OUT) && mkdir -p $(E2E_OUT)
	$(ARGUS) validate e2e --quiet > /dev/null
	$(ARGUS) run e2e/tests --artifacts $(E2E_OUT)/pass --format text --quiet
	@grep -q '"recovered" : true' $(E2E_OUT)/pass/04-recover-known-notice/report.json || { echo "notice recovery not recorded"; exit 1; }
	@grep -q '"recovered" : true' $(E2E_OUT)/pass/05-refocus/report.json || { echo "refocus recovery not recorded"; exit 1; }
	@echo kept > "$(FIXTURE_OUTPUT)"
	$(ARGUS) prepare e2e/tests/07-reset-owned-output.test.json --dry-run --quiet > $(E2E_OUT)/dry-run.json
	@grep -q '"detail" : "dry run: would remove' $(E2E_OUT)/dry-run.json && test -f "$(FIXTURE_OUTPUT)" \
		|| { echo "prepare --dry-run removed or misreported $(FIXTURE_OUTPUT)"; exit 1; }
	@echo "ok prepare --dry-run kept $(FIXTURE_OUTPUT)"
	$(call expect_failure,missing-fixture,3,FILE_NOT_FOUND)
	$(call expect_failure,unknown-dialog,1,UNKNOWN_DIALOG)
	@test -f $(E2E_OUT)/unknown-dialog/failures/steps-001.annotated.png || { echo "unknown-dialog evidence missing"; exit 1; }
	$(call expect_failure,failing-assertion,1,CONDITION_NOT_MET)
	@echo "e2e: all checks passed"

clean: ## Remove build outputs and artifacts
	rm -rf .build artifacts
