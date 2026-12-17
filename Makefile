.PHONY: bootstrap lint lint-fix test test-thread-sanitizer coverage coverage-report devnet docs vectors

DOCC_FLAGS ?=
DEVNET_REPORT := .build/devnet-tests.xml
DEVNET_TESTING_REPORT := .build/devnet-tests-swift-testing.xml

bootstrap:
	git config core.hooksPath .githooks

lint:
	swiftlint lint --strict

lint-fix:
	swiftlint lint --fix
	swiftlint lint --strict

test:
	swift test --parallel

test-thread-sanitizer:
	swift test --sanitize=thread

coverage:
	swift test --parallel --enable-code-coverage
	@$(MAKE) --no-print-directory coverage-report

coverage-report:
	@set --; \
	for bundle in "$$(swift build --show-bin-path)"/*.xctest; do \
		set -- "$$@" -object "$$bundle/Contents/MacOS/$$(basename "$$bundle" .xctest)"; \
	done; \
	xcrun llvm-cov report "$$@" \
		-instr-profile "$$(dirname "$$(swift test --show-codecov-path)")/default.profdata" \
		-ignore-filename-regex "Tests/|\.build/"

devnet:
	SUI_DEVNET_TESTS=1 swift test --filter SuiPasskeyIntegrationTests --xunit-output $(DEVNET_REPORT)
	@test "$$(xmllint --xpath 'count(//testcase[skipped])' $(DEVNET_TESTING_REPORT))" = 0 \
		|| { echo "Some devnet tests were skipped" >&2; exit 1; }
	@test "$$(xmllint --xpath 'count(//testcase[contains(@classname, ".DevnetHybridAccountTests")])' $(DEVNET_TESTING_REPORT))" -gt 0 \
		|| { echo "The hybrid account devnet tests did not run" >&2; exit 1; }
	@test "$$(xmllint --xpath 'count(//testcase[contains(@classname, ".DevnetAccountUpgradeTests")])' $(DEVNET_TESTING_REPORT))" -gt 0 \
		|| { echo "The account upgrade devnet tests did not run" >&2; exit 1; }

docs:
	xcodebuild docbuild \
		-scheme SuiPasskeyKit \
		-destination "generic/platform=iOS" \
		-derivedDataPath .build/docbuild \
		OTHER_DOCC_FLAGS="$(DOCC_FLAGS)" \
		-quiet

vectors:
	cd Tools/VectorGenerator && npm ci && npm run generate
