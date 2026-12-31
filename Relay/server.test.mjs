import assert from 'node:assert/strict'
import { createHash, randomUUID, X509Certificate } from 'node:crypto'
import { mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { test } from 'node:test'
import { connect } from 'node:tls'
import { setTimeout as sleep } from 'node:timers/promises'
import { acceptsInput, reserve } from './limits.mjs'
import { startRelay } from './server.mjs'

const host = '127.0.0.1'
const port = 48937
const apiKey = 'test-only-offline'
const input = { draft: 'Brouillon fictif été 👩‍💻', received: '', relation: 'Travail', intention: '' }
const keep = { action: 'keep', rewrite: '', question: '' }
const id = () => randomUUID().toUpperCase()

function directory(t) {
  const dir = mkdtempSync(join(tmpdir(), 'nuance-quota-test-'))
  t.after(() => rmSync(dir, { recursive: true, force: true }))
  return dir
}

async function launch(t, reviewFn, options = {}) {
  const quotaDir = directory(t)
  const { ticket, close } = await startRelay({ host, apiKey, reviewFn, quotaDir, ...options })
  t.after(close)
  const [name, address, expiry, pin, token] = ticket.split(':')
  assert.equal(name, 'nuance-mac')
  assert.equal(address, host)
  assert.ok(Number(expiry) <= Date.now() / 1000 + 4 * 3600)
  assert.ok(/^[a-f0-9]{64}$/.test(pin) && /^[a-f0-9]{64}$/.test(token))
  return { close, quotaDir, pin, packet: (value = input) => ({ token, id: id(), input: value }) }
}

function dial(pin) {
  // The disposable test certificate has no public issuer. Check its exact DER
  // against the ticket before writing any bytes, as the keyboard must do.
  return new Promise((resolve, reject) => {
    const socket = connect({ host, port, minVersion: 'TLSv1.3', rejectUnauthorized: false })
    socket.setTimeout(4000, () => socket.destroy(new Error('timeout')))
    socket.once('error', reject)
    socket.once('secureConnect', () => {
      const cert = new X509Certificate(socket.getPeerCertificate().raw)
      if (createHash('sha256').update(cert.raw).digest('hex') !== pin
          || cert.publicKey.asymmetricKeyDetails.namedCurve !== 'prime256v1'
          || cert.checkIP(host) !== host || socket.getProtocol() !== 'TLSv1.3') {
        socket.destroy()
        return reject(new Error('invalid certificate'))
      }
      resolve(socket)
    })
  })
}

async function exchange(pin, request, split = false) {
  const socket = await dial(pin)
  const bytes = Buffer.isBuffer(request) ? request : Buffer.from(JSON.stringify(request) + '\n')
  const result = new Promise((resolve, reject) => {
    const chunks = []
    socket.on('data', chunk => chunks.push(chunk))
    socket.on('error', e => { if (e.code !== 'ECONNRESET') reject(e) })
    socket.once('close', () => resolve(Buffer.concat(chunks).toString('utf8')))
  })
  if (split) {
    const cut = bytes.indexOf('👩') + 1
    socket.write(bytes.subarray(0, cut))
    await sleep(5)
    socket.write(bytes.subarray(cut))
  } else {
    socket.write(bytes)
  }
  const line = await result
  if (!line) return null
  assert.ok(/^[^\n]+\n$/.test(line))
  return JSON.parse(line)
}

test('seule une adresse privée explicite est permise en production', async () => {
  for (const address of [host, '::1', '0.0.0.0', '172.32.0.1', 'localhost', '10.x', '192.0.2.3']) {
    await assert.rejects(startRelay({ host: address, apiKey }), /configuration/)
  }
  await assert.rejects(startRelay({ host: '10.0.0.1', apiKey, ttlSeconds: 14401 }), /configuration/)
})

test('les marqueurs sensibles bloquent le brouillon et le reçu avant appel', () => {
  const examples = JSON.parse(readFileSync(new URL('./examples.json', import.meta.url)))
  for (const item of examples) assert.ok(acceptsInput(item.input), String(item.id))
  for (const word of ['mdp', 'CÔDE', 'clé API', 'IBAN', '１ ２ ３ ４', '1-2-3-4', 'nuance-mac',
    'Mon enfant', 'mot de passe', 'hôpital', 'privé', 'a@b', '\u202Eabc', 'c\u200Dode', 'mon salaire']) {
    assert.equal(acceptsInput({ ...input, draft: word }), false)
    assert.equal(acceptsInput({ ...input, received: word }), false)
  }
  for (const value of [null, {}, { ...input, draft: ' ' }, { ...input, image: '' },
    { ...input, relation: 'Champ libre' }, { ...input, intention: 'Champ libre' },
    { ...input, draft: 'a '.repeat(501) }, { ...input, draft: '💡'.repeat(513) },
    { ...input, draft: '💡'.repeat(420), received: '💡'.repeat(420) }]) {
    assert.equal(acceptsInput(value), false)
  }
})

test('TLS 1.3 avec empreinte unique, refus silencieux sans jeton et sans écriture', async t => {
  let calls = 0
  const { pin, packet, quotaDir } = await launch(t, async () => { calls++; return keep })
  await assert.rejects(dial('0'.repeat(64)), /certificate/)
  for (const data of [
    { ...packet(), token: 'zzz' }, { ...packet(), token: '0'.repeat(64) },
    { ...packet(), id: 'invalid' }, Buffer.from('bad\n'), Buffer.alloc(4097, 32),
    Buffer.from([0xff, 10]), Buffer.from(JSON.stringify(packet()) + '\n{}\n'),
  ]) {
    assert.equal(await exchange(pin, data), null)
  }
  const bad = packet({ ...input, received: 'clé API' })
  assert.deepEqual(await exchange(pin, bad), { id: bad.id, error: 'invalid' })
  const duplicate = packet()
  const bytes = Buffer.from(JSON.stringify(duplicate).replace('"draft":', '"draft":"x","draft":') + '\n')
  assert.deepEqual(await exchange(pin, bytes), { id: duplicate.id, error: 'invalid' })
  assert.deepEqual(readdirSync(quotaDir), [])
  assert.equal(calls, 0)
})

test('une seule ligne, UTF-8 fragmenté, anti-rejeu et quota avant le modèle', async t => {
  const calls = []
  const { pin, packet, quotaDir, close } = await launch(t, async (value, key, signal) => {
    calls.push(value)
    if (key !== apiKey || signal.aborted) throw new Error('invalid')
    return { ...keep, extra: 'ignored' }
  })
  const first = packet()
  assert.deepEqual(await exchange(pin, first, true), { id: first.id, ...keep })
  assert.deepEqual(await exchange(pin, first), { id: first.id, error: 'invalid' })
  for (let i = 1; i <= 4; i++) {
    const next = packet()
    assert.deepEqual(await exchange(pin, next), { id: next.id, ...keep })
  }
  const denied = packet()
  assert.deepEqual(await exchange(pin, denied), { id: denied.id, error: 'limit' })
  assert.deepEqual(calls, Array(5).fill(input))
  assert.deepEqual(readdirSync(quotaDir), ['quota.json'])
  const path = join(quotaDir, 'quota.json')
  assert.equal(statSync(path).mode & 0o077, 0)
  assert.ok(!readFileSync(path, 'utf8').includes('fictif'))
  await close()
  await close()
  const restarted = await launch(t, async () => keep, { quotaDir })
  assert.notEqual(restarted.pin, pin)
  assert.equal(await exchange(restarted.pin, first), null)
  const again = restarted.packet()
  assert.deepEqual(await exchange(restarted.pin, again), { id: again.id, error: 'limit' })
})

test('une génération à la fois, annulation à la déconnexion et erreur opaque', { timeout: 8000 }, async t => {
  const started = Promise.withResolvers()
  const cancelled = Promise.withResolvers()
  let calls = 0
  const { pin, packet } = await launch(t, async (value, key, signal) => {
    calls++
    if (calls > 1) throw new Error(value.draft)
    started.resolve()
    await new Promise(resolve => signal.addEventListener('abort', resolve, { once: true }))
    cancelled.resolve()
    return keep
  })
  const first = await dial(pin)
  first.write(JSON.stringify(packet()) + '\n')
  await started.promise
  const busy = packet()
  assert.deepEqual(await exchange(pin, busy), { id: busy.id, error: 'limit' })
  first.destroy()
  await cancelled.promise
  const failure = packet()
  assert.deepEqual(await exchange(pin, failure), { id: failure.id, error: 'model' })
  assert.equal(calls, 2)
})

test('100 appels au plus par mois UTC, fenêtre glissante et échec fermé', t => {
  const dir = directory(t)
  const start = Date.UTC(2030, 0, 1)
  for (let i = 0; i < 100; i++) assert.ok(reserve(dir, start + 60_000 * i))
  assert.equal(reserve(dir, start + 100 * 60_000), false)
  const next = Date.UTC(2030, 1, 1)
  for (let i = 0; i < 5; i++) assert.ok(reserve(dir, next + i * 500))
  assert.equal(reserve(dir, next + 59_999), false)
  assert.equal(reserve(dir, next + 60_000), true)
  assert.equal(reserve(dir, next + 60_001), false)
  assert.equal(reserve(dir, start), false)
  writeFileSync(join(dir, 'quota.json'), '{}')
  assert.equal(reserve(dir, next + 90_000), false)
})
