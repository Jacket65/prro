FLUTTER ?= flutter
DART ?= dart
DEVICE ?=
API ?=
TARGET_PLATFORM ?= android-arm64
SKIP_DEVICE_SECURITY ?= true

DEVICE_ARG = $(if $(strip $(DEVICE)),-d "$(DEVICE)",)
SECURITY_ARG = --dart-define=SKIP_DEVICE_SECURITY=$(SKIP_DEVICE_SECURITY)

.DEFAULT_GOAL := help
.PHONY: help devices deps gen analyze test run run-mock run-real check-api apk-mock apk-mock-release apk-real

help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"; printf "\nUsage:\n  make <target>\n\nTargets:\n"} /^[a-zA-Z_-]+:.*?##/ { printf "  %-18s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)
	@printf "\nVariables:\n  API=<url>           Backend API base URL (required for real backend targets)\n  DEVICE=<id>         Flutter device id from \`make devices\` (optional)\n  TARGET_PLATFORM     Android target platform (default: android-arm64)\n  SKIP_DEVICE_SECURITY  Skip device checks in debug builds (default: true)\n"
	@printf "\nExamples:\n  make devices\n  make run\n  make run SKIP_DEVICE_SECURITY=false\n  make run API=https://pos.coffeebeans.space/api/v1\n  make run-real API=https://pos.coffeebeans.space/api/v1 DEVICE=emulator-5554\n  make apk-real API=https://pos.coffeebeans.space/api/v1\n"

devices: ## List connected Flutter devices
	$(FLUTTER) devices

deps: ## Install Flutter dependencies
	$(FLUTTER) pub get

gen: ## Generate code with build_runner
	$(DART) run build_runner build --delete-conflicting-outputs

analyze: ## Run Flutter analyzer
	$(FLUTTER) analyze

test: ## Run tests
	$(FLUTTER) test

run: ## Run app with mock backend, or real backend when API=<url> is set
	@if [ -n "$(strip $(API))" ]; then \
		$(FLUTTER) run $(DEVICE_ARG) $(SECURITY_ARG) --dart-define=BACKEND_TYPE=real --dart-define=API_BASE_URL="$(API)"; \
	else \
		$(FLUTTER) run $(DEVICE_ARG) $(SECURITY_ARG) --dart-define=BACKEND_TYPE=mock; \
	fi

run-mock: ## Run app with mock backend
	$(FLUTTER) run $(DEVICE_ARG) $(SECURITY_ARG) --dart-define=BACKEND_TYPE=mock

run-real: check-api ## Run app with real backend (requires API=<url>)
	$(FLUTTER) run $(DEVICE_ARG) $(SECURITY_ARG) --dart-define=BACKEND_TYPE=real --dart-define=API_BASE_URL="$(API)"

check-api:
	@if [ -z "$(strip $(API))" ]; then \
		echo "Error: API is required. Pass API=<url>, for example: make run-real API=https://pos.coffeebeans.space/api/v1" >&2; \
		exit 1; \
	fi

apk-mock: ## Build debug mock APK
	$(FLUTTER) build apk --debug --target-platform=$(TARGET_PLATFORM) $(SECURITY_ARG) --dart-define=BACKEND_TYPE=mock

apk-mock-release: ## Build release mock APK (ALLOW_MOCK_RELEASE=true)
	$(FLUTTER) build apk --release --target-platform=$(TARGET_PLATFORM) --dart-define=BACKEND_TYPE=mock --dart-define=ALLOW_MOCK_RELEASE=true

apk-real: check-api ## Build release real-backend APK (requires API=<url>)
	$(FLUTTER) build apk --release --target-platform=$(TARGET_PLATFORM) --dart-define=BACKEND_TYPE=real --dart-define=API_BASE_URL="$(API)"
