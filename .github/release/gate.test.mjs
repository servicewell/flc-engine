import test from 'node:test'
import assert from 'node:assert/strict'
import { mkdtempSync, writeFileSync, unlinkSync, rmdirSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { createHash } from 'node:crypto'
import { authorize, checkDownload } from './gate.mjs'

const sha = 'a'.repeat(40)
const hash = 'b'.repeat(64)
const branch = 'public/main'
const name = 'nuget-production'
const file = 'Servicewell.FLC.Engine.1.0.0.nupkg'

function fixture() {
  const env = {
    TARGET: 'engine', GITHUB_SHA: sha, GITHUB_REF: 'refs/heads/' + branch, GITHUB_REF_PROTECTED: 'true',
    GITHUB_EVENT_NAME: 'workflow_dispatch', GITHUB_RUN_ATTEMPT: '1', GITHUB_RUN_ID: '88',
    GITHUB_WORKFLOW_REF: 'servicewell/flc-engine/.github/workflows/publish.yml@refs/heads/' + branch,
    GITHUB_WORKFLOW_SHA: sha, GITHUB_REPOSITORY: 'servicewell/flc-engine', GITHUB_REPOSITORY_ID: '955358551',
    GITHUB_REPOSITORY_OWNER_ID: '90608236', GITHUB_ACTOR: 'dispatcher', GITHUB_TRIGGERING_ACTOR: 'trigger',
    ENVIRONMENT_ID: '42', SHA256: hash, NUGET_USER: 'policy-creator'
  }
  const record = { owner: 'servicewell', sha, file, rights: 'rights-1', release: 'decision-2',
    components: { engineNet10: hash, engineNet8: hash },
    baselineReview: 'review-3', baselineSha256: 'dc6021c3b29eb8e6c463d5d1cd14a2013a03c9dd2ea0dcc6638785399cc92ee5' }
  const rule = { type: 'required_reviewers', prevent_self_review: true, reviewers: [{ type: 'Team' }] }
  const protection = { name, id: 42, can_admins_bypass: false, protection_rules: [rule],
    deployment_branch_policy: { custom_branch_policies: true } }
  const policy = { total_count: 1, branch_policies: [{ name: branch, type: 'branch' }] }
  const ci = { id: 33, status: 'completed', conclusion: 'success', head_sha: sha, head_branch: branch, event: 'workflow_dispatch',
    path: '.github/workflows/release-verify.yml' }
  const review = { state: 'approved', user: { type: 'User', login: 'reviewer' },
    environments: [{ id: 42, name }], comment: 'approve ' + file + ' ' + hash }
  const head = { protected: true, commit: { sha } }
  const jobList = { total_count: 12, jobs: ['ubuntu-latest', 'windows-latest', 'macos-latest'].flatMap(os =>
    ['Engine', 'CLI', 'FHIR', 'Reference'].map(gate => ({ name: 'Release ' + gate + ' / ' + os, conclusion: 'success' }))) }
  const api = async path => {
    if (path === '/actions/runs/33/jobs?filter=latest&per_page=100') return jobList
    if (path === '/branches/' + encodeURIComponent(branch)) return head
    if (path.startsWith('/actions/workflows/release-verify.yml/runs?')) return { workflow_runs: [ci] }
    if (path === '/environments/' + name) return protection
    if (path === '/environments/' + name + '/deployment-branch-policies') return policy
    if (path === '/actions/runs/88/approvals') return [review]
    throw Error('Unexpected API request')
  }
  async function run(phase = 'publish') {
    return authorize({ ...env, FLC_RELEASE: JSON.stringify(record) }, phase, api)
  }
  return { env, record, rule, protection, policy, ci, review, head, jobList, run }
}

test('independent approval is required only after staging', async () => {
  const f = fixture()
  assert.deepEqual(await f.run(), { file, environmentId: 42 })
  f.review.state = 'rejected'
  assert.equal((await f.run('stage')).file, file)
  await assert.rejects(f.run())
})

test('CLI needs its own record and embedded Engine, independent of NuGet availability', async () => {
  const f = fixture()
  f.env.TARGET = 'cli'
  await assert.rejects(f.run('stage'))
  f.record.file = 'Servicewell.FLC.Cli.1.0.0.nupkg'
  await assert.rejects(f.run('stage'))
  f.record.components = { engineNet10: hash, cli: hash }
  assert.equal((await f.run('stage')).file, f.record.file)
  f.review.comment = 'approve ' + f.record.file + ' ' + hash
  assert.equal((await f.run()).file, f.record.file)
  delete f.record.components.engineNet10
  await assert.rejects(f.run())
})

for (const [target, legacyId] of [['engine', 'Servicewell.Fhir.Liquid.Converter'], ['cli', 'Servicewell.Fhir.Liquid.Converter.Tool']]) {
  test(target + ' rejects legacy package approvals before staging', async () => {
    const f = fixture()
    f.env.TARGET = target
    f.record.file = legacyId + '.1.0.0.nupkg'
    if (target === 'cli') f.record.components = { engineNet10: hash, cli: hash }
    await assert.rejects(f.run('stage'), /Missing exact revision/)
  })
}

for (const [reason, change] of Object.entries({
  'verification mode': f => { f.env.TARGET = 'verify' },
  'other repository': f => { f.env.GITHUB_REPOSITORY_ID = '0' },
  'wrong workflow': f => { f.env.GITHUB_WORKFLOW_REF += 'x' },
  'rerun': f => { f.env.GITHUB_RUN_ATTEMPT = '2' },
  'tag': f => { f.env.GITHUB_REF = 'refs/tags/v1' },
  'unprotected branch': f => { f.head.protected = false },
  'branch moved': f => { f.head.commit.sha = '0'.repeat(40) },
  'different revision': f => { f.record.sha = '0'.repeat(40) },
  'wrong product': f => { f.record.file += '.extra' },
  'missing rights': f => { delete f.record.rights },
  'missing release decision': f => { delete f.record.release },
  'unapproved Engine': f => { delete f.record.components.engineNet10 },
  'invalid component digest': f => { f.record.components.engineNet10 = 'unknown' },
  'extra component': f => { f.record.components.mcp = hash },
  'same rights and release record': f => { f.record.rights = f.record.release },
  'missing baseline review': f => { delete f.record.baselineReview },
  'reused baseline review': f => { f.record.baselineReview = f.record.rights },
  'different baseline': f => { f.record.baselineSha256 = hash },
  'missing net8': f => { delete f.record.components.engineNet8 },
  'full verification substituted': f => { f.ci.path = '.github/workflows/' + 'verify.yml' },
  'PR verification': f => { f.ci.event = 'pull_request' },
  'wrong verification branch': f => { f.ci.head_branch = 'other' },
  'skipped job': f => { f.jobList.jobs[0].conclusion = 'skipped' },
  'missing job': f => { f.jobList.jobs.pop() },
  'incomplete jobs page': f => { f.jobList.total_count++ },
  'failed CI': f => { f.ci.conclusion = 'failure' },
  'CI on different SHA': f => { f.ci.head_sha = 'different' },
  'unavailable reviewer protection': f => { f.protection.protection_rules = [] },
  'no reviewers': f => { f.rule.reviewers = [] },
  'admin bypass': f => { f.protection.can_admins_bypass = true },
  'self-review enabled': f => { f.rule.prevent_self_review = false },
  'open deployment branches': f => { f.protection.deployment_branch_policy = null },
  'additional deployment ref': f => { f.policy.total_count++ },
  'tag matches branch': f => { f.policy.branch_policies[0].type = 'tag' },
  'missing NuGet profile': f => { delete f.env.NUGET_USER },
  'environment replaced': f => { f.env.ENVIRONMENT_ID = '1' },
  'wrong deployment approval': f => { f.review.environments[0].id = 0 },
  'dispatcher approval': f => { f.review.user.login = 'DISPATCHER' },
  'trigger approval': f => { f.review.user.login = 'trigger' },
  'bot approval': f => { f.review.user.type = 'Bot' },
  'wrong digest': f => { f.env.SHA256 = 'f'.repeat(64) }
})) {
  test('reject ' + reason, async () => {
    const f = fixture()
    change(f)
    await assert.rejects(f.run())
  })
}

test('download must contain exactly the approved bytes', t => {
  const folder = mkdtempSync(join(tmpdir(), 'flc-download-'))
  t.after(() => rmdirSync(folder))
  const path = join(folder, file)
  const expected = createHash('sha256').update('ok').digest('hex')
  try {
    writeFileSync(path, 'ok')
    checkDownload(folder, file, expected)
    writeFileSync(path + '.extra', 'extra')
    assert.throws(() => checkDownload(folder, file, expected))
    unlinkSync(path + '.extra')
    writeFileSync(path, 'tampered')
    assert.throws(() => checkDownload(folder, file, expected))
  } finally { unlinkSync(path) }
})
