#!/usr/bin/env bash
# Read-only check that a repository meets the OpenWiki prerequisites in
# docs/workflows/openwiki.md. Changes nothing.
# Usage: scripts/openwiki-preflight.sh owner/repo [owner/repo ...]
# Needs a gh token that can read Actions settings and secret names (repo admin).
set -uo pipefail

if [ "$#" -eq 0 ]; then
  echo "usage: $0 owner/repo [owner/repo ...]" >&2
  exit 2
fi

reusable="basher83/.github/.github/workflows/openwiki-update.yml@"
status=0

report() { # level repo message
  printf '%-4s %s: %s\n' "$1" "$2" "$3"
  if [ "$1" = FAIL ]; then status=1; fi
}

for repo in "$@"; do
  if ! branch=$(gh api "repos/$repo" --jq .default_branch 2>/dev/null); then
    report FAIL "$repo" "cannot read repository"
    continue
  fi

  if gh api "repos/$repo/contents/openwiki?ref=$branch" --silent 2>/dev/null; then
    report OK "$repo" "openwiki/ exists on $branch"
  else
    report FAIL "$repo" "no openwiki/ on $branch; bootstrap it with 'openwiki code' first"
  fi

  if secrets=$(gh api "repos/$repo/actions/secrets?per_page=100" --jq '[.secrets[].name]|join(" ")' 2>/dev/null); then
    for name in TS_OAUTH_CLIENT_ID TS_AUDIENCE; do
      case " $secrets " in
        *" $name "*) report OK "$repo" "secret $name set" ;;
        *) report FAIL "$repo" "secret $name missing" ;;
      esac
    done
    case " $secrets " in
      *" LANGSMITH_API_KEY "*) report OK "$repo" "secret LANGSMITH_API_KEY set (tracing on)" ;;
      *) report INFO "$repo" "secret LANGSMITH_API_KEY not set (tracing off)" ;;
    esac
  else
    report FAIL "$repo" "cannot list Actions secrets (token lacks admin on this repo?)"
  fi

  if allowed=$(gh api "repos/$repo/actions/permissions/workflow" --jq .can_approve_pull_request_reviews 2>/dev/null); then
    if [ "$allowed" = true ]; then
      report OK "$repo" "Actions may create pull requests"
    else
      report FAIL "$repo" "Settings > Actions > General: 'Allow GitHub Actions to create and approve pull requests' is off"
    fi
  else
    report FAIL "$repo" "cannot read Actions workflow permissions"
  fi

  if encoded=$(gh api "repos/$repo/contents/.github/workflows/openwiki-update.yml?ref=$branch" --jq .content 2>/dev/null); then
    if ! caller=$(printf '%s' "$encoded" | base64 --decode 2>/dev/null) || [ -z "$caller" ]; then
      report FAIL "$repo" "cannot decode .github/workflows/openwiki-update.yml"
    else
      if printf '%s\n' "$caller" | grep -Eq "^[[:space:]]+uses:[[:space:]]*['\"]?${reusable}"; then
        report OK "$repo" "openwiki-update.yml calls the shared workflow"
      else
        report FAIL "$repo" "openwiki-update.yml is a local copy; replace it with .github/use-workflows/use-openwiki-update.yml"
      fi
    fi
  else
    report FAIL "$repo" "no .github/workflows/openwiki-update.yml on $branch"
  fi

  report INFO "$repo" "tag:ci access to the 'agents' host (Aperture) is a tailnet policy grant; GitHub cannot show it"
done

exit "$status"
