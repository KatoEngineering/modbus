ifndef TOOLS_MK
TOOLS_MK := 1

LOCAL_BIN ?= $(HOME)/.local/bin

SYFT_VERSION := 1.57.2
SYFT := $(LOCAL_BIN)/syft_$(SYFT_VERSION)
SYFT_URL := https://github.com/anchore/syft/releases/download/v$(SYFT_VERSION)/syft_$(SYFT_VERSION)_linux_amd64.tar.gz
SYFT_SUM := ad92bd3ec1b94a3df01d4d0aec199afa9c42b72e86da436ff5f837914d32706b

$(SYFT):
	mkdir -p $(LOCAL_BIN)
	curl -L -o /tmp/syft.tar.gz $(SYFT_URL)
	@echo "$(SYFT_SUM)  /tmp/syft.tar.gz" | sha256sum -c -
	@tar -xzf /tmp/syft.tar.gz -C /tmp syft
	@mv /tmp/syft $(SYFT)
	@rm /tmp/syft.tar.gz

GRYPE_VERSION := 0.122.1
GRYPE := $(LOCAL_BIN)/grype_$(GRYPE_VERSION)
GRYPE_URL := https://github.com/anchore/grype/releases/download/v$(GRYPE_VERSION)/grype_$(GRYPE_VERSION)_linux_amd64.tar.gz
GRYPE_SUM := f1ba7e2917ee1395618de20a98da0aa7c0fb1788927797651047c50502a37538

$(GRYPE):
	mkdir -p $(LOCAL_BIN)
	curl -L -o /tmp/grype.tar.gz $(GRYPE_URL)
	@echo "$(GRYPE_SUM)  /tmp/grype.tar.gz" | sha256sum -c -
	@tar -xzf /tmp/grype.tar.gz -C /tmp grype
	@mv /tmp/grype $(GRYPE)
	@rm /tmp/grype.tar.gz

endif
