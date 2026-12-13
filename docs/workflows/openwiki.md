# OpenWiki update workflow

[`.github/workflows/openwiki-update.yml`](../../.github/workflows/openwiki-update.yml) is a reusable
workflow. A calling repository runs it to regenerate its own `openwiki/` directory with
[OpenWiki](https://www.npmjs.com/package/openwiki) and to open or refresh a pull request on the
`openwiki/update` branch.

## Calling it

[`.github/use-workflows/use-openwiki-update.yml`](../../.github/use-workflows/use-openwiki-update.yml)
is a complete caller. The caller owns the schedule and must grant these permissions:
`contents: write`, `pull-requests: write`, `id-token: write`.

### Inputs

| Input | Type | Default | Effect |
| --- | --- | --- | --- |
| `model-id` | string | `gpt-6.2-sol` | Becomes `OPENWIKI_MODEL_ID`. It must name a model that Aperture serves at `http://agents.tailfb3ea.ts.net/v1`. |

### Secrets

| Secret | Required | Used for |
| --- | --- | --- |
| `TS_OAUTH_CLIENT_ID` | yes | Tailscale workload identity login as `tag:ci` |
| `TS_AUDIENCE` | yes | Tailscale workload identity audience |
| `LANGSMITH_API_KEY` | no | When it has a value, the run is traced to the LangSmith project `openwiki`. Otherwise tracing is off. |

## What it does

One run at a time per calling repository.

1. **Check out repository** with full history, so `openwiki code --update` can diff against the
   commit it last documented.
2. **Connect to tailnet** as `tag:ci` and ping the host `agents`.
3. **Set up Node.js** 26.
4. **Install OpenWiki** 0.9.0, with `mermaid` and `jsdom` for diagram validation.
5. **Run OpenWiki**: `openwiki code --update --print` against Aperture's OpenAI-compatible
   Responses API. A failure here does not stop the job, so pages completed before it are kept.
6. **Remove transient OpenWiki run state** (`openwiki/.run.json`).
7. **Create OpenWiki update pull request** on `openwiki/update` with `openwiki/`, `AGENTS.md`,
   and, when present, `CLAUDE.md` and `.github/workflows/openwiki-update.yml`. Skipped when step 5
   did not run.
8. **Annotate** the run with the pull request URL.
9. **Propagate OpenWiki failure**: the job fails if step 5 failed.

## Dependencies outside this repository

| Dependency | Needed by step | Owner |
| --- | --- | --- |
| The two required secrets | 2 | The calling repository's Actions secrets |
| `tag:ci` may reach the host `agents` | 2, 5 | Tailscale policy (`tscli get policy --json`) |
| Aperture serves `model-id` | 5 | Aperture. No repository documents it yet. |
| OpenWiki 0.9.0 behaves as documented | 5 | Upstream [OpenWiki](https://www.npmjs.com/package/openwiki) |
| "Allow GitHub Actions to create and approve pull requests" is on | 7 | The calling repository's Settings > Actions > General |

## When it fails

- If **Connect to tailnet** fails, then check the calling repository's two required secrets, then
  the Tailscale policy for `tag:ci`. Step 7 is skipped, so an open `openwiki/update` pull request
  is left unchanged.
- If **Run OpenWiki** fails with a model or gateway error, then compare `model-id` with the models
  Aperture serves.
- If **Run OpenWiki** fails inside OpenWiki, then the cause is upstream OpenWiki 0.9.0. Step 7
  still opens or refreshes the pull request with the pages completed before the failure, and step 9
  fails the job.
- If **Create OpenWiki update pull request** fails with "GitHub Actions is not permitted to create
  or approve pull requests", then turn on that setting in the calling repository.
- If a step fails for a reason none of the above covers, then the cause is in this workflow. Change
  it here, in basher83/.github.
