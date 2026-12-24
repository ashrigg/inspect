# Ashrigg Inspect audit and policy check

Audits a project, a container image or an SBOM for known
vulnerabilities in GitHub Actions, free and with no license, and fails
the step at the level you choose. With a license, checks it against your
policy instead: known vulnerabilities, licenses, denied components, the
image's base and the SBOM's minimum elements, with exceptions that
expire and VEX documents. The result goes to the job summary and to code
scanning (SARIF); the policy check's also to test reports (JUnit). The
step fails when the audit or the check fails, unless `warn-only` is set.

Ashrigg Inspect matches on the runner: the vulnerability databases are
downloaded whole, and no package name is sent anywhere. The databases
are kept between jobs with `actions/cache`, which every tier may do, the
free one included.

## Use: the free audit

```yaml
name: Vulnerability audit
on: [push, pull_request]
permissions:
  contents: read
  security-events: write   # for the SARIF upload
jobs:
  audit:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - id: audit
        uses: ashrigg/inspect@fb26af4c8a480a65fd915f0c852e017e33815407 # v1.0.3
        with:
          fail-on: high
      - if: always() && steps.audit.outputs.passed != ''
        uses: github/codeql-action/upload-sarif@v4
        with:
          sarif_file: ashrigg-inspect.sarif
```

## Pin the Action to a commit

A commit of this Action names the Ashrigg Inspect release it runs and
holds the SHA-256 of that release's archives. So a full commit after the
`@` fixes both the Action and the binary, and a download that differs is
refused. Put the version in a comment, as `# v1.2.3`: Dependabot and
Renovate update the commit and the comment together. Leave `version`
empty.

`ashrigg/inspect@v1` works too. It is shorter and moves to each new 1.x
release by itself; a commit is the safer choice, because a tag can be
moved. Neither fixes the vulnerability databases, which are always the
current ones.

## Use: the policy check (Starter and above)

The policy check is a paid feature of Ashrigg Inspect, from the
Starter tier. A trial license covers it: ashrigg.com. The license is a file
you keep in a repository or organization secret; it is checked offline
and never printed.

```yaml
      - id: check
        uses: ashrigg/inspect@fb26af4c8a480a65fd915f0c852e017e33815407 # v1.0.3
        with:
          mode: check
          license: ${{ secrets.ASHRIGG_INSPECT_LICENSE }}
```

The policy is `ashrigg-inspect.policy.yaml` in the target directory,
or the file `policy` names. A starter policy and every rule:
[the policy reference](https://ashrigg.com/docs/inspect/policy).

Two rules are off until a policy turns them on, because they read more
than the rest: install-time code that behaves like malware (a package's
`postinstall` that sends the environment away, obfuscated code) and
credentials left in an image's layers. A policy that fails on both:

```yaml
version: 1
components:
  suspicious_behavior: fail
image:
  no_secrets_in_layers: true
```

The install-time code is read from the packages installed in the
target (`node_modules`, a virtual environment, an image's layers), so
run the check after `npm ci` or on the built image. A credential's value
is never printed, in the log or in SARIF.

## Inputs

| Input | Default | What |
| :--- | :--- | :--- |
| `version` | | The Ashrigg Inspect release to run: a tag such as `v1.0.3`, or `latest` (the newest release that is not a pre-release). Empty (recommended): the release this commit of the Action was published with, checked against the SHA-256 in the Action itself. Another release is checked against its own `SHA256SUMS`. |
| `mode` | `audit` | `audit` (free, no license): the known vulnerabilities, failing at `fail-on`'s level. `check` (Starter and above): the policy check. |
| `target` | `.` | What to audit or check: a directory, `oci:PATH`, an image reference, or an SBOM file. |
| `fail-on` | `high` | Audit: fail at a finding of this level or above (`unknown`, `low`, `medium`, `high`, `critical`, `malicious`); empty only reports. |
| `ignore-unfixed` | `false` | Audit: fail only on findings that name a fixed version. |
| `license` | | Check (needed there): the license file's content, from a secret. |
| `policy` | | Check: the policy file; empty uses `ashrigg-inspect.policy.yaml` in the target directory. |
| `vex` | | Check: VEX documents (OpenVEX or CycloneDX JSON), one per line. |
| `warn-only` | `false` | Report a failed audit or check without failing the step, to roll a policy out. |
| `sarif` | `ashrigg-inspect.sarif` | Where to write SARIF; empty writes none. |
| `junit` | `ashrigg-inspect-check.xml` | Check: where to write JUnit XML; empty writes none. |
| `platform` | | Of a multi-platform image, which platform to check (`linux/amd64`, `linux/arm64`). |
| `cache` | `true` | Keep the vulnerability databases between jobs, one cache entry a day, saved only from pushes to the default branch. |
| `release-token` | `github.token` | A token that can read this repository's releases. |

## Outputs

| Output | What |
| :--- | :--- |
| `passed` | `true` when the audit or check passed, `false` when it failed. |

## Runners

GitHub-hosted and self-hosted runners on Linux (x86_64 and arm64) and
macOS. Windows runners are not supported by this action yet.

## What leaves the runner

The binary is downloaded from this repository's releases. The audit
downloads public vulnerability databases whole; an image named by
reference is pulled from its registry. Nothing about your code is sent
to Ashrigg Software LLC. The full list: https://ashrigg.com/docs/inspect/network.

## License

This action and Ashrigg Inspect are proprietary software of Ashrigg
Software LLC, used under the terms at https://ashrigg.com/terms (see
LICENSE). Ashrigg Inspect's free commands need no license, its paid ones
a license from ashrigg.com.
