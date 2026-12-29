// Checks of the auditors' workflow with every agent stubbed: a missing answer is never a clean one, and
// the refuter's verdicts reach the right finding. Run: node --test tooling/tests/auditors.test.mjs.

import assert from 'node:assert/strict'
import { existsSync, readFileSync } from 'node:fs'
import test from 'node:test'

const SOURCE = readFileSync(new URL('../../.agents/skills/auditors/auditors.js', import.meta.url), 'utf8').replace(/^export const meta/m, 'const meta')
const AsyncFunction = (async () => {}).constructor

const finding = (title, severity = 'medium') => ({ title, where: 'src/core.jl:1', cause: '', scenario: 's', severity, pre_existing: false, proven: true })
const verdict = (number, more = {}) => ({ number, verdict: 'confirmed', severity: 'medium', reason: 'r', ...more })

async function run(args, reply) {
  const prompts = {}
  const agent = async (prompt, { label }) => {
    prompts[label] = prompt
    const answer = reply(label)
    if (answer instanceof Error) throw answer
    return answer
  }
  const parallel = (tasks) => Promise.all(tasks.map((t) => t().catch(() => null)))
  const result = await new AsyncFunction('args', 'agent', 'parallel', 'phase', 'log', SOURCE)(args, agent, parallel, () => {}, () => {})
  return { ...result, prompts }
}

const ARGS = { brief: '/tmp/b.json', target: 'PR #1', round: 1, follow: [], auditors: [['p/2-numbers.md'], ['p/3-docs.md']] }

test('no findings need no refuter, and arguments can come as text', async () => {
  const r = await run(JSON.stringify(ARGS), () => ({ findings: [], not_covered: [] }))
  assert.deepEqual([r.findings, r.missing], [[], []])
  assert.deepEqual(Object.keys(r.prompts), ['2-numbers', '3-docs'])
})

test('one refuter judges the findings of every auditor', async () => {
  const r = await run(ARGS, (label) => {
    if (!label.startsWith('refute')) return { findings: [finding(label)], not_covered: [] }
    return { judged: [verdict(2, { verdict: 'refuted' }), verdict(1, { severity: 'high' })] }
  })
  assert.deepEqual(r.findings.map((f) => [f.title, f.verdict, f.severity]), [
    ['2-numbers', 'confirmed', 'medium'], // a refuter never raises a severity
    ['3-docs', 'refuted', 'medium'],
  ])
})

test('findings with one root cause are one, even when each names the other', async () => {
  const r = await run(ARGS, (label) => (label.startsWith('refute')
    ? { judged: [verdict(1, { duplicate_of: '#2' }), verdict(2, { duplicate_of: '#1' })] }
    : { findings: [finding(label)], not_covered: [] }))
  assert.equal(r.findings.length, 1)
})

test('an agent that died is missing, and what it left unjudged stays to check', async () => {
  const r = await run({ ...ARGS, round: 2, follow: ['A1'] }, (label) => {
    if (label === '2-numbers') return { findings: [finding('x')], not_covered: [] }
    return label === '3-docs' ? null : new Error('died')
  })
  assert.deepEqual(r.missing, ['3-docs', 'follow up', 'refuter'])
  assert.equal(r.findings[0].verdict, 'unsettled')
})

test('a later round follows the pending items and says where to look', async () => {
  const r = await run({ ...ARGS, round: 2, follow: ['A1', 'A3'], auditors: [['p/1-request.md']] }, (label) => (label === 'follow up'
    ? { followed: [{ id: 'A1', status: 'fixed', settled: false, note: 'n' }] }
    : { findings: [], not_covered: [] }))
  assert.equal(r.followed[0].status, 'fixed')
  assert.match(r.prompts['follow up'], /A1, A3/)
  assert.match(r.prompts['1-request'], /Look only at the diff/)
})

test('the first round reads each profile twice, and a profile is missing only when both reads died', async () => {
  const r = await run({ ...ARGS, passes: 2 }, (label) => (label === '2-numbers (read 2)' || label.startsWith('3-docs')
    ? new Error('died')
    : { findings: [], not_covered: [] }))
  assert.deepEqual(Object.keys(r.prompts), ['2-numbers (read 1)', '2-numbers (read 2)', '3-docs (read 1)', '3-docs (read 2)'])
  assert.match(r.prompts['2-numbers (read 1)'], /Another auditor reads the same change/)
  assert.deepEqual(r.missing, ['3-docs'])
})

test('the manual links every profile and the profiles exist', () => {
  const skill = readFileSync(new URL('../../.agents/skills/auditors/SKILL.md', import.meta.url), 'utf8')
  const links = [...skill.matchAll(/\]\((profiles\/[^)]+)\)/g)].map((m) => m[1])
  assert.equal(links.length, 3)
  for (const l of links) assert.ok(existsSync(new URL(`../../.agents/skills/auditors/${l}`, import.meta.url)), l)
})
