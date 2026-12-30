---
name: fix-update
description: Diagnose and fix a package whose update or build fails in this repository, such as a failed Scheduled Update or deploy run, a changed download URL or a hash mismatch.
---

# Fix a failing update or build

1. Reproduce it: `just update <name>`. The PKGBUILD stays unchanged when it fails.
2. Find the cause:
   - `cannot read the latest release`: repository renamed or removed, or the API limit was reached (set `GITHUB_TOKEN`).
   - `invalid upstream version`: the tag format changed. Pass the suffix to `github_release`, or extract the version in the script. Do not relax the check in `lib/update.sh`.
   - `download failed`: the file name changed. Look at the assets of the new release and fix `source`.
   - Hash mismatch in a build: upstream replaced a published file. **Treat it as suspicious**: tell the user before running `just rehash`.
   - Build error about a missing file: the package layout changed. List it with `bsdtar -tf` and fix `package()`.
3. If `source` now points to another domain or owner, stop and confirm with the user.
4. Verify: `just update <name>`, `just check <name>`, `just build <name>`.

Several packages failing at once usually means network, API limit or a bug in `lib/`; check that before editing packages.
