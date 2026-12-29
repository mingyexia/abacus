.PHONY: test check-examples

test: check-examples

check-examples:
	@echo "Checking reference examples only. No app tests are wired up yet."
	@jq -ersf tests/check-examples.jq tests/examples.json
