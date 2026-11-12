#!/usr/bin/env node
// Read-only acceptance check for the pinned DSH/DeepSeek malformed-tool-JSON retry overlay.
import { execFileSync } from 'node:child_process'
import { realpathSync, readFileSync, existsSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import assert from 'node:assert/strict'
const home = process.env.DSH_HOME
assert(home, 'Set DSH_HOME to the running profile home')
const repo = fileURLToPath(new URL('../', import.meta.url))
const overlay = join(repo, 'config/deepseek-malformed-retry.patch.yml')
const bin = join(home, 'cli-rc3/node_modules/.bin/dsh')
assert.equal(execFileSync(bin, ['--version'], { encoding: 'utf8' }).trim(), '0.2.1-rc.3')
for (const profile of ['superagent', 'ipix-superagent']) {
  // --dump-config validates the ordered overlay without starting a second DSH service.
  const composed = execFileSync(bin, ['--profile', profile, '--patch', overlay, '--dump-config'], {
    encoding: 'utf8', maxBuffer: 1024 * 1024, env: { ...process.env, DSH_HOME: home },
  })
  assert(composed.includes("- id: llm-retry\n"), 'Official retry executor missing')
  const start = composed.indexOf('- id: llm-deepseek\n')
  const end = composed.indexOf('- id: llm-deepseek-account\n', start)
  assert(start >= 0 && end > start, 'DeepSeek provider configuration missing')
  const section = composed.slice(start, end)
  for (const required of ["name: '@deepseek-ai/dsh-llm-deepseek-api-key'", 'retryPolicy:', 'mode: normal',
    'maxRetries: 2', 'MALFORMED_RESPONSE', 'EMPTY_RESPONSE', 'RATE_LIMIT', 'SERVER', 'TIMEOUT', 'TRANSPORT']) {
    assert(section.includes(required), `Missing retry property: ${required}`)
  }
  const launcher = readFileSync(join(home, 'profiles', profile, 'start-with-supabase.sh'), 'utf8')
  assert(launcher.includes(`--patch ${overlay}`), `Missing live retry overlay in ${profile} launcher`)
  const localTools = join(home, 'profiles', profile, 'node_modules/@deepseek-ai/dsh-tools')
  const pinnedTools = join(home, 'cli-rc3/node_modules/@deepseek-ai/dsh-tools')
  if (existsSync(localTools)) assert.equal(realpathSync(localTools), realpathSync(pinnedTools),
    `Duplicate profile-scoped dsh-tools in ${profile}`)
  console.log(`${profile}: pinned core, official retry executor, bounded MALFORMED_RESPONSE policy PASS`)
}
