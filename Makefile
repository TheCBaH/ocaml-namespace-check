DUNE ?= opam exec -- dune

default: build

build:
	$(DUNE) build

test:
	$(DUNE) runtest

fmt:
	$(DUNE) fmt

fmt-check:
	$(DUNE) build @fmt

ci: build test fmt-check

clean:
	$(DUNE) clean

.PHONY: default build test fmt fmt-check ci clean

# The opam file installs a working binary (consumers pin this repo).
install-test:
	opam pin add -y -k path namespace-check .
	opam exec -- namespace-check --help=plain >/dev/null
	opam remove -y namespace-check
	opam pin remove -y namespace-check

.PHONY: install-test
