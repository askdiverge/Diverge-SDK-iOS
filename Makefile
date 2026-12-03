.PHONY: help sync-version check-version ios-test ios-lint docs-docc install-hooks ci-local issue-tools-test issue-labels
help:
	@echo "Diverge SDK iOS — see README"
sync-version:
	./scripts/sync-version.sh
check-version:
	./scripts/check-version.sh
ios-test: check-version
	swift test
ios-lint:
	swiftlint lint --strict
docs-docc:
	./scripts/build-docs-site.sh
install-hooks:
	./scripts/install-git-hooks.sh
ci-local:
	./scripts/ci-local.sh
issue-tools-test:
	swift test --package-path Tools/IssueCheck
issue-labels:
	swift run --package-path Tools/IssueCheck issue-check labels
