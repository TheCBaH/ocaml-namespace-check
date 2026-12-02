# namespace-check

[![validation](https://github.com/TheCBaH/ocaml-namespace-check/actions/workflows/validation.yml/badge.svg?branch=main)](https://github.com/TheCBaH/ocaml-namespace-check/actions/workflows/validation.yml)
[![images](https://github.com/TheCBaH/ocaml-namespace-check/actions/workflows/images.yml/badge.svg?branch=main)](https://github.com/TheCBaH/ocaml-namespace-check/actions/workflows/images.yml)

* [![Open in GitHub Codespaces](https://github.com/codespaces/badge.svg)](https://github.com/codespaces/new?hide_repo_select=true&ref=main&repo=1480919861)

Checks that every compilation unit a package installs (or builds) carries the
package prefix, so no internal module leaks into the global namespace.

```sh
namespace-check --fail -q --prefix Err_trace \
  --exceptions scripts/namespace.exceptions --expect-libs scripts/namespace.expect \
  native=$PREFIX/lib/err_trace melange=$PREFIX/lib/err_trace-melange
```

Each `NAME=DIR` is an inventory: `DIR` is searched recursively (symlinks
followed) for `.cmi .cmj .cma .cmxa`; repeating `NAME` merges directories into
one configuration. Interface units are named by file, archive units by
`ocamlobjinfo` (`--ocamlobjinfo CMD` overrides it). A unit conforms when its
top-level name (`__X` stripped) equals a `--prefix` or starts with `prefix_`,
case-insensitively, `-` and `.` in prefixes counting as `_`.

The provider of a unit is its directory below the inventory root, ignoring
`.private`, `.public_cmi`, `.objs`, `byte`, `native` and `melange`.

- `--exceptions FILE`: lines `CONFIG PROVIDER UNIT` (globs, `#` comments)
  excusing a violation; unused ones are reported as warnings.
- `--expect-libs FILE`: lines `CONFIG PROVIDER` that must be present.

Exit status: 0 report, 1 findings under `--fail`, 2 usage error, unreadable
rules, or a missing, empty or broken inventory.

## Install

```sh
opam pin add namespace-check git+https://github.com/TheCBaH/ocaml-namespace-check.git
```

## Tests

`make ci`: build, cram tests (`test/check.t`) and formatting.
