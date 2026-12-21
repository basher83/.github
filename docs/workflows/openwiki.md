# OpenWiki update workflow

[`.github/workflows/openwiki-update.yml`](../../.github/workflows/openwiki-update.yml) is a reusable
workflow. A calling repository runs it to regenerate its own `openwiki/` directory with
[OpenWiki](https://www.npmjs.com/package/openwiki) and to open or refresh a pull request on the
`openwiki/update` branch.

## Calling it

[`.github/use-workflows/use-openwiki-update.yml`](../../.github/use-workflows/use-openwiki-update.yml)
is a complete caller. It references this workflow at `@main`.

- Save the caller as `.github/workflows/openwiki-update.yml`. That is the path where OpenWiki
  creates its own workflow when the file is missing, so a caller at that path stops it from
  adding a second one.
- The caller owns the schedule.
- The caller grants `contents: write`, `pull-requests: write` and `id-token: write`.

### Inputs

| Input | Type | Default | Effect |
| --- | --- | --- | --- |
| `model-id` | string | `gpt-6.2-sol` | Becomes `OPENWIKI_MODEL_ID`. It must name a model that Aperture serves at `http://agents.tailfb3ea.ts.net/v1`. |

### Secrets

| Secret | Required | Used for |
| --- | --- | --- |
| `TS_OAUTH_CLIENT_ID` | yes | Tailscale workload identity login as `tag:ci` |
| `TS_AUDIENCE` | yes | Tailscale workload identity audience |
| `LANGSMITH_API_KEY` | no | Passed to OpenWiki with `LANGCHAIN_PROJECT=openwiki`. `LANGCHAIN_TRACING_V2` is `true` only when it has a value. |

## What it does

One run at a time per calling repository. Step names match the Actions UI.

1. **Check out repository** with full history, so `openwiki code --update` can diff against the
   commit it last documented.
2. **Connect to tailnet** as `tag:ci` and ping the host `agents`.
3. **Set up Node.js** 26.
4. **Install OpenWiki** 0.11.0, with `mermaid` and `jsdom` for diagram validation.
5. **Run OpenWiki**: `openwiki code --update --print` against Aperture's OpenAI-compatible
   Responses API. The step may fail without stopping the job, so steps 6 to 9 still run on
   whatever it wrote.
6. **Remove transient OpenWiki run state** (`openwiki/.run.json`).
7. **List OpenWiki update paths**: `openwiki/`, plus `AGENTS.md`, `CLAUDE.md` and
   `.github/workflows/openwiki-update.yml` when each exists.
8. **Create OpenWiki update pull request** on `openwiki/update` from those paths. Skipped when
   step 5 did not run.
9. **Annotate OpenWiki update pull request**: adds a notice annotation with the pull request URL.
10. **Propagate OpenWiki failure**: the job fails if step 5 failed.

## Dependencies outside this repository

| Dependency | Needed by step | Owner |
| --- | --- | --- |
| The two required secrets | 2 | The calling repository's Actions secrets |
| `tag:ci` may reach the host `agents` | 2, 5 | Tailscale policy, readable with `tscli get policy --json` |
| Aperture serves `model-id` | 5 | Aperture |
| OpenWiki 0.11.0 | 4, 5 | Upstream [OpenWiki](https://www.npmjs.com/package/openwiki) |
| "Allow GitHub Actions to create and approve pull requests" is on | 8 | The calling repository's admin, under Settings > Actions > General |

## When it fails

- If **Connect to tailnet** fails, then check the calling repository's two required secrets, then
  the Tailscale policy for `tag:ci`. Step 8 is skipped, so an open `openwiki/update` pull request
  is left unchanged.
- If **Run OpenWiki** fails, then read its log. A model or gateway error points to `model-id` and
  Aperture. An error raised inside OpenWiki points to upstream OpenWiki 0.11.0. Either way step 8
  still opens or refreshes the pull request with what step 5 wrote, and step 10 fails the job.
- If **Create OpenWiki update pull request** fails with "GitHub Actions is not permitted to create
  or approve pull requests", then the calling repository's admin turns that setting on.
- If any other step fails, then first rule out a runner, npm registry or upstream action outage in
  the log. If none applies, the cause is in this workflow. Change it here, in basher83/.github.
