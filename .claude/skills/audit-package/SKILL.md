---
name: audit-package
description: Check whether a PKGBUILD, update script or .install file in this repository is safe. Use when the user asks if a package is safe, wants a security review, or after adding a package or changing its source.
---

# Audit a package

Do not run the PKGBUILD, its sources or `makepkg` before this ends. Never `source` a PKGBUILD to read it.

1. Run `just audit <name>`. Any BLOCK means the answer is "not safe as it is".
2. Give the `pkgbuild-auditor` agent the package name and the complete output of step 1. If agents are not available, read the files yourself with the questions in `.claude/agents/pkgbuild-auditor.md`.
3. Check the origin: is `source` the official project? Is the release from the usual maintainer? For a change, compare with `git log -p -- packages/<name>`; a new domain or owner needs an explanation.
4. If a built package exists in `public/`, run `scripts/check built <file>` and look at setuid files, services and paths.

Answer with a verdict first (**safe to build**, **needs changes** or **do not use**), then findings with file and line, then what the audit does not cover. Always say that a correct hash only proves the file did not change since it was recorded; it does not prove that upstream is honest.
