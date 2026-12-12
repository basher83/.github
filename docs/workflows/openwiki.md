# OpenWiki update

Source of truth for running OpenWiki in a basher83 repository. The scheduled job regenerates
the repository's `openwiki/` directory through the Aperture gateway on the tailnet and opens a
bot PR on the `openwiki/update` branch.

- Shared workflow: [`.github/workflows/openwiki-update.yml`](../../.github/workflows/openwiki-update.yml)
  holds every setting except the schedule: action pins, Node version, OpenWiki version, provider, gateway URL, the
  default model and the PR step.
- Caller template: [`.github/use-workflows/use-openwiki-update.yml`](../../.github/use-workflows/use-openwiki-update.yml).
  A repository keeps only its schedule, permissions and secret wiring.
- Preflight: [`scripts/openwiki-preflight.sh`](../../scripts/openwiki-preflight.sh) checks the
  prerequisites below, read-only.

Never edit a repository's `openwiki/` directory by hand. OpenWiki generates it.

## Prerequisites per repository

| # | Prerequisite | Where | Checked by preflight |
|---|---|---|---|
| 1 | `openwiki/` bootstrapped on the default branch (`openwiki code`, merged by PR) | repository | yes |
| 2 | Actions secrets `TS_OAUTH_CLIENT_ID` and `TS_AUDIENCE` (Tailscale workload identity for `tag:ci`) | repository secrets | yes |
| 3 | Settings > Actions > General > "Allow GitHub Actions to create and approve pull requests" on | repository settings | yes |
| 4 | Tailnet policy lets `tag:ci` reach the `agents` host (Aperture) | Tailscale admin console | no, manual |
| 5 | `.github/workflows/openwiki-update.yml` is the caller template, not a copy of the job | repository | yes |
| - | Optional: `LANGSMITH_API_KEY` secret, which turns on LangSmith tracing of the run | repository secrets | reported |

Personal accounts have no account-level Actions secrets, so each repository needs its own copy
of the secrets in row 2 and of the optional secret.

## Adding a repository

1. Bootstrap `openwiki/` locally with `openwiki code` and merge it by PR.
2. Add the secrets and turn on the PR setting (rows 2 and 3).
3. Copy the caller template to `.github/workflows/openwiki-update.yml`. Give the repository its
   own cron minute or hour so runs do not all hit Aperture at once. Merge it by PR: the preflight
   reads the default branch.
4. Run the preflight from a machine whose `gh` token can read Actions settings:

   ```bash
   scripts/openwiki-preflight.sh basher83/<repo>
   ```

5. Dispatch the workflow once and check that it opens the bot PR.

OpenWiki writes `.github/workflows/openwiki-update.yml` only when the file is missing
(`dist/ingestion/code-mode.js` in openwiki 0.9.0), so it does not overwrite the caller.

## Changing a setting

Change the shared workflow here. The template references `@main`, but repositories that extend
`local>basher83/renovate-config` get `pinDigests` for actions, so Renovate pins the reference to a
commit SHA and later opens digest PRs that its preset auto-merges (precedent: virgo-core's
`use-sync-labels.yml`). A change reaches a repository when its digest PR merges, not on the next
run.

Pass `model-id` from a caller only when that repository must differ from the default.
Triangulum-Prime ran `gpt-6.2-sol` before migrating; pass it there until one default is chosen.

## Troubleshooting

- Preflight exit codes: `0` every check passed, `1` at least one `FAIL`, `2` no repository given.
- `cannot list Actions secrets` or `cannot read Actions workflow permissions`: the `gh` token
  cannot read repository settings. Run it where `gh` is signed in as the repository admin.
- The run fails at "Connect to tailnet": check rows 2 and 4. The PR step is then skipped, so an
  open `openwiki/update` PR is left as it was.
- The run fails at "Create OpenWiki update pull request" with "not permitted to create or approve
  pull requests": row 3 is off.
