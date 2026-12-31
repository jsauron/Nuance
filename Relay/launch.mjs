import { execFileSync, spawn } from 'node:child_process'
import { isIPv4 } from 'node:net'
import { fileURLToPath } from 'node:url'
import { startRelay } from './server.mjs'

const env = { PATH: '/usr/bin:/bin:/usr/sbin:/sbin', HOME: process.env.HOME, TMPDIR: process.env.TMPDIR || '/tmp' }

function read(command, args, timeout = 5000) {
  return execFileSync(command, args, { env, timeout, maxBuffer: 32 * 1024, stdio: ['ignore', 'pipe', 'ignore'] })
}

function wifiAddress() {
  const devices = read('/usr/sbin/networksetup', ['-listallhardwareports']).toString()
  const wifi = devices.match(/:\s*(?:Wi-Fi|AirPort)\s*\n[^:\n]+:\s*(en\d+)\s*$/im)
  if (!wifi) throw new Error()
  const host = read('/usr/sbin/ipconfig', ['getifaddr', wifi[1]]).toString().trim()
  if (!isIPv4(host) || !/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(host)) throw new Error()
  return host
}

function keychain() {
  const value = read('/usr/bin/security', ['find-generic-password', '-s', 'NuanceLab-OpenAI', '-w'], 60000)
  try {
    const key = value.toString().trim()
    if (!key) throw new Error()
    return key
  } finally {
    value.fill(0)
  }
}

async function pairing(ticket) {
  const view = fileURLToPath(new URL('./Pairing.swift', import.meta.url))
  const child = spawn('/usr/bin/swift', [view], { env, stdio: ['pipe', 'ignore', 'ignore'] })
  const stop = () => child.kill()
  const signals = ['SIGINT', 'SIGTERM', 'SIGHUP']
  for (const signal of signals) process.once(signal, stop)
  try {
    await new Promise((resolve, reject) => {
      child.once('error', reject)
      child.once('close', (code, signal) => code === 0 || signal ? resolve() : reject(new Error()))
      child.stdin.once('error', () => { stop(); reject(new Error()) })
      child.stdin.end(ticket + '\n')
    })
  } finally {
    for (const signal of signals) process.off(signal, stop)
  }
}

// Never surface command output, process arguments, exception details or the pairing text.
let failure = 'Connecte ton Mac au même réseau Wi-Fi privé que ton iPhone.'
try {
  const host = wifiAddress()
  failure = 'Vérifie la clé NuanceLab-OpenAI dans le Trousseau de ton Mac.'
  let apiKey = keychain()
  failure = 'Impossible de lancer le relais. Vérifie qu’une autre fenêtre Nuance n’est pas ouverte.'
  const relay = await startRelay({ host, apiKey })
  apiKey = undefined
  try {
    failure = 'Impossible d’ouvrir la fenêtre Nuance. Vérifie les outils Swift sur ce Mac.'
    await pairing(relay.ticket)
  } finally {
    await relay.close()
  }
} catch {
  console.error(failure)
  process.exitCode = 1
}
