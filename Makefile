# Local helpers for telemetry-serializers. They run the generator in Docker, so
# the only requirement is Docker: no protoc, compiler, Python or protobuf to
# install, and everybody gets the same output.
#
#   make python     Python wrappers + _pb2 modules   -> <project root>/generate/python
#   make cpp        C++ wrappers + .pb.h/.pb.cc,      -> <project root>/generate/cpp
#                   compiled once to check them
#   make generate   both of the above
#   make watch      regenerate every time a .proto changes (WATCH=python|cpp|generate)
#   make check      generate, run the Python tests and compile the C++ code
#   make lint       buf lint on the .proto files
#   make clean      remove the generated folders
#
# From a project that has this repository as a submodule:
#
#   make -C lib/external/serializers python
#
# The code is written in the root of that project (the one that contains the
# submodule), in `generate/`. Override with OUT=/some/dir or IMAGE=...
# The protobuf release of the generated code is in generate/*/PROTOBUF_VERSION:
# the project must use the same one.

SELF := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
VERSION := $(shell tr -d '[:space:]' < "$(SELF)SERIALIZERS_VERSION")
IMAGE ?= ghcr.io/eagletrt/serializers:$(VERSION)
BUF_IMAGE ?= bufbuild/buf:1.75.0

# Root of the project that contains this repository as a submodule; this
# repository's own root when it is used standalone.
SUPERPROJECT := $(shell git -C "$(SELF)" rev-parse --show-superproject-working-tree 2>/dev/null)
PROJECT_ROOT ?= $(if $(SUPERPROJECT),$(SUPERPROJECT),$(patsubst %/,%,$(SELF)))
OUT ?= $(PROJECT_ROOT)/generate
# What `make watch` regenerates, and how often it looks for changes (seconds).
WATCH ?= generate
WATCH_INTERVAL ?= 2
# `make -C` runs in the submodule and Docker needs an absolute path (a relative
# one is taken as the name of a Docker volume): resolve OUT against the project
# root. Absolute paths (/x, and C:/x in Git Bash) are kept as they are.
override OUT := $(patsubst %/,%,$(if $(filter /% %:/%,$(OUT)),$(OUT),$(PROJECT_ROOT)/$(OUT)))

# Git Bash on Windows rewrites container paths such as /in into C:/Program
# Files/Git/in: turn that off (it has no effect on Linux and macOS).
export MSYS_NO_PATHCONV := 1

# Linux with SELinux enforcing (Fedora, RHEL): `make generate SELINUX=1` adds
# the :z label that bind mounts need. Not needed on Ubuntu, macOS or Windows.
ifdef SELINUX
RO_MOUNT := ro,z
RW_MOUNT := z
else
RO_MOUNT := ro
RW_MOUNT := rw
endif

# Run as the current user so the generated files are not owned by root.
DOCKER_RUN := docker run --rm --user $(shell id -u):$(shell id -g)
GENERATE_FLAGS := $(if $(FORCE),--force)

.PHONY: help pull python cpp generate watch check lint clean

help:
	@echo "generator image: $(IMAGE)"
	@echo "output folder:   $(OUT)"
	@echo
	@echo "make pull       download the generator image"
	@echo "make python     Python wrappers + _pb2 modules into $(OUT)/python"
	@echo "make cpp        C++ wrappers + .pb.h/.pb.cc into $(OUT)/cpp (compiled once to check them)"
	@echo "make generate   both"
	@echo "make watch      regenerate when a .proto changes (WATCH=$(WATCH))"
	@echo "make check      generate, run the Python tests and compile the C++ code"
	@echo "make lint       buf lint on the .proto files"
	@echo "make clean      remove the generated files"

pull:
	docker pull $(IMAGE)

# $(1): python or cpp. Each language has its own folder, so generating one does
# not remove the other.
define run_generator
	mkdir -p "$(OUT)/$(1)"
	$(DOCKER_RUN) -v "$(SELF)proto:/in:$(RO_MOUNT)" -v "$(OUT)/$(1):/out:$(RW_MOUNT)" $(IMAGE) $(1) $(GENERATE_FLAGS)
endef

python:
	$(call run_generator,python)

cpp:
	$(call run_generator,cpp)

generate: python cpp

# Polls the .proto files (works the same on macOS, Linux and WSL, without
# inotify or fswatch) and runs `make $(WATCH)` when one is added, removed or
# changed. A failed generation is reported and the watch goes on. Ctrl-C stops.
watch:
	@echo "watching $(SELF)proto: make $(WATCH) on every change (Ctrl-C to stop)"
	@last=""; \
	while true; do \
		now=$$(find "$(SELF)proto" -type f -name '*.proto' -exec cksum {} + 2>/dev/null | LC_ALL=C sort | cksum); \
		if [ "$$now" != "$$last" ]; then \
			last="$$now"; \
			echo "[watch] $$(date +%H:%M:%S) make $(WATCH)"; \
			if $(MAKE) --no-print-directory -f "$(SELF)Makefile" $(WATCH); then \
				echo "[watch] $$(date +%H:%M:%S) done"; \
			else \
				echo "[watch] $$(date +%H:%M:%S) FAILED, waiting for the next change"; \
			fi; \
		fi; \
		sleep $(WATCH_INTERVAL); \
	done

check:
	$(DOCKER_RUN) -v "$(SELF)proto:/in:$(RO_MOUNT)" $(IMAGE) check

lint:
	docker run --rm -v "$(SELF):/workspace:$(RO_MOUNT)" -w /workspace $(BUF_IMAGE) lint

# Only the files that the generator wrote (listed in .serializers-manifest)
# are removed, by the generator image itself; files added to the folders stay.
# The folders are removed too if nothing else is left in them.
clean:
	@for lang in python cpp; do \
		dir="$(OUT)/$$lang"; \
		if [ -e "$$dir/.serializers-version" ]; then \
			$(DOCKER_RUN) -v "$$dir:/out:$(RW_MOUNT)" $(IMAGE) clean && \
			{ rmdir "$$dir" 2>/dev/null || true; }; \
		else echo "nothing to clean in $$dir"; fi; \
	done; \
	rmdir "$(OUT)" 2>/dev/null || true
