import { spawnSync } from 'node:child_process'
import { createHash, randomBytes, timingSafeEqual, X509Certificate } from 'node:crypto'
import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { isIPv4 } from 'node:net'
import { homedir, tmpdir } from 'node:os'
import { join } from 'node:path'
import { createServer } from 'node:tls'
import { acceptsInput, reserve } from './limits.mjs'
import { review } from './model.mjs'

const PORT = 48937
const FOUR_HOURS = 4 * 3600
const UUID = /^[0-9A-F]{8}(?:-[0-9A-F]{4}){3}-[0-9A-F]{12}$/
const DEFAULT_DIR = join(homedir(), 'Library', 'Application Support', 'NuanceRelay')

function privateHost(host) {
  return isIPv4(host) && /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(host)
}

// macOS provides LibreSSL. A private working directory and fixed executable
// avoid shell expansion, inherited OpenSSL configuration and command-line keys.
function identity(host) {
  const dir = mkdtempSync(join(tmpdir(), 'nuance-cert-'))
  const run = args => {
    const child = spawnSync('/usr/bin/openssl', args, {
      cwd: dir, env: { PATH: '/usr/bin:/bin' }, stdio: 'ignore', timeout: 5000,
    })
    if (child.status !== 0) throw new Error('certificate')
  }
  try {
    chmodSync(dir, 0o700)
    writeFileSync(join(dir, 'request.cnf'), [
      '[req]', 'distinguished_name=dn', 'x509_extensions=server', '[dn]', '[server]',
      'basicConstraints=critical,CA:FALSE', 'extendedKeyUsage=serverAuth',
      'keyUsage=critical,digitalSignature', 'subjectAltName=IP:' + host, '',
    ].join('\n'), { mode: 0o600 })
    run(['ecparam', '-name', 'prime256v1', '-genkey', '-noout', '-out', 'key'])
    run(['req', '-config', 'request.cnf', '-new', '-batch', '-x509', '-days', '1',
      '-sha256', '-key', 'key', '-subj', '/CN=Nuance', '-out', 'cert'])
    const cert = readFileSync(join(dir, 'cert'))
    const pin = createHash('sha256').update(new X509Certificate(cert).raw).digest('hex')
    return { cert, pin, key: readFileSync(join(dir, 'key')) }
  } finally {
    rmSync(dir, { recursive: true, force: true })
  }
}

function authenticated(frame, token) {
  const text = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(frame)
  const data = JSON.parse(text)
  if (typeof data?.token !== 'string' || !/^[0-9a-f]{64}$/.test(data.token)
    || !timingSafeEqual(Buffer.from(data.token, 'hex'), token)
    || typeof data.id !== 'string' || !UUID.test(data.id)) return null
  // Exactly three keys plus two string values and four input string pairs.
  // Extra or duplicate keys are invalid even if JSON.parse retained the last.
  const strings = text.match(/"(?:[^"\\]|\\.)*"/gu)
  const valid = Object.keys(data).length === 3 && strings?.length === 13 && acceptsInput(data.input)
  return { id: data.id, input: valid ? data.input : null }
}

function receive(socket, token, run, live) {
  const controller = new AbortController()
  const timer = setTimeout(() => socket.destroy(), 3500)
  const cancel = () => {
    clearTimeout(timer)
    controller.abort()
  }
  socket.on('error', () => socket.destroy())
  socket.once('close', cancel)
  socket.once('end', cancel)
  const chunks = []
  let size = 0
  let dispatched = false
  socket.on('data', chunk => {
    size += chunk.length
    if (dispatched || size > 4096 || !live()) return socket.destroy()
    chunks.push(chunk)
    const lf = chunk.indexOf(10)
    if (lf < 0) return
    if (lf !== chunk.length - 1) return socket.destroy()
    dispatched = true
    clearTimeout(timer)
    let request
    try {
      request = authenticated(Buffer.concat(chunks).subarray(0, -1), token)
    } catch {
      return socket.destroy()
    } finally {
      chunks.length = 0
    }
    if (!request) return socket.destroy()
    socket.setTimeout(11_000, () => socket.destroy())
    run(request, controller.signal).then(answer => {
      if (controller.signal.aborted || !live() || socket.destroyed) return socket.destroy()
      socket.end(JSON.stringify(answer) + '\n')
    }).catch(() => socket.destroy())
  })
}

export async function startRelay({ host, apiKey, reviewFn = review, quotaDir = DEFAULT_DIR,
  ttlSeconds = FOUR_HOURS }) {
  const loopback = host === '127.0.0.1' && reviewFn !== review && quotaDir !== DEFAULT_DIR
  if ((!loopback && !privateHost(host)) || !Number.isInteger(ttlSeconds)
    || ttlSeconds < 1 || ttlSeconds > FOUR_HOURS
    || typeof apiKey !== 'string' || !/^[\x21-\x7e]+$/.test(apiKey)) throw new Error('configuration')
  const token = randomBytes(32)
  const { cert, key, pin } = identity(host)
  const expiry = Math.floor(Date.now() / 1000) + ttlSeconds
  const deadline = performance.now() + ttlSeconds * 1000
  const sockets = new Set()
  const seen = new Set()
  let busy = false
  let closing
  const live = () => !closing && Date.now() < expiry * 1000 && performance.now() < deadline

  async function run({ id, input }, signal) {
    if (!live() || seen.has(id) || seen.size >= 1024) return { id, error: 'invalid' }
    seen.add(id)
    if (!input) return { id, error: 'invalid' }
    if (busy || !reserve(quotaDir)) return { id, error: 'limit' }
    busy = true
    try {
      signal.throwIfAborted()
      const { action, rewrite, question } = await reviewFn(input, apiKey, signal)
      return { id, action, rewrite, question }
    } catch {
      return { id, error: 'model' }
    } finally {
      busy = false
    }
  }

  let server
  try {
    server = createServer({ key, cert, minVersion: 'TLSv1.3', maxVersion: 'TLSv1.3',
      handshakeTimeout: 3000 }, socket => {
      if (!live()) return socket.destroy()
      receive(socket, token, run, live)
    })
  } finally {
    key.fill(0)
  }
  server.maxConnections = 12
  server.on('connection', socket => {
    const peer = socket.remoteAddress
    if (loopback ? peer !== host : !privateHost(peer)) return socket.destroy()
    sockets.add(socket)
    socket.once('close', () => sockets.delete(socket))
  })
  await new Promise((resolve, reject) => {
    const failed = () => reject(new Error('listen'))
    server.once('error', failed)
    server.listen({ host, port: PORT, exclusive: true }, () => {
      server.off('error', failed)
      resolve()
    })
  })
  const timer = setTimeout(close, Math.max(0, expiry * 1000 - Date.now()))
  function close() {
    if (closing) return closing
    clearTimeout(timer)
    apiKey = ''
    token.fill(0)
    seen.clear()
    closing = new Promise(resolve => server.close(() => resolve()))
    for (const socket of sockets) socket.destroy()
    return closing
  }
  server.on('error', close)
  return { ticket: ['nuance-mac', host, expiry, pin, token.toString('hex')].join(':'), close }
}
