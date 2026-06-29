SHELL=/bin/bash
BRANCH=27.08beta
ARCH?=$(shell uname -m | sed "s/^i.86$$/i686/")
BOOTSTRAP_ARCH?=$(shell uname -m | sed "s/^i.86$$/i686/")
ifeq ($(ARCH),i686)
FLATPAK_ARCH=i386
QEMU_ARCH=i386
else ifeq ($(ARCH),ppc64le)
FLATPAK_ARCH=ppc64le
QEMU_ARCH=ppc64
else
FLATPAK_ARCH=$(ARCH)
QEMU_ARCH=$(ARCH)
endif
REPO=repo
CHECKOUT_ROOT=runtimes
VM_CHECKOUT_ROOT=checkout/$(ARCH)
VM_ARTIFACT_FILESYSTEM?=vm/minimal/virt.bst
VM_ARTIFACT_BOOT?=vm/boot/virt.bst
VM_ARTIFACT_IMAGE?=vm/minimal/efi.bst
VM_MACHINE_ID?=
RUNTIME_VERSION?=master
QEMU_GRAPHICS?=-nographic

FLATPAK_SUBJECT := $(shell git rev-parse HEAD)
LAST_VERSION := $(shell awk '/^Version:/ {print $$2; exit}' NEWS.yml)

MINIMAL_VM?=locale
ARCH_OPTS=-o bootstrap_build_arch $(BOOTSTRAP_ARCH) -o target_arch $(ARCH) -o minimal_vm "${MINIMAL_VM}"
TARBALLS=            \
	sdk          \
	platform
TAR_ELEMENTS=$(addprefix tarballs/,$(addsuffix .bst,$(TARBALLS)))
TAR_CHECKOUT_ROOT=tarballs

ifeq ($(ARCH),arm)
ABI=gnueabi
else
ABI=gnu
endif

BST=bst $(ARCH_OPTS)
BST_SBOM?=buildstream-sbom
QEMU=qemu-system-$(QEMU_ARCH)

dev:
	@if command -v prek >/dev/null 2>&1; then \
		hook_tool=prek; \
	elif command -v pre-commit >/dev/null 2>&1; then \
		hook_tool=pre-commit; \
	else \
		echo "Install prek or pre-commit, then run 'make dev' again."; \
		echo "  python3 -m pip install prek"; \
		echo "  prek: https://prek.j178.dev/"; \
		echo "  python3 -m pip install pre-commit"; \
		echo "  pre-commit: https://pre-commit.com/"; \
		exit 1; \
	fi; \
	if ! command -v ruff >/dev/null 2>&1; then \
		echo "Install ruff, then run 'make dev' again."; \
		exit 1; \
	fi; \
	if ! command -v bash >/dev/null 2>&1; then \
		echo "Install bash, then run 'make dev' again."; \
		exit 1; \
	fi; \
	if ! python3 -c "import ruamel.yaml" >/dev/null 2>&1; then \
		echo "Install ruamel.yaml, then run 'make dev' again."; \
		echo "  python3 -m pip install ruamel.yaml"; \
		echo "  ruamel.yaml: https://pypi.org/project/ruamel.yaml/"; \
		exit 1; \
	fi; \
	if ! command -v bst >/dev/null 2>&1; then \
		echo "Install BuildStream, then run 'make dev' again."; \
		echo "  python3 -m pip install BuildStream"; \
		echo "  BuildStream: https://buildstream.build/install.html"; \
		exit 1; \
	fi; \
	if ! command -v reuse >/dev/null 2>&1; then \
		echo "Install reuse, then run 'make dev' again."; \
		echo "  python3 -m pip install reuse"; \
		echo "  REUSE: https://reuse.software/"; \
		exit 1; \
	fi; \
	$$hook_tool install

all: build

build:
	$(BST) build tests/check-platform.bst \
	             tests/check-sdk.bst \
	             components.bst \
	             flatpak-release-repo.bst \
	             public-stacks/buildsystems.bst \
	             oci/layers/{minimal,debug,platform,sdk,flatpak}.bst


build-tar:
	$(BST) build $(TAR_ELEMENTS)


bootstrap:
	$(BST) build bootstrap/bootstrap.bst

build-repo:
	$(BST) build flatpak-release-repo.bst

# Export means extracting from CAS. If content is not in CAS (local or remote), you need to build separately
export: clean-runtime
	mkdir -p $(CHECKOUT_ROOT)
	$(BST) artifact checkout flatpak-release-repo.bst --directory $(CHECKOUT_ROOT)/flatpak-release-repo.bst

	test -e $(REPO) || ostree init --repo=$(REPO) --mode=archive

	flatpak build-commit-from --src-repo=$(CHECKOUT_ROOT)/flatpak-release-repo.bst --subject $(FLATPAK_SUBJECT) --disable-fsync $(REPO)

	rm -rf $(CHECKOUT_ROOT)

$(REPO): export

export-tar: build-tar
	rm -rf $(TAR_CHECKOUT_ROOT)
	mkdir -p $(TAR_CHECKOUT_ROOT)
	set -e; for tarball in $(TARBALLS); do \
		dir="$(ARCH)-$${tarball}"; \
		mkdir -p "$(TAR_CHECKOUT_ROOT)/$${dir}"; \
		$(BST) artifact checkout "tarballs/$${tarball}.bst" --tar - | xz -T0 > "$(TAR_CHECKOUT_ROOT)/$${dir}/freedesktop-$${tarball}-$(ARCH).tar.xz"; \
	done

clean-vm: copy-artifacts
	rm -rf $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_FILESYSTEM)
	rm -rf $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_BOOT)
	rm -rf $(OVMF_VARS)

OVMF_VARS=$(VM_CHECKOUT_ROOT)/efi_vars.fd
ifeq ($(ARCH),aarch64)
OVMF_VARS_TEMPLATE=$(VM_CHECKOUT_ROOT)/ovmf/usr/share/ovmf/QEMU_VARS.fd
OVMF_CODE=$(VM_CHECKOUT_ROOT)/ovmf/usr/share/ovmf/QEMU_EFI.fd
else
OVMF_VARS_TEMPLATE=$(VM_CHECKOUT_ROOT)/ovmf/usr/share/ovmf/OVMF_VARS.fd
OVMF_CODE=$(VM_CHECKOUT_ROOT)/ovmf/usr/share/ovmf/OVMF_CODE.fd
endif

$(OVMF_VARS_TEMPLATE) $(OVMF_CODE):
	$(BST) build components/_private/ovmf.bst
	$(BST) artifact checkout components/_private/ovmf.bst --directory $(VM_CHECKOUT_ROOT)/ovmf

$(OVMF_VARS): $(OVMF_VARS_TEMPLATE)
	cp "$<" "$@"

$(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_FILESYSTEM)/usr/lib/os-release:
	$(BST) artifact checkout $(VM_ARTIFACT_FILESYSTEM) --directory $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_FILESYSTEM)

$(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_BOOT)/vmlinuz:
	$(BST) artifact checkout $(VM_ARTIFACT_BOOT) --directory $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_BOOT)

build-vm:
	$(BST) build $(VM_ARTIFACT_FILESYSTEM) $(VM_ARTIFACT_BOOT)

QEMU_COMMON_ARGS=										\
	-m 2G											\
	-smp 4											\
	-object rng-random,id=rng0,filename=/dev/urandom -device virtio-rng-pci,rng=rng0	\
	$(QEMU_GRAPHICS)

ifdef VM_MACHINE_ID
QEMU_COMMON_ARGS += 								\
	-uuid $(VM_MACHINE_ID)
endif

QEMU_VIRTFS_ARGS=													\
	-kernel $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_BOOT)/vmlinuz								\
	-initrd $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_BOOT)/initramfs.gz							\
	-virtfs local,id=virtfs,path=$(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_FILESYSTEM),security_model=none,mount_tag=virtfs

QEMU_EFI_ARGS=									\
	-drive if=pflash,format=raw,unit=0,file=$(OVMF_CODE),readonly=on	\
	-drive if=pflash,format=raw,unit=1,file=$(OVMF_VARS)

QEMU_NET_ARGS=							\
	-netdev user,id=net1 -device virtio-net,netdev=net1

QEMU_TPM_ARGS =									\
	-chardev socket,id=chrtpm,path=$(abspath $(VM_CHECKOUT_ROOT)/tpm/sock)	\
	-tpmdev emulator,id=tpm0,chardev=chrtpm					\
	-device tpm-tis,tpmdev=tpm0

ifeq ($(ARCH),x86_64)
run-vm: $(OVMF_CODE) $(OVMF_VARS)

QEMU_COMMON_ARGS+=				\
	-M q35,accel=kvm
QEMU_VIRTFS_ARGS+=												\
	-append 'root=virtfs rw rootfstype=9p rootflags=trans=virtio,version=9p2000.L,cache=mmap console=ttyS0'	\
	$(QEMU_EFI_ARGS)
else ifeq ($(ARCH),aarch64)
run-vm: $(OVMF_CODE) $(OVMF_VARS)

QEMU_COMMON_ARGS+=				\
	-machine type=virt,accel=kvm		\
	-cpu max
QEMU_VIRTFS_ARGS+=																\
	-append 'root=virtfs rw rootfstype=9p rootflags=trans=virtio,version=9p2000.L,cache=mmap init=/usr/lib/systemd/systemd console=ttyAMA0'	\
	$(QEMU_EFI_ARGS)
else ifeq ($(ARCH),ppc64le)
QEMU_COMMON_ARGS+=				\
	-machine pseries
QEMU_VIRTFS_ARGS+=																\
	-append 'root=virtfs rw rootfstype=9p rootflags=trans=virtio,version=9p2000.L,cache=mmap init=/usr/lib/systemd/systemd console=ttyS0'
endif

run-vm: build-vm $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_BOOT)/vmlinuz $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_FILESYSTEM)/usr/lib/os-release
	unshare --map-root-user $(QEMU) $(QEMU_COMMON_ARGS) $(QEMU_VIRTFS_ARGS)

check-abi:
	$(BST) build tests/check-abi-mesa.bst \
				 tests/check-abi-extra.bst \
				 tests/check-abi.bst; \
	exit_code="$$?"; \
	if [ "$${CI}" = "true" ]; then \
		mv $${XDG_CACHE_HOME}/buildstream/build/tests-check-abi-*/root/libabigail-tars .; \
	fi; \
	exit $${exit_code}

check-debuginfo:
	$(BST) build tests/check-debuginfo.bst

check-dev-files:
	$(BST) build tests/check-dev-files.bst

check-rpath:
	$(BST) build tests/check-rpath.bst

check-static-libraries:
	$(BST) build tests/check-static-libraries.bst

generate-cve-report: $(if $(filter 1,$(REUSE_MANIFESTS)),,manifest)
	$(BST) build utils/generate-cve-report.bst

	[ -d "nvd-cve-database" ] || ( \
		git clone -n --depth=1 --filter=tree:0 https://gitlab.com/freedesktop-sdk/nvd-cve-database.git && \
		cd nvd-cve-database && git sparse-checkout set nvd-cve-database && \
		git checkout && \
		rm -rf ".git" \
	)

	mkdir -p cve/cve-reports

	$(foreach name,sdk platform components, \
		cp -vf $(name)-manifest/usr/manifest.json cve/$(name)-manifest.json;)

	cp -r nvd-cve-database/nvd-cve-database/*.json.gz cve/

	$(BST) shell utils/generate-cve-report.bst \
		--mount ./cve/ /buildstream-build \
		-- sh -c '\
			generate_cve_report --db-path /buildstream-build --feed-version 2.0 /buildstream-build/sdk-manifest.json /buildstream-build/cve-reports/sdk.md.html && \
			generate_cve_report --db-path /buildstream-build --feed-version 2.0 /buildstream-build/platform-manifest.json /buildstream-build/cve-reports/platform.md.html && \
			generate_cve_report --db-path /buildstream-build --feed-version 2.0 /buildstream-build/components-manifest.json /buildstream-build/cve-reports/components.md.html \
		'

	rm -rvf cve-reports
	mv -v cve/cve-reports .
	rm -rf cve

ifneq ($(REUSE_MANIFESTS),1)
	rm -rf sdk-manifest platform-manifest components-manifest
endif

ifneq ($(REUSE_CVE_DB),1)
	rm -rf nvd-cve-database
endif

# Generate SPDX-SBOM reports using buildstream-sbom
SPDX_SBOM_DIR := sbom-reports
SPDX_SBOM_COMMON_ARGS := \
    --spdx-creator "Organization: freedesktop-sdk (freedesktop-sdk@lists.freedesktop.org)" \
    --deps all
SPDX_SBOM_WITH_VULN_ARGS := \
		--with-known-vulnerabilities "osv-scanner" \
		--spdx-comment "Components vulnerability information isn't guaranteed to be complete nor correct and must only be considered advisory."
ifneq ($(origin SPDX_SBOM_WITH_LICENSE), undefined)
	SPDX_SBOM_WITH_LICENSE_ARGS := \
		--with-licenses \
		--spdx-comment "Components licensing information isn't guaranteed to be complete nor correct and must only be considered advisory."
endif
# osv-scanner runs on the build host, and Go PIE binaries crash on ppc64x:
# https://github.com/golang/go/issues/82324
ifneq ($(filter ppc64 ppc64le,$(ARCH) $(BOOTSTRAP_ARCH)),)
	SPDX_SBOM_WITH_VULN := false
endif
ifeq ($(SPDX_SBOM_WITH_VULN), false)
	SPDX_SBOM_WITH_VULN_ARGS :=
endif
UUID-sdk := $(shell uuidgen)
UUID-platform := $(shell uuidgen)
UUID-components := $(shell uuidgen)

${SPDX_SBOM_DIR}:
	rm -rf "$@"
	mkdir -p "$@"

${SPDX_SBOM_DIR}/%.spdx.json: ${SPDX_SBOM_DIR}
	@echo -e "\nCreating $@ report"
	BST=bst $(BST_SBOM) $(SPDX_SBOM_COMMON_ARGS) \
		$(SPDX_SBOM_WITH_LICENSE_ARGS) \
		$(SPDX_SBOM_WITH_VULN_ARGS) \
		--spdx-name freedesktop-sdk-${ARCH}-$* \
		--spdx-namespace https://freedesktop-sdk.io/freedesktop_sdk/spdxdocs/$*.spdx.json-${UUID-$*} \
		--output "$@" $*.bst

generate-spdx-sbom-reports: \
    ${SPDX_SBOM_DIR}/platform.spdx.json \
    ${SPDX_SBOM_DIR}/sdk.spdx.json \
    ${SPDX_SBOM_DIR}/components.spdx.json

build-sbom-artifacts:
	$(BST) build --deps all platform.bst
	$(BST) build --deps all sdk.bst
	$(BST) build --deps all components.bst

manifest: collect-manifest spdx-manifest

generate-spdx-vuln-reports: generate-spdx-sbom-reports
ifeq ($(SPDX_SBOM_WITH_VULN), false)
	@echo "Vulnerability scanning is disabled, skipping CVE report generation"
else
	utils/spdx-vuln-report.py ${SPDX_SBOM_DIR}/platform.spdx.json 	-o ${SPDX_SBOM_DIR}/platform-vulns.md.html
	utils/spdx-vuln-report.py ${SPDX_SBOM_DIR}/sdk.spdx.json 		-o ${SPDX_SBOM_DIR}/sdk-vulns.md.html
	utils/spdx-vuln-report.py ${SPDX_SBOM_DIR}/components.spdx.json 	-o ${SPDX_SBOM_DIR}/components-vulns.md.html
endif

generate-all-spdx: generate-spdx-vuln-reports spdx-manifest markdown-manifest-spdx sbomber-manifest-spdx

collect-manifest:
	rm -rf sdk-manifest/
	rm -rf platform-manifest/
	rm -rf components-manifest/

	$(BST) build manifests/platform-manifest.bst manifests/sdk-manifest.bst manifests/components-manifest.bst

	$(BST) artifact checkout manifests/platform-manifest.bst --directory platform-manifest/
	$(BST) artifact checkout manifests/sdk-manifest.bst --directory sdk-manifest/
	$(BST) artifact checkout manifests/components-manifest.bst --directory components-manifest/

spdx-manifest: generate-spdx-sbom-reports
	utils/spdx-manifest.py sbom-reports/platform.spdx.json   -o platform-manifest/usr/manifest.spdx.json
	utils/spdx-manifest.py sbom-reports/sdk.spdx.json        -o sdk-manifest/usr/manifest.spdx.json
	utils/spdx-manifest.py sbom-reports/components.spdx.json -o components-manifest/usr/manifest.spdx.json

markdown-manifest: manifest
	python3 utils/jsontomd.py platform-manifest/usr/manifest.json
	python3 utils/jsontomd.py sdk-manifest/usr/manifest.json

markdown-manifest-spdx: generate-spdx-sbom-reports
	utils/spdxtomd.py ${SPDX_SBOM_DIR}/platform.spdx.json
	utils/spdxtomd.py ${SPDX_SBOM_DIR}/sdk.spdx.json
	utils/spdxtomd.py ${SPDX_SBOM_DIR}/components.spdx.json

sbomber-manifest-spdx: generate-spdx-sbom-reports
	python3 -m sbomber ${SPDX_SBOM_DIR}/platform.spdx.json --no-radar --scope --scope-depth 2 --output ${SPDX_SBOM_DIR}/platform
	python3 -m sbomber ${SPDX_SBOM_DIR}/sdk.spdx.json --no-radar --scope --scope-depth 2 --output ${SPDX_SBOM_DIR}/sdk
	python3 -m sbomber ${SPDX_SBOM_DIR}/components.spdx.json --no-radar --scope --scope-depth 2 --output ${SPDX_SBOM_DIR}/component

url-manifest:
	python3 utils/url_manifest.py release-url-manifest/url-manifest-no-mirrors.json \
	  flatpak-release-repo.bst components.bst \
	  components/_private/rust-stage1-x86_64.bst components/_private/rust-stage1-i686.bst components/_private/rust-stage1-aarch64.bst \
	  components/_private/rust-stage1-powerpc64le.bst \
	  oci/layers/flatpak.bst oci/layers/debug.bst oci/layers/platform.bst oci/layers/sdk.bst

test-apps: export XDG_DATA_HOME=$(CURDIR)/runtime
test-apps: $(REPO)
	echo $(XDG_DATA_HOME)
	mkdir -p runtime
	flatpak remote-add --if-not-exists --user --no-gpg-verify fdo-sdk-test-repo $(REPO)
	flatpak install -y --arch=$(FLATPAK_ARCH) --user fdo-sdk-test-repo org.freedesktop.{Platform,Sdk}//$(BRANCH)
	flatpak list

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean app tests/org.flatpak.Hello.json
	flatpak-builder --arch=$(FLATPAK_ARCH) --run app tests/org.flatpak.Hello.json hello

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean app tests/org.gnu.Hello.json
	flatpak-builder --arch=$(FLATPAK_ARCH) --run app tests/org.gnu.Hello.json hello

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --user --install app tests/org.flatpak.GstreamerPlugins.json
	flatpak --arch=$(FLATPAK_ARCH) run org.flatpak.GstreamerPlugins

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean app tests/org.flatpak.Readline.json

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --user --install app tests/io.freedesktop_sdk.SimpleProject.json
	flatpak --arch=$(FLATPAK_ARCH) run io.freedesktop_sdk.SimpleProject

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --user --install app tests/io.freedesktop_sdk.ComplexMaths.json
	flatpak --arch=$(FLATPAK_ARCH) run io.freedesktop_sdk.ComplexMaths

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --user --install app tests/io.freedesktop_sdk.perl_module.json
	flatpak --arch=$(FLATPAK_ARCH) run io.freedesktop_sdk.perl_module

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --user --install app tests/io.freedesktop_sdk.test_mktime.json
	flatpak --arch=$(FLATPAK_ARCH) run io.freedesktop_sdk.test_mktime

test-codecs: export XDG_DATA_HOME=$(CURDIR)/runtime
test-codecs: $(REPO)
	flatpak remote-add --if-not-exists --user --no-gpg-verify fdo-sdk-test-repo $(REPO)
	flatpak install -y --arch=$(FLATPAK_ARCH) --user fdo-sdk-test-repo org.freedesktop.{Platform,Sdk}//$(BRANCH)

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --repo=$(REPO) app tests/test.codecs.codecs-extra.json

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --repo=$(REPO) app tests/test.libheif_plugins.codecs-extra.json

	# Expect full codecs
	flatpak install -y --arch=$(FLATPAK_ARCH) --user fdo-sdk-test-repo test.codecs.codecs-extra
	flatpak install -y --arch=$(FLATPAK_ARCH) --user fdo-sdk-test-repo test.libheif_plugins.codecs-extra

	flatpak run test.libheif_plugins.codecs-extra

	# Expect full codecs
	flatpak run test.codecs.codecs-extra

	# Expect free codecs
	flatpak uninstall --no-related --force-remove -y --noninteractive org.freedesktop.Platform.codecs-extra
	flatpak run test.codecs.codecs-extra

	flatpak uninstall -y --all

test-runtime-inheritance: export XDG_DATA_HOME=$(CURDIR)/runtime
test-runtime-inheritance: $(REPO)
	flatpak remote-add --if-not-exists --user --no-gpg-verify fdo-sdk-test-repo $(REPO)
	flatpak install -y --arch=$(FLATPAK_ARCH) --user fdo-sdk-test-repo org.freedesktop.{Platform,Sdk{,.Debug,.Docs,.Locale}}//$(BRANCH)
	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean app tests/org.flatpak.ExampleRuntime.json

test-ldd: export XDG_DATA_HOME=$(CURDIR)/runtime
test-ldd: $(REPO)
	flatpak remote-add --if-not-exists --user --no-gpg-verify fdo-sdk-test-repo $(REPO)
	flatpak install -y --arch=$(FLATPAK_ARCH) --user fdo-sdk-test-repo org.freedesktop.{Platform,Sdk}//$(BRANCH)

	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --user --install app tests/test.ldd.check.json
	flatpak-builder --arch=$(FLATPAK_ARCH) --force-clean --user --install app tests/test.library.tracker.json

	flatpak --arch=$(FLATPAK_ARCH) run --devel test.ldd.check
	flatpak --arch=$(FLATPAK_ARCH) run test.ldd.check

	flatpak --arch=$(FLATPAK_ARCH) run --filesystem=$(CURDIR) --devel test.library.tracker --list
	flatpak --arch=$(FLATPAK_ARCH) run --filesystem=$(CURDIR) test.library.tracker --check --ignore tests/sdk_only_libs.json

	flatpak uninstall -y --all

clean-repo:
	rm -rf $(REPO)

clean-runtime:
	rm -rf $(CHECKOUT_ROOT)

clean-test:
	rm -rf app/
	rm -rf .flatpak-builder/
	rm -rf runtime/

clean-oci:
	rm -f minimal-oci.tar debug-oci.tar flatpak-oci.tar platform-oci.tar sdk-oci.tar toolbox-oci.tar

clean-boot-keys:
	find files/boot-keys -maxdepth 2 ! -path "files/boot-keys/modules/.keep" ! -path "files/boot-keys/modules" ! -path "files/boot-keys" -exec rm -rvf {} +

clean-cve:
	rm -rf cve-reports cve platform-manifest sdk-manifest

clean: clean-repo clean-runtime clean-test clean-vm clean-efi-vm clean-oci clean-boot-keys

export-oci:
	$(BST) build oci/platform-oci.bst \
	             oci/sdk-oci.bst \
	             oci/debug-oci.bst \
	             oci/flatpak-oci.bst \
	             oci/toolbox-oci.bst \
	             oci/bootc-oci.bst
	set -e; \
	for name in platform sdk debug flatpak toolbox; do \
	  $(BST) artifact checkout "oci/$${name}-oci.bst" --tar "$${name}-oci.tar"; \
	done

test-oci:
	$(BST) build oci/flatpak-oci.bst; \
	$(BST) artifact checkout "oci/flatpak-oci.bst" --tar "flatpak-oci.tar"; \
	set -e; \
	if podman --version >/dev/null 2>&1; then \
		IMAGE=$$(podman load -i flatpak-oci.tar | grep -E "^Loaded image:" | cut -d' ' -f3); \
		# Workaround for https://github.com/containers/podman/issues/24737 \
		if [ -n "$$CI" ]; then \
			podman run --rm --cgroups=disabled $$IMAGE sh --version; \
		else \
			podman run --rm $$IMAGE sh --version; \
		fi; \
	fi

IMAGE_NAME := fdsdk
IMAGE_TAG := latest
OCI_DIR := oci/bootc-oci

build-bootc:
	rm -rf $(OCI_DIR)
	$(BST) build oci/bootc-oci.bst
	$(BST) artifact checkout oci/bootc-oci.bst

# Needs an intermediate image for now
# https://github.com/bootc-dev/bootc/issues/1703
# The Containerfile has no RUN step: buildah overlay-mounts the build context
# for RUN, which fails on the CI runners. Lint runs in a plain container.
package-bootc: build-bootc
	@set -eu; \
	image_id=$$(podman pull -q oci:$(OCI_DIR)); \
	context=$$(mktemp -d); \
	trap 'rm -rf "$$context"' EXIT; \
	printf 'FROM %s\n' "$$image_id" > "$$context/Containerfile"; \
	podman build --squash-all -t $(IMAGE_NAME):$(IMAGE_TAG) "$$context"
	podman run --rm $(IMAGE_NAME):$(IMAGE_TAG) bootc container lint || true

BOOTC_DISK := bootable.raw
BOOTC_OVMF_VARS := $(VM_CHECKOUT_ROOT)/bootc_efi_vars.fd
ifeq ($(ARCH),aarch64)
BOOTC_CONSOLE := ttyAMA0
else
BOOTC_CONSOLE := ttyS0
endif

install-bootc: package-bootc
	rm -f $(BOOTC_DISK)
	fallocate -l 30G $(BOOTC_DISK)

	podman run --rm --privileged \
		--pid=host \
		--ipc=host \
		--security-opt label=type:unconfined_t \
		-v /dev:/dev \
		-v /var/lib/containers:/var/lib/containers \
		-v "$$PWD:/output" \
		$(IMAGE_NAME):$(IMAGE_TAG) \
		bootc install to-disk \
			--source-imgref containers-storage:localhost/$(IMAGE_NAME):$(IMAGE_TAG) \
			--generic-image \
			--via-loopback /output/$(BOOTC_DISK) \
			--filesystem "ext4" \
			--wipe \
			--composefs-backend \
			--bootloader systemd \
			--karg systemd.firstboot=no \
			--karg console=$(BOOTC_CONSOLE)

run-bootc: $(OVMF_CODE) $(OVMF_VARS_TEMPLATE)
	cp "$(OVMF_VARS_TEMPLATE)" "$(BOOTC_OVMF_VARS)"
	@[ -w /dev/kvm ] || echo "warning: /dev/kvm not available, falling back to TCG (slow)" >&2
	$(QEMU)							\
	    $(subst accel=kvm,accel=kvm:tcg,$(QEMU_COMMON_ARGS))	\
	    -drive if=pflash,format=raw,unit=0,file=$(OVMF_CODE),readonly=on	\
	    -drive if=pflash,format=raw,unit=1,file=$(BOOTC_OVMF_VARS)	\
	    $(QEMU_NET_ARGS)					\
	    -drive file=$(BOOTC_DISK),format=raw,if=virtio

test-bootc: install-bootc
	utils/test_minimal_system.py command "$(MAKE) run-bootc"

define OSTREE_GPG_CONFIG
Key-Type: DSA
Key-Length: 1024
Subkey-Type: ELG-E
Subkey-Length: 1024
Name-Real: OSTree Freedesktop SDK TEST
Expire-Date: 0
%no-protection
%commit
%echo finished
endef

export OSTREE_GPG_CONFIG
ostree-gpg:
	rm -rf ostree-gpg.tmp
	mkdir ostree-gpg.tmp
	chmod 0700 ostree-gpg.tmp
	echo "$${OSTREE_GPG_CONFIG}" >ostree-gpg.tmp/key-config
	gpg --batch --homedir=ostree-gpg.tmp --generate-key ostree-gpg.tmp/key-config
	gpg --homedir=ostree-gpg.tmp -k --with-colons | sed '/^fpr:/q;d' | cut -d: -f10 >ostree-gpg.tmp/default-id
	mv ostree-gpg.tmp ostree-gpg

files/vm/ostree-config/fdsdk.gpg: ostree-gpg
	gpg --homedir=ostree-gpg --export --armor >"$@"

LOCAL_ADDRESS=$(shell ip route get 1.1.1.1 | cut -d" " -f7)
OSTREE_BRANCH=freedesktop-sdk/minimal/$(BRANCH)/$(ARCH)

$(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_IMAGE)/disk.img:
	$(BST) artifact checkout $(VM_ARTIFACT_IMAGE) --directory $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_IMAGE)

copy-artifacts:
	rm -rf $(VM_CHECKOUT_ROOT)/*sizes*.tsv
	if [ -d "$(VM_CHECKOUT_ROOT)" ]; then \
	    echo "Saving file size report artifacts"; \
	    find $(VM_CHECKOUT_ROOT) -type f -iname "*sizes*.tsv" -exec echo "File size report {}" ';'  -exec cp {} $(VM_CHECKOUT_ROOT)/ ';' ; \
	    find $(VM_CHECKOUT_ROOT) -mindepth 2 -type f -iname "*sizes*.tsv" -delete ; \
	else \
	    echo "$(VM_CHECKOUT_ROOT) not found"; \
	fi;

clean-efi-vm: copy-artifacts
	rm -rf $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_IMAGE)
	rm -rf $(OVMF_VARS)

build-efi-vm:
	$(BST) build $(VM_ARTIFACT_IMAGE)

run-efi-vm: build-efi-vm $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_IMAGE)/disk.img $(OVMF_VARS) $(OVMF_CODE)
	du -BM $(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_IMAGE)/disk.img
	$(QEMU)							\
	    $(QEMU_COMMON_ARGS)					\
	    $(QEMU_EFI_ARGS)					\
	    -drive file=$(VM_CHECKOUT_ROOT)/$(VM_ARTIFACT_IMAGE)/disk.img,format=raw,media=disk

ostree-config.yml:
	echo 'ostree-remote-url: "http://$(LOCAL_ADDRESS):8000/"' >"$@.tmp"
	echo 'ostree-branch: "$(OSTREE_BRANCH)"' >>"$@.tmp"
	mv "$@.tmp" "$@"

update-ostree: ostree-gpg ostree-config.yml files/vm/ostree-config/fdsdk.gpg
	env BST="$(BST)" utils/update-repo.sh		\
	  --gpg-homedir=ostree-gpg			\
	  --gpg-sign=$$(cat ostree-gpg/default-id)	\
	  --collection-id=org.freedesktop.Sdk		\
	  ostree-repo vm/minimal-ostree/repo.bst	\
	  $(OSTREE_BRANCH)

ostree-repo:
	$(MAKE) update-ostree

ostree-serve: ostree-repo
	utils/run-local-repo.sh

build-ostree-vm: files/vm/ostree-config/fdsdk.gpg ostree-config.yml
	$(BST) build vm/minimal-ostree/image.bst

$(VM_CHECKOUT_ROOT)/ostree-vm/disk.img: files/vm/ostree-config/fdsdk.gpg ostree-config.yml
	$(BST) build vm/minimal-ostree/image.bst
	$(BST) artifact checkout vm/minimal-ostree/image.bst --directory $(dir $@)

run-ostree-vm: $(VM_CHECKOUT_ROOT)/ostree-vm/disk.img  $(OVMF_VARS) $(OVMF_CODE)
	du -BM $(VM_CHECKOUT_ROOT)/ostree-vm/disk.img
	$(QEMU)							\
	    $(QEMU_COMMON_ARGS)					\
	    $(QEMU_EFI_ARGS)					\
	    $(QEMU_NET_ARGS)					\
	    -drive file=$<,format=raw,media=disk

clean-ostree-vm:
	rm -rf $(VM_CHECKOUT_ROOT)/ostree-vm
	rm -rf $(OVMF_VARS)

KEY_TYPES=PK KEK DB VENDOR linux-module-cert
ALL_CERTS=$(foreach KEY,$(KEY_TYPES),files/boot-keys/$(KEY).crt)
ALL_KEYS=$(foreach KEY,$(KEY_TYPES),files/boot-keys/$(KEY).key)
BOOT_KEYS=$(ALL_KEYS) $(ALL_CERTS) files/boot-keys/extra-db/.keep files/boot-keys/extra-kek/.keep files/boot-keys/modules/linux-module-cert.crt
TEST_BOOT_KEYS=$(wildcard files/boot-keys-test/*.crt files/boot-keys-test/*.key) \
	$(wildcard files/boot-keys-test/extra-db/*.crt files/boot-keys-test/extra-db/*.owner) \
	$(wildcard files/boot-keys-test/extra-kek/*.crt files/boot-keys-test/extra-kek/*.owner)

generate-keys: $(BOOT_KEYS)

files/boot-keys/extra-db/.keep files/boot-keys/extra-kek/.keep:
	[ -d $(dir $@) ] || mkdir -p $(dir $@)
	touch $@

files/boot-keys/modules/linux-module-cert.crt: files/boot-keys/linux-module-cert.crt
	cp $< $@

files/boot-keys/%.crt files/boot-keys/%.key:
	[ -d files/boot-keys ] || mkdir -p files/boot-keys
	openssl req -new -x509 -newkey rsa:2048 -subj "/CN=Freedesktop SDK $(basename $(notdir $@)) key/" -keyout "$(basename $@).key" -out "$(basename $@).crt" -days 3650 -nodes -sha256

# This is optional
download-microsoft-keys: files/boot-keys/extra-db/.keep files/boot-keys/extra-kek/.keep
	curl https://www.microsoft.com/pkiops/certs/MicCorUEFCA2011_2011-06-27.crt | openssl x509 -inform der -outform pem >files/boot-keys/extra-kek/mic-kek.crt
	echo 77fa9abd-0359-4d32-bd60-28f4e78f784b >files/boot-keys/extra-kek/mic-kek.owner
	curl https://www.microsoft.com/pkiops/certs/MicCorUEFCA2011_2011-06-27.crt | openssl x509 -inform der -outform pem >files/boot-keys/extra-db/mic-other.crt
	echo 77fa9abd-0359-4d32-bd60-28f4e78f784b >files/boot-keys/extra-db/mic-other.owner
	curl https://www.microsoft.com/pkiops/certs/MicWinProPCA2011_2011-10-19.crt | openssl x509 -inform der -outform pem >files/boot-keys/extra-db/mic-win.crt
	echo 77fa9abd-0359-4d32-bd60-28f4e78f784b >files/boot-keys/extra-db/mic-win.owner

$(VM_CHECKOUT_ROOT)/secure-vm/disk.img: $(BOOT_KEYS) secure-version.yml
	$(BST) -o prod_keys true build vm/minimal-secure/efi.bst
	$(BST) -o prod_keys true artifact checkout vm/minimal-secure/efi.bst --directory $(dir $@)
	truncate --size=+10G $@

$(VM_CHECKOUT_ROOT)/secure-test-vm/disk.img: $(TEST_BOOT_KEYS) secure-version.yml
	$(BST) -o prod_keys false build vm/minimal-secure/efi.bst
	$(BST) -o prod_keys false artifact checkout vm/minimal-secure/efi.bst --directory $(dir $@)
	truncate --size=+10G $@

build-secure-vm: $(VM_CHECKOUT_ROOT)/secure-vm/disk.img

build-secure-test-vm: $(VM_CHECKOUT_ROOT)/secure-test-vm/disk.img

run-secure-vm: $(VM_CHECKOUT_ROOT)/secure-vm/disk.img $(OVMF_VARS) $(OVMF_CODE)
	du -BM $(VM_CHECKOUT_ROOT)/secure-vm/disk.img
	mkdir -p $(VM_CHECKOUT_ROOT)/tpm/state
	swtpm socket								\
		--tpm2								\
		--tpmstate dir=$(abspath $(VM_CHECKOUT_ROOT)/tpm/state)		\
		--ctrl type=unixio,path=$(abspath $(VM_CHECKOUT_ROOT)/tpm/sock)	\
		--log file=swtpm.log,level=20 &					\
	sleep 1;								\
	$(QEMU)									\
	    $(QEMU_COMMON_ARGS)							\
	    $(QEMU_EFI_ARGS)							\
	    $(QEMU_NET_ARGS)							\
	    $(QEMU_TPM_ARGS)							\
	    -drive file=$<,format=raw,media=disk

run-secure-test-vm: $(VM_CHECKOUT_ROOT)/secure-test-vm/disk.img $(OVMF_VARS) $(OVMF_CODE)
	du -BM $(VM_CHECKOUT_ROOT)/secure-test-vm/disk.img
	mkdir -p $(VM_CHECKOUT_ROOT)/tpm/state
	swtpm socket								\
		--tpm2								\
		--tpmstate dir=$(abspath $(VM_CHECKOUT_ROOT)/tpm/state)		\
		--ctrl type=unixio,path=$(abspath $(VM_CHECKOUT_ROOT)/tpm/sock)	\
		--log file=swtpm.log,level=20 &					\
	sleep 1;								\
	$(QEMU)									\
	    $(QEMU_COMMON_ARGS)							\
	    $(QEMU_EFI_ARGS)							\
	    $(QEMU_NET_ARGS)							\
	    $(QEMU_TPM_ARGS)							\
	    -drive file=$<,format=raw,media=disk

clean-secure-vm:
	rm -rf $(VM_CHECKOUT_ROOT)/secure-vm
	rm -rf $(VM_CHECKOUT_ROOT)/secure-test-vm
	rm -rf $(OVMF_VARS)
	rm -rf $(VM_CHECKOUT_ROOT)/tpm

update-secure-version:
	tag=$(LAST_VERSION) && \
	suffix=$${tag#freedesktop-sdk-} && \
	echo "sdk-version: $${suffix}" >secure-version.yml
secure-version.yml:
	$(MAKE) update-secure-version

export-secure-images: secure-version.yml
	$(BST) build vm/minimal-secure/export.bst
	rm -rf secure-images.tmp
	$(BST) artifact checkout vm/minimal-secure/export.bst --directory secure-images.tmp
	[ -d secure-images ] || mkdir secure-images
	cp secure-images.tmp/usr_*.squashfs.xz secure-images
	cp secure-images.tmp/usr_*.verity.xz secure-images
	cp secure-images.tmp/freedesktopsdk_*.efi.xz secure-images
	(cd secure-images && sha256sum *.xz) >secure-images.tmp/SHA256SUMS
	cp secure-images.tmp/SHA256SUMS secure-images/SHA256SUMS

secure-images/SHA256SUMS:
	$(MAKE) export-secure-images

secure-images-serve: secure-images/SHA256SUMS
	python3 -m http.server 8080 --directory secure-images

.PHONY:									\
	build check-dev-files clean clean-oci clean-test clean-repo clean-runtime	\
	dev export test-apps manifest markdown-manifest check-rpath	\
	build-tar export-tar clean-vm build-vm run-vm	\
	export-oci bootstrap test-codecs test-ldd test-oci	 \
	clean-efi-vm build-efi-vm run-efi-vm				\
	update-ostree ostree-serve build-ostree-vm run-ostree-vm	\
	test-runtime-inheritance generate-keys clean-ostree-vm		\
	download-microsoft-keys						\
	run-secure-vm clean-secure-vm clean-ostree-vm			\
	export-secure-images secure-images-serve update-secure-version copy-artifacts \
	generate-spdx-sbom-reports build-sbom-artifacts
