// Generates a CycloneDX 1.5 SBOM for the Weekend release from the real
// lockfiles (Dart pubspec.lock + admin npm package-lock.json).
// No network access and no third-party dependency: run with `node`.
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {dirname, join} from 'node:path';

const root = process.cwd();
const components = [];

// Application version comes from pubspec.yaml, never a hardcoded literal
// (a stale constant previously shipped wrong provenance metadata).
const pubspec = readFileSync(join(root, 'pubspec.yaml'), 'utf8');
const versionMatch = pubspec.match(/^version:\s*(\S+)\s*$/m);
const appVersion = versionMatch ? versionMatch[1] : 'unknown';

// ---- Dart packages ----
const pubspecLock = readFileSync(join(root, 'pubspec.lock'), 'utf8').split(/\r?\n/);
let current = null;
for (const line of pubspecLock) {
  const pkg = line.match(/^ {2}([a-zA-Z0-9_]+):\s*$/);
  if (pkg) {
    current = {name: pkg[1]};
    continue;
  }
  const version = line.match(/^ {4}version: "([^"]+)"/);
  if (current && version) {
    components.push({
      type: 'library',
      name: current.name,
      version: version[1],
      purl: `pkg:pub/${current.name}@${version[1]}`,
      scope: 'required',
    });
    current = null;
  }
}

// ---- npm packages ----
const npmLock = JSON.parse(readFileSync(join(root, 'admin', 'package-lock.json'), 'utf8'));
for (const [path, meta] of Object.entries(npmLock.packages ?? {})) {
  if (!path.startsWith('node_modules/') || !meta.version) continue;
  const name = path.slice('node_modules/'.length);
  if (name.includes('node_modules/')) continue; // nested duplicates
  components.push({
    type: 'library',
    name,
    version: meta.version,
    purl: `pkg:npm/${name.replace('@', '%40')}@${meta.version}`,
    scope: meta.dev ? 'excluded' : 'required',
  });
}

const bom = {
  bomFormat: 'CycloneDX',
  specVersion: '1.5',
  version: 1,
  metadata: {
    timestamp: new Date().toISOString(),
    component: {
      type: 'application',
      name: 'Weekend',
      version: appVersion,
    },
    tools: [{vendor: 'Weekend', name: 'generate_sbom.mjs', version: '1.0.0'}],
  },
  components: components.sort((a, b) =>
    a.purl < b.purl ? -1 : a.purl > b.purl ? 1 : 0,
  ),
};

const out = join(root, 'reports', 'release_v2.10', 'sbom.cdx.json');
mkdirSync(dirname(out), {recursive: true});
writeFileSync(out, JSON.stringify(bom, null, 2) + '\n');
console.log(`SBOM written: ${out} (${components.length} components)`);
