// Merges a batch of new strings into both ARB catalogues.
// Usage: node tool/add_l10n.js tool/l10n/<batch>.json
// Batch format: { "key": { "en": "...", "ar": "...", "placeholders": {...} } }
const fs = require('fs');
const path = require('path');

const batchPath = process.argv[2];
if (!batchPath) {
  console.error('usage: node tool/add_l10n.js <batch.json>');
  process.exit(1);
}
const batch = JSON.parse(fs.readFileSync(batchPath, 'utf8'));
const root = path.join(__dirname, '..', 'lib', 'l10n');

for (const lang of ['en', 'ar']) {
  const file = path.join(root, `app_${lang}.arb`);
  const arb = JSON.parse(fs.readFileSync(file, 'utf8'));
  for (const [key, entry] of Object.entries(batch)) {
    if (entry[lang] === undefined) throw new Error(`${key} has no ${lang}`);
    arb[key] = entry[lang];
    if (lang === 'en' && entry.placeholders) {
      arb[`@${key}`] = { placeholders: entry.placeholders };
    }
  }
  fs.writeFileSync(file, JSON.stringify(arb, null, 2) + '\n');
  console.log(`${lang}: ${Object.keys(batch).length} keys merged`);
}
