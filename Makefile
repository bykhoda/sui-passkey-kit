.PHONY: bootstrap lint lint-fix test test-thread-sanitizer docs vectors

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

docs:
	xcodebuild docbuild -scheme SuiPasskeyKit -destination "generic/platform=iOS" -derivedDataPath .build/docbuild -quiet

vectors:
	cd Tools/VectorGenerator && npm ci && npm run generate
