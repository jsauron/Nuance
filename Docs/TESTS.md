# Device acceptance checklist
- [ ] xcodegen generate; xcodebuild build for iOS Simulator. Run tests.
- [ ] real iPhone install; all basic keyboard keys, switch to native keyboard, accented letters, numbers, emoji via native keyboard.
- [ ] no Full Access: offline typing + rules; no automatic clipboard reads.
- [ ] Notes, Messages, WhatsApp: keyboard appears and input context matches actual draft (including long text, multi-line, cursor middle, selected text).
- [ ] Select a short fragment, analyze, change selection, verify apply disabled; same selection, explicit tap, verify only selected text changed. Verify cursor behavior and Unicode.
- [ ] Context: copy message, import with speaker marker, 3 per speaker maximum; mixed labeled block parsed with ordering; clear context, keyboard dismissal clears; switch threads while keyboard open -> manually clear; assess safer lifecycle using textDocumentProxy.documentIdentifier where available. Do not infer sender.
- [ ] Apple model unavailable / disabled / airplane mode / memory pressure: fallback explicit, no crash, no fabricated model rewrite.
- [ ] Model output: no automatic send, no coercive or manipulative advice, no fabricated context; examples of healthy vulnerability, boundaries, work status, and impulsive message.
- [ ] No text persisted, no network traffic, no logging of message content. Check device privacy prompts.
