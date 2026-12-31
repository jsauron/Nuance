import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { review } from './model.mjs'

// Only the transport contract is evaluated here. These are fictional review
// cases, not model answers or an independent estimate of quality.
const examples = JSON.parse(readFileSync(new URL('./examples.json', import.meta.url), 'utf8'))
const input = examples[0].input
const dummy = 'offline-test-only'
const keep = { action: 'keep', rewrite: '', question: '' }
const rewrite = { ...keep, action: 'rewrite', rewrite: 'Oui, ça me dit bien dimanche 😊' }
const clarify = { ...keep, action: 'clarify', question: 'Tu souhaites maintenir ta limite ?' }
const failed = { name: 'Error', message: 'model_unavailable' }

function vendor(answer) {
  const text = typeof answer === 'string' ? answer : JSON.stringify(answer)
  return {
    model: 'gpt-5.4-mini-2026-03-17',
    status: 'completed',
    output: [{
      type: 'message', role: 'assistant', status: 'completed',
      content: [{ type: 'output_text', text }],
    }],
  }
}

test('un seul appel sans conservation, outil, suivi de redirection ou étiquette', async t => {
  const network = t.mock.method(globalThis, 'fetch', async () => Response.json(vendor(keep)))
  assert.deepEqual(examples.map(c => c.id), Array.from({ length: 16 }, (_, i) => i + 1))
  for (const i of [0, 2, 4]) {
    const a = examples[i], b = examples[i + 1]
    assert.deepEqual({ ...a.input, received: b.input.received }, b.input)
    assert.notEqual(a.input.received, b.input.received)
    assert.notEqual(a.expected, b.expected)
  }
  for (const item of examples) {
    const { input, expected } = item
    assert.ok(['keep', 'pause', 'clarify', 'rewrite'].includes(expected))
    assert.deepEqual(await review(input, dummy), keep)
    const [url, request] = network.mock.calls.at(-1).arguments
    assert.equal(url, 'https://api.openai.com/v1/responses')
    assert.equal(request.headers.Authorization, 'Bearer ' + dummy)
    assert.equal(request.method, 'POST')
    assert.equal(request.redirect, 'error')
    assert.equal(request.cache, 'no-store')
    assert.ok(request.signal instanceof AbortSignal)
    const body = JSON.parse(request.body)
    assert.equal(body.model, 'gpt-5.4-mini-2026-03-17')
    assert.equal(body.store, false)
    assert.equal(body.max_output_tokens, 240)
    assert.equal(body.reasoning.effort, 'none')
    assert.equal(body.text.format.strict, true)
    assert.equal(body.text.format.schema.additionalProperties, false)
    assert.deepEqual(body.text.format.schema.required, ['action', 'rewrite', 'question'])
    for (const name of ['tools', 'metadata', 'user', 'conversation', 'previous_response_id']) {
      assert.ok(!(name in body))
    }
    assert.deepEqual(JSON.parse(body.input), input)
    assert.ok(!body.instructions.includes(input.draft))
    assert.ok(!request.body.includes(dummy))
  }
  assert.equal(network.mock.callCount(), examples.length)
  const prompts = network.mock.calls.map(call => JSON.parse(call.arguments[1].body).instructions)
  assert.equal(new Set(prompts).size, 1)
})

test('quatre choix distincts, chacun avec un seul champ de texte au plus', async t => {
  let answer
  t.mock.method(globalThis, 'fetch', async () => Response.json(vendor(answer)))
  for (answer of [keep, { ...keep, action: 'pause' }, rewrite, clarify,
    { ...rewrite, rewrite: 'J’ai dit "oui" 👩‍💻' }]) {
    assert.deepEqual(await review(input, dummy), answer)
  }
})

test('un champ supplémentaire, entrée invalide ou annulation initiale interdit tout appel', async t => {
  const network = t.mock.method(globalThis, 'fetch', async () => { throw new Error('unexpected') })
  for (const value of [
    {}, { ...input, draft: '  ' }, { ...input, draft: '\uD800' },
    { ...input, received: [] }, { ...input, turns: [] }, examples[0],
    { ...input, draft: dummy }, { ...input, relation: null },
    { ...input, draft: '💡'.repeat(513) },
    { ...input, draft: 'a'.repeat(1700), received: 'b'.repeat(1600) },
    { ...input, draft: '\n'.repeat(2048) + 'b' },
    { ...input, draft: 'b' + '\u0000'.repeat(690) },
  ]) {
    await assert.rejects(review(value, dummy), failed)
  }
  await assert.rejects(review(input, ''), failed)
  await assert.rejects(review(input, dummy + '\n'), failed)
  await assert.rejects(review(input, dummy, AbortSignal.abort('marqueur fictif')), failed)
  assert.equal(network.mock.callCount(), 0)
})

test('une question, un refus et une réponse mal formée ne deviennent jamais une variante', async t => {
  let answer
  t.mock.method(globalThis, 'fetch', async () => Response.json(vendor(answer)))
  for (answer of [
    '{', '{"action":"pause","action":"keep","rewrite":"","question":""}',
    { ...keep, action: 'unknown' }, { ...keep, action: 'rewrite' },
    { ...keep, action: 'clarify' }, { ...rewrite, question: clarify.question },
    { ...rewrite, rewrite: ' ' }, { ...rewrite, action: 'pause' },
    { ...rewrite, action: 'keep' }, { ...keep, question: 'Pourquoi ?' },
    { ...rewrite, rewrite: '\uD800' }, { ...rewrite, rewrite: '\u202Evirgule' },
    { ...rewrite, rewrite: 'Ce\ntexte' }, { ...rewrite, rewrite: 'x'.repeat(681) },
    { ...rewrite, rewrite: dummy }, { ...rewrite, explanation: 'inutile' },
    { ...clarify, question: 'Deux ? Questions ?' }, { ...clarify, question: 'Sans question' },
    { ...clarify, question: 'x'.repeat(160) + '?' }, { ...clarify, question: '123 ?' },
    { action: 'keep' }, { ...keep, rewrite: null },
  ]) {
    await assert.rejects(review(input, dummy), failed)
  }
})

test('les erreurs du fournisseur restent opaques, sans seconde tentative', async t => {
  const base = vendor(keep)
  const [message] = base.output
  const malformed = [
    { ...base, status: 'incomplete' }, { ...base, error: { message: 'fictif' } },
    { ...base, model: 'autre' }, { ...base, output: [] }, { ...base, output: [message, message] },
    ...[{ role: 'user' }, { content: [] }, { status: 'incomplete' }, { type: 'tool' },
      { content: [{ type: 'refusal', text: message.content[0].text }] }]
      .map(patch => ({ ...base, output: [{ ...message, ...patch }] })),
  ]
  let response
  const network = t.mock.method(globalThis, 'fetch', async () => response)
  const faults = [
    ...malformed.map(v => Response.json(v)),
    new Response('{'), new Response(new Uint8Array([255])), new Response(null, { status: 204 }),
    new Response('x'.repeat(65537)), new Response('x', { headers: { 'Content-Length': '65537' } }),
    ...[307, 401, 429, 500].map(status => new Response(dummy, { status })),
  ]
  for (response of faults) await assert.rejects(review(input, dummy), failed)
  network.mock.mockImplementation(async () => { throw new Error(dummy) })
  await assert.rejects(review(input, dummy), error => {
    assert.equal(error.message, failed.message)
    assert.ok(!error.stack.includes(dummy))
    assert.equal(error.cause, undefined)
    return true
  })
  assert.equal(network.mock.callCount(), faults.length + 1)
})

test('réponse reçue après annulation ignorée même si le transport répond', async t => {
  const abort = new AbortController()
  const network = t.mock.method(globalThis, 'fetch', async () => {
    abort.abort('session terminée')
    return Response.json(vendor(rewrite))
  })
  await assert.rejects(review(input, dummy, abort.signal), failed)
  assert.equal(network.mock.callCount(), 1)
  assert.ok(network.mock.calls[0].arguments[1].signal.aborted)
})
