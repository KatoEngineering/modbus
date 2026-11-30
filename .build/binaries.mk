.SECONDEXPANSION:

include .build/base.mk

APPLICATIONS:=$(patsubst cmd/%/main.go, %,$(wildcard cmd/*/main.go))
PLATFORMS:=linux-amd64 linux-arm windows-amd64.exe
BINARIES:=$(foreach p,$(PLATFORMS),$(patsubst %, $(OUTPUT_DIR)/bin/%.$(p), $(APPLICATIONS)))
LDFLAGS:=-ldflags "-X main.Version=$(VERSION) -X main.BuildNumber=$(BUILD_NUM) -X main.GitHash=$(GIT_HASH) -X main.BuildDate=$(DATE)"
go_deps = $(shell GOOS=linux GOARCH=amd64 go list -deps -f '{{if .Module}}{{if .Module.Main}}{{$$rel := slice .Dir (len .Module.Dir)}}{{range .GoFiles}}{{if $$rel}}{{slice $$rel 1}}/{{end}}{{.}} {{end}}{{end}}{{end}}' $(1))
BUILD_TARGETS+=$(BINARIES)

$(OUTPUT_DIR)/bin/%.linux-amd64: cmd/%/main.go $$(call go_deps,cmd/$$*/main.go) go.mod
	mkdir -p $(OUTPUT_DIR)/bin
	CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build $(LDFLAGS) -o $@ $<

$(OUTPUT_DIR)/bin/%.linux-arm: cmd/%/main.go $$(call go_deps,cmd/$$*/main.go) go.mod
	mkdir -p $(OUTPUT_DIR)/bin
	CGO_ENABLED=0 GOOS=linux GOARCH=arm go build $(LDFLAGS) -o $@ $<

$(OUTPUT_DIR)/bin/%.windows-amd64.exe: cmd/%/main.go $$(call go_deps,cmd/$$*/main.go) go.mod
	mkdir -p $(OUTPUT_DIR)/bin
	CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build $(LDFLAGS) -o $@ $<

## Binary SBOMs and vulnerability scanning.
SBOM_TARGETS+=$(foreach p,$(PLATFORMS),$(patsubst %, $(OUTPUT_DIR)/sbom/%.$(p).cdx.json, $(APPLICATIONS)))
VULN_TARGETS+=$(foreach p,$(PLATFORMS),$(patsubst %, $(OUTPUT_DIR)/vuln/%.$(p).vuln, $(APPLICATIONS)))

$(OUTPUT_DIR)/sbom/%.cdx.json: $(OUTPUT_DIR)/bin/% $(SYFT)
	mkdir -p $(OUTPUT_DIR)/sbom
	SYFT_GOLANG_CAPTURE_SYMBOLS=all $(SYFT) -o cyclonedx-json=$@ $<

$(OUTPUT_DIR)/vuln/%.vuln: $(OUTPUT_DIR)/sbom/%.cdx.json $(GRYPE)
	mkdir -p $(OUTPUT_DIR)/vuln
	$(GRYPE) $< -o table --file $@
