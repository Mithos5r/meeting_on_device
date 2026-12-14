# Security Policy

## Supported versions

Security fixes are applied to the `master` branch. Only the latest revision is
supported; older commits and builds are not maintained.

## Reporting a vulnerability

Please **do not open a public issue** for security problems.

Use GitHub's private vulnerability reporting:

<https://github.com/mithos5r/meeting_on_device/security/advisories/new>

Include, when possible:

- A description of the issue and its impact.
- Steps to reproduce, affected platform (macOS, iOS, Android) and app version.
- Any proof of concept, logs or screenshots that help validate the report.

Never include real meeting audio, transcripts, personal data, credentials or
tokens in a report. If a secret may have been exposed, revoke it first and
describe it by type, prefix and length only.

## Scope

In scope:

- The Flutter application and its local storage, download and model-loading
  code.
- Platform configuration (Android manifest, iOS/macOS entitlements, build
  configuration).
- Supply-chain and CI configuration maintained in this repository.

Out of scope:

- Vulnerabilities in third-party packages, Flutter, LiteRT or the downloaded
  models. Report those upstream.
- Attacks that require physical access to an unlocked device, a rooted or
  jailbroken device, or a compromised operating system.
- Denial of service from deliberately malformed local files.

## Response

Reports are handled on a best-effort basis. You will receive an
acknowledgement and, when the report is valid, a remediation plan. Please allow
reasonable time for a fix before any public disclosure.
