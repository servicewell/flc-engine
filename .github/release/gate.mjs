// Run on a hosted runner before staging and again after environment review.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync, readdirSync, lstatSync, appendFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const repository = 'servicewell/flc-engine'
const branch = 'public/main'
const environment = 'nuget-production'
export const products = new Map([
  ['engine', 'Servicewell.Fhir.Liquid.Converter.1.0.0.nupkg'],
  ['cli', 'Servicewell.Fhir.Liquid.Converter.Tool.1.0.0.nupkg']
])
const digest = value => typeof value === 'string' && /^[a-f0-9]{64}$/.test(value)
const reference = value => typeof value === 'string' && /^[A-Za-z0-9][A-Za-z0-9._/-]{2,99}$/.test(value)
const hash = data => createHash('sha256').update(data).digest('hex')

export async function authorize(env, phase, api) {
  assert(['stage', 'publish'].includes(phase) && products.has(env.TARGET), 'Unknown release request')
  const file = products.get(env.TARGET)
  const ref = 'refs/heads/' + branch
  assert(env.GITHUB_EVENT_NAME === 'workflow_dispatch' && env.GITHUB_RUN_ATTEMPT === '1' &&
    env.GITHUB_REPOSITORY === repository && env.GITHUB_REPOSITORY_ID === '955358551' &&
    env.GITHUB_REPOSITORY_OWNER_ID === '90608236' && env.GITHUB_REF === ref &&
    env.GITHUB_REF_PROTECTED?.toLowerCase() === 'true' && /^[a-f0-9]{40}$/.test(env.GITHUB_SHA) &&
    env.GITHUB_WORKFLOW_REF === repository + '/.github/workflows/publish.yml@' + ref &&
    env.GITHUB_WORKFLOW_SHA === env.GITHUB_SHA, 'Use a fresh dispatch on the protected release branch')

  const record = JSON.parse(env.FLC_RELEASE || '{}')
  assert(/^[a-zA-Z0-9_.-]+$/.test(env.NUGET_USER || ''), 'Set the NuGet policy creator profile name')
  assert(record.owner === 'servicewell' && record.file === file && record.sha === env.GITHUB_SHA &&
    reference(record.rights) && reference(record.release) && record.rights !== record.release,
    'Missing exact revision, rights-holder clearance or separate release authorization')

  const keys = env.TARGET === 'engine' ? ['engineNet10', 'engineNet8'] : ['cli', 'engineNet10']
  assert.deepEqual(Object.keys(record.components ?? {}).sort(), keys, 'Wrong component set')
  assert(keys.every(key => digest(record.components[key])), 'Missing component SHA-256')
  const baseline = hash(readFileSync(new URL('./reference-baseline.json', import.meta.url)))
  assert(record.baselineSha256 === baseline && reference(record.baselineReview) &&
    ![record.rights, record.release].includes(record.baselineReview), 'Missing separate review of this baseline')

  const head = await api('/branches/' + encodeURIComponent(branch))
  assert(head.protected === true && head.commit.sha === record.sha, 'Protected branch moved')
  const runs = await api('/actions/workflows/release-verify.yml/runs?event=workflow_dispatch&branch=' +
    encodeURIComponent(branch) + '&head_sha=' + record.sha + '&per_page=1')
  const ci = runs.workflow_runs[0]
  assert(ci?.status === 'completed' && ci.conclusion === 'success' && Number.isSafeInteger(ci.id) && ci.head_sha === record.sha && ci.head_branch === branch &&
    ci.event === 'workflow_dispatch' && ci.path === '.github/workflows/release-verify.yml',
    'Release verification must pass on this exact revision')
  const result = await api('/actions/runs/' + ci.id + '/jobs?filter=latest&per_page=100')
  const expected = ['ubuntu-latest', 'windows-latest', 'macos-latest'].flatMap(os =>
    ['Engine', 'CLI', 'FHIR', 'Reference'].map(gate => 'Release ' + gate + ' / ' + os))
  assert(result.total_count === expected.length && result.jobs.every(job => job.conclusion === 'success'),
    'Incomplete release verification')
  assert.deepEqual(result.jobs.map(job => job.name).sort(), expected.sort(), 'Missing required release job')

  // Referencing a missing environment directly in a job can silently create it without rules.
  const path = '/environments/' + environment
  const protection = await api(path)
  assert(protection.name === environment && Number.isSafeInteger(protection.id) &&
    protection.can_admins_bypass === false && protection.deployment_branch_policy?.custom_branch_policies === true &&
    protection.protection_rules.some(rule => rule.type === 'required_reviewers' &&
      rule.prevent_self_review === true && rule.reviewers.some(r => ['User', 'Team'].includes(r.type))),
    'Required reviewers, no self-approval, no admin bypass and selected branches are mandatory')
  const policies = await api(path + '/deployment-branch-policies')
  assert(policies.total_count === 1 && policies.branch_policies[0].name === branch &&
    policies.branch_policies[0].type === 'branch', 'Allow only the protected release branch')

  if (phase === 'publish') {
    assert(digest(env.SHA256) && env.ENVIRONMENT_ID === String(protection.id), 'Review target changed')
    const approvals = await api('/actions/runs/' + env.GITHUB_RUN_ID + '/approvals')
    assert(approvals.some(review => review.state === 'approved' && review.user?.type === 'User' &&
      review.user.login && ![env.GITHUB_ACTOR, env.GITHUB_TRIGGERING_ACTOR].some(actor =>
        actor.toLowerCase() === review.user.login.toLowerCase()) &&
      review.environments.some(e => e.id === protection.id && e.name === environment) &&
      review.comment?.trim() === 'approve ' + file + ' ' + env.SHA256),
      'Independent approval for the exact artifact is mandatory')
  }
  return { file, environmentId: protection.id }
}

export function checkDownload(folder, file, expected) {
  const path = resolve(folder, file)
  assert.deepEqual(readdirSync(folder), [file], 'Expected only the approved archive')
  assert(lstatSync(path).isFile() && digest(expected) && hash(readFileSync(path)) === expected,
    'Artifact checksum mismatch')
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const phase = process.argv[2]
  const { file, environmentId } = await authorize(process.env, phase, async path => {
    const response = await fetch('https://api.github.com/repos/' + repository + path, {
      headers: { Authorization: 'Bearer ' + process.env.GH_TOKEN },
      redirect: 'error', signal: AbortSignal.timeout(30000)
    })
    assert(response.ok, 'Cannot verify ' + path + ' (HTTP ' + response.status + ')')
    return response.json()
  })
  if (phase === 'stage') {
    appendFileSync(process.env.GITHUB_OUTPUT, 'file=' + file + '\nenvironment_id=' + environmentId + '\n')
  } else {
    checkDownload('verified', file, process.env.SHA256)
    appendFileSync(process.env.GITHUB_OUTPUT, 'file=' + file + '\n')
  }
}
