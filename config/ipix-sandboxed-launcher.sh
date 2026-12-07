#!/usr/bin/env bash
# Sandboxed iPix launcher: the service and its workers get a read-mostly view of
# the machine. SSH/GPG/AWS keys, unrelated projects and the secrets directory
# are masked; the DSH state, the repo clone and /tmp stay writable.
# Activate by replacing start-with-supabase.sh with this file at a quiet restart.
set -euo pipefail
export DSH_HOME=/home/sk/.dsh-020-clean
set -a
. "$DSH_HOME/secrets/service.env"
set +a
for name in LINEAR_API_KEY JEV_API_KEY CONTEXT7_API_KEY; do
  [ -n "${!name:-}" ] || { echo "Missing $name in $DSH_HOME/secrets/service.env; refusing to start." >&2; exit 1; }
done
export NODE_OPTIONS="${NODE_OPTIONS:+$NODE_OPTIONS }--max-old-space-size=6144"
exec bwrap \
  --ro-bind / / \
  --dev /dev --proc /proc --unshare-pid --die-with-parent \
  --bind "$DSH_HOME" "$DSH_HOME" \
  --bind /home/sk/ipixai /home/sk/ipixai \
  --tmpfs /tmp \
  --tmpfs "$DSH_HOME/secrets" \
  --tmpfs /home/sk/.ssh --tmpfs /home/sk/.gnupg --tmpfs /home/sk/.aws \
  --tmpfs /home/sk/ipix-open --tmpfs /home/sk/mde-open \
  --tmpfs /home/sk/mdeai --tmpfs /home/sk/src/mdeai \
  -- /home/sk/.nvm/versions/node/v24.22.3/bin/node \
    /home/sk/.dsh-020-clean/cli-alpha4-ipix/node_modules/.bin/dsh \
    --profile ipix-superagent \
    --patch /home/sk/src/dsh-superagent/config/shared-mcp.patch.yml \
    --patch /home/sk/src/dsh-superagent/config/deepseek-malformed-retry.patch.yml \
    --patch /home/sk/src/dsh-superagent/config/ipix-alpha4-features.yml \
    --patch /home/sk/.dsh-020-clean/profiles/ipix-superagent/mcp-on-demand.patch.yml \
    --no-open
