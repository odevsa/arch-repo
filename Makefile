# Arch Repo - Makefile wrapper forwarding to just (https://github.com/casey/just)
# All canonical tasks are defined in justfile.

COMMANDS := new lint audit check build install update rehash deps version

.PHONY: default test $(COMMANDS)
default:
	@just

test:
	@just test

# `make <command> <args>`: the extra words are arguments, not targets
ifneq ($(filter $(firstword $(MAKECMDGOALS)),$(COMMANDS)),)
COMMAND := $(firstword $(MAKECMDGOALS))
ARGS := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))

$(COMMAND):
	@just $@ $(ARGS)

ifneq ($(ARGS),)
.PHONY: $(ARGS)
$(ARGS):
	@:
endif
else
%:
	@if [ -f "packages/$@/PKGBUILD" ]; then just build "$@"; else just "$@"; fi
endif
