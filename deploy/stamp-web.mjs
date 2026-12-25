// Stamp the web build so clients can see when a newer deployment is live.
import { execSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const dir = process.argv[2] || 'build/web';
const sha = execSync('git rev-parse --short HEAD', { encoding: 'utf8' }).trim();
const builtAt = new Date().toISOString();
const build = `${sha}-${builtAt}`;

const versionPath = join(dir, 'version.json');
let version = {};
try {
  version = JSON.parse(readFileSync(versionPath, 'utf8'));
} catch (err) {
  version = {};
}
version.build = build;
version.built_at = builtAt;
version.git = sha;
writeFileSync(versionPath, `${JSON.stringify(version)}\n`);

const indexPath = join(dir, 'index.html');
const html = readFileSync(indexPath, 'utf8').replace(
  /<meta name="laqta-build" content="[^"]*">/,
  `<meta name="laqta-build" content="${build}">`,
);
writeFileSync(indexPath, html);
process.stdout.write(`stamped ${build}\n`);
