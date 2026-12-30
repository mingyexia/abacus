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
