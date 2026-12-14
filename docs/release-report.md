# Public release report — 2026-12-14

Repository: <https://github.com/Mithos5r/meeting_on_device> (public, default
branch `master`).

## 1. Cleanup applied to the working tree

| Change | Detail |
|---|---|
| Documentation moved under `docs/` | `PLAN.md` → `docs/planning/plan.md`; `TODO.md` → `docs/planning/todo.md`; `plan_de_accion.md` → `docs/planning/action-plan.md`; `WORKING.md` → `docs/agents.md`; `docs/resume.md` → `docs/architecture.md`; the uncommitted internal README dashboard → `docs/context.md`. Added `docs/README.md` index. References updated across docs and code comments. |
| Public README | New concise English `README.md`: overview, pipeline, requirements, running instructions, model downloads, structure, privacy and license. |
| Security policy | `SECURITY.md` using GitHub private vulnerability reporting. No public issues for vulnerabilities. |
| License | `LICENSE` (MIT, 2026, Mithos5r). |
| `.gitignore` | Added `.env*`, `*.jks`, `*.keystore`, `key.properties`, `*.p12`, `*.pfx`, `*.pem`, `*.key`, `*.mobileprovision`, `google-services.json`, `GoogleService-Info.plist`, `*.gserviceaccount.json`, `secrets/`, `.fvm/`, `.flutter-plugins`, `.packages`, `*.orig`. |
| Reproducibility | `android/gradlew`, `android/gradlew.bat` and `android/gradle/wrapper/gradle-wrapper.jar` are now tracked (previously ignored, which broke clean clones). |
| Bundle identifiers | Android `dev.mithos5r.meetingondevice` (Kotlin package moved accordingly), iOS/macOS/Linux `dev.mithos5r.meetingonDevice` / `dev.mithos5r.meetingondevice`, Windows/Linux metadata and macOS copyright updated to `Mithos5r`. No local occurrences of the former personal identifier remain in tracked files. |
| Platform hardening | Android manifest: `android:allowBackup="false"` and `android:usesCleartextTraffic="false"`. |
| CI | `.github/workflows/ci.yml` runs `flutter pub get` and `flutter analyze --no-fatal-infos` on pushes to `master` and PRs. `.github/dependabot.yml` configures weekly pub and GitHub Actions updates. |
| Security docs | `docs/security.md` records the security posture, platform hardening, N/A cloud items and open gaps. |

No secret, credential, keystore, certificate, service account or `.env` file
was found in tracked files or ignored local files. Absolute paths exist only
in ignored, locally generated files (`ios/Flutter/Generated.xcconfig`,
`ios/Flutter/flutter_export_environment.sh`, `android/local.properties`,
`.idea/`, `.flutter-plugins-dependencies`), which are not tracked.

## 2. History rewrite

Executed with `git-filter-repo` in a temporary clone of the local repository:

- **Authors/committers**: all 116 commits rewritten to
  `Mithos5r <46578341+Mithos5r@users.noreply.github.com>` via `--mailmap`.
  The personal email no longer appears in any commit object.
- **Content**: `--replace-text` rewrote the former personal bundle prefix
  (`com.cay***`) to `dev.mithos5r` / `Mithos5r` in all historical blobs.
- **Paths**: `--path-rename` moved the historical `MainActivity.kt` path from
  the old personal package path to `dev/mithos5r/meetingondevice/`. No
  historical path contains the old identifier.
- **Preserved**: all commit messages, dates, file contents (except the
  identifier replacements), `LICENSE` and documentation. The rewritten HEAD
  tree is byte-identical to the pre-push local HEAD tree
  (`03a264233884fe436141f736a455544ea9b7adb2`).
- **Old documentation paths** (`WORKING.md`, `plan_de_accion.md`, `PLAN.md`,
  `TODO.md`, `docs/resume.md`) remain only as historical paths in commits
  before the move; they contain no personal data. The files were preserved
  under `docs/` by decision.
- **Local repository**: reset to the rewritten remote and pruned
  (`git reflog expire --expire=now --all && git gc --prune=now`), so old
  objects with the personal email are no longer reachable or present in the
  local `.git` object store.

### `gitleaks` classification

`gitleaks detect --source . --log-opts="--all" --redact` was run before and
after the rewrite on the local repository and on a fresh clone:

| Finding type | Count | Classification |
|---|---|---|
| Real secrets | 0 | — |
| False positives | 1 | A `/Use` + `rs/` path pattern written literally inside the verification command of an earlier revision of this report (commit `2d7909d`). It is a regex string in documentation, not a filesystem path or personal data. |

No real findings were reported. The earlier history contained no API keys,
tokens or `AIza…` strings; the only personal data was the commit author email
and the bundle identifier prefix, both removed by the rewrite.

## 3. Credential rotation

**Not applicable.** No cloud services, backend, Firebase project, service
account, API key, keystore or CI secret exists in this repository. There was
nothing to rotate or revoke. No alternative configuration was invented.

## 4. Security rules and repository configuration deployed

| Control | Status |
|---|---|
| Secret scanning | Enabled |
| Secret scanning push protection | Enabled |
| Secret scanning non-provider patterns | Disabled — not available on this repository/plan via the API (requires GitHub Secret Protection) |
| Secret scanning validity checks | Disabled — same reason |
| Dependabot alerts | Enabled; 0 open alerts at release time |
| Dependabot security updates | Enabled |
| Private vulnerability reporting | Enabled (`SECURITY.md` points to it) |
| Ruleset `protect master` | Active on `refs/heads/master`: blocks branch deletion and force-push (`deletion`, `non_fast_forward`), no bypass actors. No PR or linear-history requirement, so the normal push workflow is unaffected. |

No cloud security rules were deployed because the project has none. This is
documented in `docs/security.md` as required by the "do not force blocked
steps" rule.

## 5. Verification on a clean clone

Fresh clone from `https://github.com/Mithos5r/meeting_on_device.git` into a
temporary directory:

| Check | Result |
|---|---|
| Commit count | 116 rewritten commits; `master` additionally contains only the documentation commits of this report and its clarifications. Dependabot PR branches are separate refs and never rewrite `master`. |
| Authors/committers | `master` contains only `Mithos5r <46578341+Mithos5r@users.noreply.github.com>`; the Dependabot branch uses the expected `dependabot[bot]` identity |
| Branch / remotes | `master`; one remote `origin` |
| Removed paths in HEAD | Old root docs and `docs/resume.md` absent; all moved docs present under `docs/` |
| Personal identifier in paths/content | 0 matches across every commit |
| Absolute paths / personal emails / `AIza…` in history | 0 matches |
| `gitleaks` full history | No leaks found |
| `flutter pub get` | OK |
| `flutter analyze --no-fatal-infos` | Exit 0 (23 pre-existing info-level Flutter SDK deprecation notices) |
| `flutter build macos --debug` | OK — `meeting_on_device.app` built |
| GitHub README rendering | README returned as rendered HTML by the GitHub API |
| Working tree after `pub get` | Clean (generated files ignored) |

## 6. Backup

Location: `~/Backups/meeting_on_device/`

| File | Purpose |
|---|---|
| `meeting_on_device-20261214-pre-public.bundle` | Original history before any change (115 commits, old identity). |
| `meeting_on_device-20261214-pre-rewrite.bundle` | Local history with the cleanup commit, before `filter-repo`. |
| `README.working-copy.md` | Copy of the uncommitted internal README before replacement. |
| `mailmap.txt`, `replacements.txt` | Inputs used by `git-filter-repo` (contain the old personal email — keep private). |

The bundles contain the old personal email in commit metadata. **Do not
publish them.** They are safe to delete once you have confirmed the public
repository content and no longer need to compare or recover anything;
keeping them for 30 days is recommended.

## 7. Pending items / notes

- Advanced secret scanning features (non-provider patterns, validity checks)
  remain disabled by GitHub plan availability.
- Android `release` builds are still signed with the debug keystore; configure
  a private release keystore before distribution and never commit it.
- Changing the bundle identifiers means an app previously installed locally
  under the old identifier will start with a fresh data container (previously
  stored meetings are not migrated automatically).
- Dependabot opened PRs to bump `actions/checkout` and several pub
  dependencies; review them in the repository UI. They are bot-authored and
  do not affect the `master` history.
- Meeting data has no application-level encryption; protection relies on the
  OS sandbox and device encryption.

## 8. Commands to verify independently

```bash
# Fresh clone
git clone https://github.com/Mithos5r/meeting_on_device.git /tmp/meeting_check
cd /tmp/meeting_check

# History and authors (must show only the GitHub noreply identity)
git rev-list --all --count
git log --format='%an <%ae> | %cn <%ce>' | sort -u

# No personal identifier in paths. Replace <OLD_IDENTIFIER> with the old
# personal package/name fragment; this file intentionally does not repeat it.
git log --all --name-only --pretty=format: | grep -i '<OLD_IDENTIFIER>' \
  && echo "FOUND" || echo "no old paths"

# No absolute home paths, personal mailbox domains or Google API keys.
# The path pattern is split so this documentation does not match itself.
HOME_PAT='/Use'
HOME_PAT="${HOME_PAT}rs/"
git rev-list master | while read c; do
  git grep -I -i -l -E "${HOME_PAT}|gmail\.com|AIza[0-9A-Za-z_-]{20,}" "$c" -- . 2>/dev/null
done | head

# Secret scanning over full history
gitleaks detect --source . --log-opts="--all" --redact

# Build checks
flutter pub get
flutter analyze --no-fatal-infos
flutter build macos --debug

# GitHub controls and alerts
gh api repos/Mithos5r/meeting_on_device --jq '.security_and_analysis'
gh api repos/Mithos5r/meeting_on_device/rulesets
gh api repos/Mithos5r/meeting_on_device/secret-scanning/alerts --jq 'length'
gh api repos/Mithos5r/meeting_on_device/dependabot/alerts --jq 'length'
gh api repos/Mithos5r/meeting_on_device/private-vulnerability-reporting
```
