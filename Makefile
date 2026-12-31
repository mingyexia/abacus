.PHONY: test check-examples check-app dev release

test: check-examples
	swift test
	$(MAKE) check-app
	@echo "Passed reference examples, Swift tests and signed Dev and stable build checks."

check-examples:
	@jq -ersf tests/check-examples.jq tests/examples.json

check-app:
	bash scripts/bundle.sh debug build/Check/Debug
	bash scripts/bundle.sh release build/Check/Release
	@test "$$(plutil -extract CFBundleIdentifier raw 'build/Check/Debug/Abacus Dev.app/Contents/Info.plist')" = com.mingyexia.abacus.dev
	@test "$$(plutil -extract CFBundleIdentifier raw build/Check/Release/Abacus.app/Contents/Info.plist)" = com.mingyexia.abacus

dev:
	swift scripts/QuitDev.swift
	bash scripts/bundle.sh debug build/Debug
	open "$(CURDIR)/build/Debug/Abacus Dev.app"

release:
	bash scripts/bundle.sh release build/Release

.PHONY: test-ui test-visual verify

test-ui test-visual:
	bash scripts/bundle.sh ui build/Check/UI
	python3 -u tests/native.py $@

verify:
	@$(MAKE) test || { echo "FAILED make test. Skipped UI and visual checks."; exit 1; }
	@$(MAKE) test-ui || { echo "FAILED native interactions. Skipped visual checks."; exit 1; }
	@$(MAKE) test-visual || { echo "FAILED visual capture."; exit 1; }
	@echo "Automated verification passed. Inspect screenshots and diagnostics before handoff."
