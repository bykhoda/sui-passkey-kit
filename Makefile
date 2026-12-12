.PHONY: bootstrap lint lint-fix test test-thread-sanitizer coverage coverage-report docs vectors

DOCC_FLAGS ?=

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

docs:
	xcodebuild docbuild \
		-scheme SuiPasskeyKit \
		-destination "generic/platform=iOS" \
		-derivedDataPath .build/docbuild \
		OTHER_DOCC_FLAGS="$(DOCC_FLAGS)" \
		-quiet

vectors:
	cd Tools/VectorGenerator && npm ci && npm run generate
