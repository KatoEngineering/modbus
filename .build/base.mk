.SECONDEXPANSION:
include .build/tools.mk
all: build lint test sbom vuln

## base.mk
## This file defines the base targets for the build system and package wide linting, testing, SBOM generation, and vulnerability scanning.
ifndef BASE_MK
BASE_MK := 1

BUILD_TARGETS+=
LINT_TARGETS+=
TEST_TARGETS+=
SBOM_TARGETS+=
VULN_TARGETS+=

## Shared variables and directories
OUTPUT_DIR:=output
ALL_GO_FILES := $(shell find . -iname "*.go") ./go.mod ./go.sum

## Test output file definitions.
TEST_OUTPUT := $(OUTPUT_DIR)/test/results.txt
TEST_SUCCESS := $(OUTPUT_DIR)/test/success
TEST_JUNIT := $(OUTPUT_DIR)/test/results.xml
TEST_COVERAGE_TXT := $(OUTPUT_DIR)/test/coverage.txt
TEST_COVERAGE_HTML := $(OUTPUT_DIR)/test/coverage.html
TEST_TARGETS+=$(TEST_OUTPUT) $(TEST_JUNIT) $(TEST_COVERAGE_TXT) $(TEST_COVERAGE_HTML) $(TEST_SUCCESS)

$(TEST_OUTPUT) $(TEST_JUNIT) $(TEST_COVERAGE_TXT) $(TEST_SUCCESS)&: $(ALL_GO_FILES)
	@mkdir -p $(OUTPUT_DIR)/test
	bash -o pipefail -c 'CGO_ENABLED=1 gotestsum --format=testname --junitfile=$(TEST_JUNIT) -- -timeout 2m -race -v -coverprofile=$(TEST_COVERAGE_TXT) . 2>&1 | tee $(TEST_OUTPUT)' && touch $(TEST_SUCCESS)

$(TEST_COVERAGE_HTML): $(TEST_COVERAGE_TXT)
	go tool cover -html=$(TEST_COVERAGE_TXT) -o $(TEST_COVERAGE_HTML)

## Lint output file definitions.
LINT_OUTPUT := $(OUTPUT_DIR)/lint/results.txt
LINT_SUCCESS := $(OUTPUT_DIR)/lint/success
LINT_TARGETS+= $(LINT_OUTPUT) $(LINT_SUCCESS)

$(LINT_OUTPUT) $(LINT_SUCCESS)&: $(ALL_GO_FILES)
	mkdir -p $(OUTPUT_DIR)/lint
	bash -o pipefail -c 'golangci-lint run ./... -c ./golangci.yaml 2>&1 | tee $(LINT_OUTPUT)' && touch $(LINT_SUCCESS)

## Module wide SBOM.
SBOM_TARGETS+=$(OUTPUT_DIR)/sbom/module.cdx.json

$(OUTPUT_DIR)/sbom/module.cdx.json: go.mod $(SYFT)
	mkdir -p $(OUTPUT_DIR)/sbom
	SYFT_GOLANG_CAPTURE_SYMBOLS=all $(SYFT) -o cyclonedx-json=$@ $<

## Module wide vulnerability scanning.
VULN_TARGETS+=$(OUTPUT_DIR)/vuln/module.vuln

$(OUTPUT_DIR)/vuln/module.vuln: $(OUTPUT_DIR)/sbom/module.cdx.json $(GRYPE)
	mkdir -p $(OUTPUT_DIR)/vuln
	$(GRYPE) $< -o table --file $@

clean:
	rm -rf $(OUTPUT_DIR)

all: build lint test sbom vuln

.PHONY: all build lint test sbom vuln clean

build: $$(BUILD_TARGETS)

lint: $$(LINT_TARGETS)

test: $$(TEST_TARGETS)

sbom: $$(SBOM_TARGETS)

vuln: $$(VULN_TARGETS)

endif
