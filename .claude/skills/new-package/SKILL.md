---
name: new-package
description: Create a new package in this Arch repository from a GitHub project or a download URL, following the repository rules. Use when the user asks to add, package or create a PKGBUILD for an application.
---

# New package

1. **Find the official upstream.** You need the exact `owner/repo`. If several projects match the name, or the repository looks like a fork or a copy, ask the user. Check that the name is free: `ls packages/` and `pacman -Si <name>`.
2. **Generate it:** `just new <name> <owner/repo>`. If it cannot be used (no GitHub release, unusual tag), copy the closest file in `templates/` and write the `update` script by hand with `fetch` and `update_version`.
3. **Review what was generated:**
   - `source` is the x86_64 Linux file, and the version appears only as `${pkgver}`.
   - `pkgdesc` is `Name - short description`; `license` is an SPDX id confirmed upstream.
   - `depends` comes from `just deps`. Resolve everything listed as unresolved, and compare with the Debian `Depends` line.
   - Tarball: the installed file is the real executable; add license and desktop files if they exist.
   - AppImage or source: complete every `TODO`.
4. **Check:** `just check <name>`. Fix every BLOCK. Explain each WARN to the user or remove its cause.
5. **Build:** `just build <name>`, then `bsdtar -tvf public/<name>-*.pkg.tar.zst` and confirm the paths make sense. The build may ask for the sudo password to install dependencies; if it cannot, ask the user to run it.
6. **Test the updater:** `just update <name>` must report `up to date`.
7. **Audit:** follow the `audit-package` skill, since a new package has no history to trust.

Finish with: upstream, format, dependencies, warnings that remain, and what was not tested. Do not commit or install unless asked.
