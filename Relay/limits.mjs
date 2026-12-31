import { chmodSync, closeSync, constants, fstatSync, lstatSync, mkdirSync, openSync,
  readFileSync, renameSync, unlinkSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

// Defence in depth alongside RemotePrivacy.swift. Blocking known patterns cannot
// anonymise a conversation or replace an explicit check of the complete preview.
const relations = new Set(['', 'Relation', 'Début de relation', 'Couple', 'Ex', 'Amitié',
  'Travail', 'Rencontre récente', 'Crush', 'Relation ambiguë', 'Connaissance',
  'Amitié proche', 'Famille', 'Inconnu', 'Groupe'])
const intentions = new Set(['', 'Intention', 'Intérêt et réserve', 'Montrer mon intérêt',
  'Garder ma réserve', 'Poser une limite', 'Clarifier', 'Dire mon ressenti',
  'Préserver mon mystère', 'Prendre de la distance', 'Apaiser'])
const privateText = [
  /\b(password|passcode|passphrase|mdp|pwd|mot\W*de\W*passe|code|pin|digicode|otp|2fa|cvv|cvc|token|bearer|jeton|clef?\W*(api|privee|secrete)|api\W*key|identifiants?)\b/,
  /nuance[\W_]*mac|\b(sk[-_]|gh[pousr]_|github_pat_|xox[baprs]-)|[a-z0-9_+/=-]{24,}/,
  /\b(iban|bic|swift|rib|virement|carte\W*(bancaire|bleue|de\W*credit)|compte\W*bancaire|bank\W*account|credit\W*card|salaire|securite\W*sociale)\b/,
  /\p{Nd}(?:[\s.()\p{Pd}/]*\p{Nd}){3,}/u,
  /@|:\/\/|\bwww\.|\b[\w-]+\.(fr|com|org|net|io|co|me|app|dev|ch|be|uk)\b/,
  /\b(adresse|address|passeport|passport|localisation|j\W*habite|rue|avenue|boulevard|impasse|street|road|my\W*location)\b/,
  /\b(hopital|hospital|medecin|docteur|doctor|ordonnance|sante|diagnosti\w*|medical\w*|maladie|traitement|therapie|enceinte|grossesse|pregnan\w*|cancer|vih|suicid\w*)\b/,
  /\b(intime\w*|sex\w*|nudes?|mineur\w*|enfants?|mon fils|ma fille|mon bebe|[1-9] ans|1[0-7] ans|minors?|children|my (child|son|daughter)|kids?)\b/,
  /\b(confidentiel\w*|confidential|secret\w*|nda|interne uniquement|internal only|donnees sensibles|prive\w*|private)\b/,
]
const segmenter = new Intl.Segmenter('fr', { granularity: 'grapheme' })

function safeText(text) {
  if (!text.trim() || [...segmenter.segment(text)].length > 1000
      || /\p{C}/u.test(text.replace(/[\n\u200D]/g, ''))) return false
  const normalized = text.normalize('NFKD').replace(/[\p{Cf}\p{Mn}]/gu, '').toLowerCase()
  return privateText.every(pattern => !pattern.test(normalized))
}

export function acceptsInput(input) {
  if (!input || typeof input !== 'object' || Object.keys(input).length !== 4) return false
  const fields = ['draft', 'received', 'relation', 'intention']
  if (!fields.every(key => Object.hasOwn(input, key) && typeof input[key] === 'string'
    && input[key].isWellFormed() && Buffer.byteLength(input[key]) <= 2048)) return false
  return fields.reduce((n, key) => n + Buffer.byteLength(input[key]), 0) <= 3200
    && relations.has(input.relation) && intentions.has(input.intention)
    && safeText(input.draft) && (!input.received || safeText(input.received))
}

function loadCounters(path, month) {
  let fd
  try {
    fd = openSync(path, constants.O_RDONLY | constants.O_NOFOLLOW | constants.O_NONBLOCK)
    const info = fstatSync(fd)
    if (!info.isFile() || info.size > 256 || info.uid !== process.getuid()
      || (info.mode & 0o077)) return null
    const state = JSON.parse(readFileSync(fd, 'utf8'))
    if (!Number.isSafeInteger(state.month) || state.month < 0 || state.month > month
      || !Number.isSafeInteger(state.count) || state.count < 0 || state.count > 100
      || !Array.isArray(state.slots) || state.slots.length > 5
      || !state.slots.every(Number.isSafeInteger)) return null
    return state
  } catch (error) {
    return error.code === 'ENOENT' ? { month, count: 0, slots: [] } : null
  } finally {
    if (fd !== undefined) closeSync(fd)
  }
}

// Only numeric budget counters. Five next-available times bound the sliding
// minute across restarts. No request/recipient identifiers or text on disk.
// Charge before contacting the model, even if a response is lost or cancelled.
export function reserve(directory, now = Date.now()) {
  const date = new Date(now)
  const month = 12 * date.getUTCFullYear() + date.getUTCMonth()
  const path = join(directory, 'quota.json')
  const pending = join(directory, 'quota.pending')
  try {
    mkdirSync(directory, { recursive: true, mode: 0o700 })
    const info = lstatSync(directory)
    if (!info.isDirectory() || info.uid !== process.getuid()) return false
    if (info.mode & 0o077) chmodSync(directory, 0o700)
    // Exclusive creation serializes contenders. A stale lock or malformed
    // counter must stop spending until the local user repairs it.
    const fd = openSync(pending, 'wx', 0o600)
    let committed = false
    try {
      const state = loadCounters(path, month)
      if (!state) return false
      const count = state.month === month ? state.count : 0
      const slots = state.slots.filter(value => value > now)
      if (count >= 100 || slots.length >= 5) return false
      slots.push(now + 60_000)
      writeFileSync(fd, JSON.stringify({ month, count: count + 1, slots }), 'utf8')
      renameSync(pending, path)
      committed = true
      return true
    } finally {
      closeSync(fd)
      if (!committed) unlinkSync(pending)
    }
  } catch {
    return false
  }
}
