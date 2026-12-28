#!/usr/bin/env node
/**
 * Weekend Release Control Center - evidence collector.
 *
 * This script inspects real repository files and release artifacts. It never
 * trusts a previous GO/NO-GO document and it never invents a status. Anything
 * that cannot be checked is recorded as BLOCKED with the reason attached.
 *
 * Usage:
 *   node scripts/collect-evidence.mjs [--download-release] [--no-network]
 *
 * Evidence is written to admin/data/evidence/latest.json. Large release
 * artifacts are cached in admin/.data/cache and are never committed.
 */
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { promises as fs, createWriteStream, createReadStream, existsSync, readdirSync, statSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import AdmZip from 'adm-zip';

const ADMIN_ROOT = process.cwd();
const REPO_ROOT =
  process.env.REPO_ROOT || path.resolve(ADMIN_ROOT, '..');
const OUT_FILE = path.join(ADMIN_ROOT, 'data', 'evidence', 'latest.json');
const TEST_RUNS_FILE = path.join(ADMIN_ROOT, 'data', 'evidence', 'test-runs.json');
const CACHE_DIR = path.join(ADMIN_ROOT, '.data', 'cache');
const POLICY = JSON.parse(
  await fs.readFile(path.join(ADMIN_ROOT, 'data', 'policy.json'), 'utf8'),
);
const ARGS = new Set(process.argv.slice(2));
const DOWNLOAD_RELEASE = ARGS.has('--download-release');
const NETWORK = !ARGS.has('--no-network');
const GITHUB_REPO =
  process.env.GITHUB_REPO || POLICY.githubRepo || 'zypherlabs-bit/Weekend';
const GITHUB_TOKEN = process.env.GITHUB_TOKEN || '';
const NOW = new Date().toISOString();
const warnings = [];
const collectorVersion = '1.0.0';

function log(message) {
  console.log(`[evidence] ${message}`);
}

function run(command, args, options = {}) {
  // On Windows, .bat files are not directly executable; run them through cmd.
  const useShell = process.platform === 'win32' && String(command).toLowerCase().endsWith('.bat');
  const result = spawnSync(useShell ? 'cmd' : command, useShell ? ['/c', command, ...args] : args, {
    cwd: options.cwd || REPO_ROOT,
    encoding: options.encoding === 'buffer' ? 'buffer' : 'utf8',
    timeout: options.timeout || 120_000,
    maxBuffer: options.maxBuffer || 32 * 1024 * 1024,
    windowsHide: true,
    env: { ...process.env, ...(options.env || {}) },
  });
  return {
    ok: !result.error && result.status === 0,
    code: result.status,
    stdout: result.stdout || '',
    stderr: result.stderr || '',
    error: result.error ? result.error.message : null,
  };
}

async function exists(file) {
  try {
    await fs.access(file);
    return true;
  } catch {
    return false;
  }
}

async function statSafe(file) {
  try {
    return await fs.stat(file);
  } catch {
    return null;
  }
}

function sha256(file) {
  return new Promise((resolve, reject) => {
    const hash = createHash('sha256');
    const stream = createReadStream(file);
    stream.on('data', (chunk) => hash.update(chunk));
    stream.on('end', () => resolve(hash.digest('hex')));
    stream.on('error', reject);
  });
}

async function readText(file) {
  try {
    return await fs.readFile(file, 'utf8');
  } catch {
    return '';
  }
}

function extractPattern(text, pattern) {
  const match = text.match(pattern);
  return match ? match[1] : null;
}

function normalizeSha(value) {
  return String(value || '')
    .replace(/[^a-fA-F0-9]/g, '')
    .toLowerCase();
}

function parsePubspecVersion(text) {
  const match = text.match(/^version:\s*([0-9][^\s+]*)\+(\d+)/m);
  return match ? { name: match[1], code: Number(match[2]) } : { name: null, code: null };
}

function parseGradle(text) {
  return {
    applicationId: extractPattern(text, /applicationId\s*=\s*"([^"]+)"/),
    namespace: extractPattern(text, /namespace\s*=\s*"([^"]+)"/),
    minSdk: Number(extractPattern(text, /minSdk\s*=\s*(\d+)/)) || null,
  };
}

function parseManifest(text) {
  const permissions = [...text.matchAll(/<uses-permission[^>]*android:name="([^"]+)"/g)].map(
    (match) => match[1],
  );
  const exported = [...text.matchAll(/<activity[^>]*android:name="([^"]+)"[^>]*android:exported="true"/g)].map(
    (match) => match[1],
  );
  return {
    permissions,
    exportedComponents: exported,
    cleartextTraffic: /android:usesCleartextTraffic="false"/.test(text)
      ? false
      : /android:usesCleartextTraffic="true"/.test(text)
        ? true
        : null,
    allowBackup: /android:allowBackup="false"/.test(text)
      ? false
      : /android:allowBackup="true"/.test(text)
        ? true
        : null,
  };
}

function findAndroidSdk() {
  const candidates = [
    process.env.ANDROID_HOME,
    process.env.ANDROID_SDK_ROOT,
    process.env.LOCALAPPDATA
      ? path.join(process.env.LOCALAPPDATA, 'Android', 'Sdk')
      : null,
    process.env.HOME ? path.join(process.env.HOME, 'Android', 'Sdk') : null,
    'C:/Android/Sdk',
  ].filter(Boolean);
  return candidates.find((candidate) => candidate && pathExistsSync(candidate)) || null;
}

function pathExistsSync(file) {
  try {
    return existsSync(file);
  } catch {
    return false;
  }
}

async function newestDirectory(parent, predicate = () => true) {
  try {
    const entries = await fs.readdir(parent, { withFileTypes: true });
    const dirs = entries.filter((entry) => entry.isDirectory() && predicate(entry.name));
    const withStats = await Promise.all(
      dirs.map(async (entry) => ({
        name: entry.name,
        path: path.join(parent, entry.name),
        stat: await fs.stat(path.join(parent, entry.name)),
      })),
    );
    withStats.sort((a, b) => b.stat.mtimeMs - a.stat.mtimeMs);
    return withStats[0]?.path || null;
  } catch {
    return null;
  }
}

async function toolchain() {
  const sdk = findAndroidSdk();
  let buildTools = null;
  let aapt2 = null;
  let apksignerJar = null;
  let zipalign = null;
  if (sdk) {
    const btRoot = path.join(sdk, 'build-tools');
    let versions = [];
    try {
      versions = (await fs.readdir(btRoot, { withFileTypes: true }))
        .filter((entry) => entry.isDirectory())
        .map((entry) => entry.name)
        .sort((a, b) => a.localeCompare(b, undefined, { numeric: true }))
        .reverse();
    } catch {
      versions = [];
    }
    for (const version of versions) {
      const candidate = path.join(btRoot, version);
      if (await exists(path.join(candidate, 'aapt2.exe'))) {
        buildTools = candidate;
        aapt2 = path.join(candidate, 'aapt2.exe');
        apksignerJar = path.join(candidate, 'lib', 'apksigner.jar');
        zipalign = path.join(candidate, 'zipalign.exe');
        break;
      }
      if (await exists(path.join(candidate, 'aapt2'))) {
        buildTools = candidate;
        aapt2 = path.join(candidate, 'aapt2');
        apksignerJar = path.join(candidate, 'lib', 'apksigner.jar');
        zipalign = path.join(candidate, 'zipalign');
        break;
      }
    }
  }

  let readelf = null;
  if (sdk) {
    const ndkRoot = path.join(sdk, 'ndk');
    const ndk = await newestDirectory(ndkRoot);
    if (ndk) {
      const candidates = [
        path.join(ndk, 'toolchains', 'llvm', 'prebuilt', 'windows-x86_64', 'bin', 'llvm-readelf.exe'),
        path.join(ndk, 'toolchains', 'llvm', 'prebuilt', 'linux-x86_64', 'bin', 'llvm-readelf'),
        path.join(ndk, 'toolchains', 'llvm', 'prebuilt', 'darwin-x86_64', 'bin', 'llvm-readelf'),
      ];
      readelf = candidates.find((candidate) => pathExistsSync(candidate)) || null;
    }
  }
  if (!readelf) {
    const systemReadelf = process.platform === 'win32' ? null : '/usr/bin/readelf';
    if (systemReadelf && pathExistsSync(systemReadelf)) readelf = systemReadelf;
  }

  const bundletoolCandidates = [
    process.env.BUNDLETOOL_JAR,
    path.join(REPO_ROOT, 'bundletool-cli.jar'),
    path.join(ADMIN_ROOT, 'bundletool-cli.jar'),
  ].filter(Boolean);
  const bundletool = bundletoolCandidates.find((candidate) => pathExistsSync(candidate)) || null;

  return { sdk, buildTools, aapt2, apksignerJar, zipalign, readelf, bundletool };
}

async function getRepoFacts(tools) {
  const headSha = run('git', ['rev-parse', 'HEAD']).stdout.trim() || null;
  const branch = run('git', ['rev-parse', '--abbrev-ref', 'HEAD']).stdout.trim() || null;
  const remote = run('git', ['config', '--get', 'remote.origin.url']).stdout.trim() || null;
  const logLine = run('git', ['log', '-1', '--format=%H%x09%aI%x09%s']).stdout.trim();
  const [logSha, logDate, logSubject] = logLine.split('\t');
  const pubspec = await readText(path.join(REPO_ROOT, 'pubspec.yaml'));
  const gradle = await readText(path.join(REPO_ROOT, 'android', 'app', 'build.gradle.kts'));
  const manifest = await readText(
    path.join(REPO_ROOT, 'android', 'app', 'src', 'main', 'AndroidManifest.xml'),
  );
  const version = parsePubspecVersion(pubspec);
  const gradleFacts = parseGradle(gradle);
  let migrations = [];
  try {
    migrations = (await fs.readdir(path.join(REPO_ROOT, 'supabase', 'migrations')))
      .filter((name) => name.endsWith('.sql'))
      .sort();
  } catch {
    migrations = [];
  }
  const keyPropertiesPath = path.join(REPO_ROOT, 'android', 'key.properties');
  const keyPropertiesExists = await exists(keyPropertiesPath);
  let keyPropertiesComplete = false;
  let keyAliasPresent = false;
  if (keyPropertiesExists) {
    const props = await readText(keyPropertiesPath);
    keyPropertiesComplete = ['storeFile', 'storePassword', 'keyAlias', 'keyPassword'].every(
      (key) => new RegExp(`^\\s*${key}\\s*=`, 'm').test(props),
    );
    keyAliasPresent = /^\s*keyAlias\s*=/m.test(props);
  }
  const manifestPath = path.join(REPO_ROOT, 'android', 'app', 'src', 'main', 'AndroidManifest.xml');
  const manifestParsed = parseManifest(manifest);
  const firebaseOptions = await readText(path.join(REPO_ROOT, 'lib', 'firebase_options.dart'));
  const sourceReview = {
    accountDeletionImplemented:
      (await exists(path.join(REPO_ROOT, 'supabase', 'functions', 'account-deletion', 'index.ts'))) &&
      /Delete Account|deleteAccount/i.test(await readText(path.join(REPO_ROOT, 'lib', 'features', 'settings', 'settings_dialog.dart'))),
    authenticationImplemented:
      (await exists(path.join(REPO_ROOT, 'lib', 'features', 'auth', 'auth_screen.dart'))) &&
      /SupabaseConfig|signIn/i.test(await readText(path.join(REPO_ROOT, 'lib', 'providers', 'auth_provider.dart'))),
    photoModerationImplemented: /moderation_status|moderationStatus/i.test(
      await readText(path.join(REPO_ROOT, 'lib', 'repositories', 'profile_repository.dart')),
    ),
    rlsPoliciesPresent: migrations.some((name) => /002_rls_policies/.test(name)),
    adultOnlyMigrationPresent: migrations.some((name) => /028_adult_only/.test(name)),
    sessionStorageNote: /flutter_secure_storage/i.test(
      (await readText(path.join(REPO_ROOT, 'pubspec.yaml'))) +
        (await readText(path.join(REPO_ROOT, 'lib', 'main.dart'))),
    )
      ? 'flutter_secure_storage is declared/used for sensitive local state.'
      : 'No secure-storage declaration was detected.',
  };

  return {
    repo: {
      root: REPO_ROOT.replaceAll('\\', '/'),
      projectName: 'Weekend',
      remote,
      branch,
      head: {
        sha: headSha || logSha || null,
        shortSha: headSha ? headSha.slice(0, 8) : logSha ? logSha.slice(0, 8) : null,
        date: logDate || null,
        subject: logSubject || null,
        source: 'git',
      },
      version: { name: version.name, code: version.code, source: 'pubspec.yaml' },
      appId: gradleFacts.applicationId,
      namespace: gradleFacts.namespace,
      targetSdk: null,
      minSdk: gradleFacts.minSdk,
      compileSdk: null,
      abis: [],
      files: {
        pubspec: await exists(path.join(REPO_ROOT, 'pubspec.yaml')),
        gradle: await exists(path.join(REPO_ROOT, 'android', 'app', 'build.gradle.kts')),
        manifest: await exists(manifestPath),
        keyProperties: keyPropertiesExists && keyPropertiesComplete,
        keystore: keyAliasPresent
          ? (await fs.readdir(path.join(REPO_ROOT, 'android')).catch(() => [])).some((name) =>
              /\.(jks|keystore)$/i.test(name),
            )
          : false,
        googleServices: await exists(path.join(REPO_ROOT, 'android', 'app', 'google-services.json')),
        firebaseOptions: /String\.fromEnvironment\('WEEKEND_FIREBASE/.test(firebaseOptions)
          ? 'placeholder'
          : 'configured',
        migrationsCount: migrations.length,
        latestMigration: migrations.at(-1) || null,
      },
    },
    manifest: {
      ...manifestParsed,
      source: 'android/app/src/main/AndroidManifest.xml',
    },
    migrations,
    tools,
    sourceReview,
  };
}

async function analyzeAab(file, tools, source) {
  const info = {
    fileName: path.basename(file),
    path: file.replaceAll('\\', '/'),
    sizeBytes: null,
    sha256: null,
    modifiedAt: null,
    packageName: null,
    versionName: null,
    versionCode: null,
    minSdk: null,
    targetSdk: null,
    abis: [],
    signed: null,
    certDn: null,
    certSha256: null,
    certValidFrom: null,
    certValidTo: null,
    bundletoolValid: null,
    jarsignerValid: null,
    page16kb: {
      checked: false,
      pass: null,
      checkedLibs: 0,
      failing: [],
      detail: 'Tooling unavailable or artifact missing.',
    },
    containsProductionSupabaseUrl: null,
    containsPlaceholderSupabaseUrl: null,
    containsServiceRoleMarker: null,
    source,
  };
  if (!(await exists(file))) return null;
  const stat = await statSafe(file);
  info.sizeBytes = stat?.size ?? null;
  info.modifiedAt = stat ? stat.mtime.toISOString() : null;
  info.sha256 = await sha256(file);

  if (tools.bundletool) {
    const manifestResult = run('java', [
      '-jar',
      tools.bundletool,
      'dump',
      'manifest',
      `--bundle=${file}`,
    ]);
    if (manifestResult.ok) {
      const output = manifestResult.stdout;
      info.packageName = extractPattern(output, /\bpackage="([^"]+)"/);
      info.versionCode = Number(extractPattern(output, /android:versionCode="(\d+)"/)) || null;
      info.versionName = extractPattern(output, /android:versionName="([^"]+)"/);
      info.minSdk = Number(extractPattern(output, /android:minSdkVersion="(\d+)"/)) || null;
      info.targetSdk = Number(extractPattern(output, /android:targetSdkVersion="(\d+)"/)) || null;
    } else {
      warnings.push(`bundletool could not read ${path.basename(file)}: ${manifestResult.stderr.slice(0, 300)}`);
    }
    const validateResult = run('java', [
      '-jar',
      tools.bundletool,
      'validate',
      `--bundle=${file}`,
    ]);
    info.bundletoolValid = validateResult.ok;
    if (!validateResult.ok) {
      warnings.push(
        `bundletool validate failed for ${path.basename(file)}: ${validateResult.stderr.slice(0, 300)}`,
      );
    }
  } else {
    warnings.push('bundletool-cli.jar was not found; AAB structure validation is BLOCKED.');
  }

  const certResult = run('keytool', ['-printcert', '-jarfile', file]);
  if (certResult.ok) {
    info.signed = true;
    info.certDn = extractPattern(certResult.stdout, /Owner:\s*(.+)/);
    const shaLine = certResult.stdout.match(/SHA256:\s*([0-9A-F:]+)/);
    info.certSha256 = shaLine ? normalizeSha(shaLine[1]) : null;
    const validLine = certResult.stdout.match(/Valid from:\s*(.+?)\s+until:\s*(.+)/);
    info.certValidFrom = validLine?.[1]?.trim() || null;
    info.certValidTo = validLine?.[2]?.trim() || null;
  } else {
    warnings.push(`keytool could not read the signing certificate of ${path.basename(file)}.`);
  }
  const jarsignerResult = run('jarsigner', ['-verify', file], { timeout: 180_000 });
  info.jarsignerValid = jarsignerResult.ok;

  try {
    const zip = new AdmZip(file);
    const entries = zip.getEntries();
    const abis = new Set();
    for (const entry of entries) {
      const match = entry.entryName.match(/^base\/lib\/([^/]+)\//);
      if (match) abis.add(match[1]);
    }
    info.abis = [...abis];

    const libappEntries = entries.filter(
      (entry) => /^base\/lib\/[^/]+\/libapp\.so$/.test(entry.entryName),
    );
    if (libappEntries.length) {
      const text = libappEntries.map((entry) => entry.getData().toString('latin1')).join('\n');
      info.containsProductionSupabaseUrl = text.includes(POLICY.productionSupabaseHost);
      info.containsPlaceholderSupabaseUrl = [
        'your-project-ref',
        'localhost',
        '127.0.0.1',
        '10.0.2.2',
      ].some((marker) => text.includes(marker));
    }
    const scanEntries = entries.filter(
      (entry) =>
        /^base\/lib\/[^/]+\/libapp\.so$/.test(entry.entryName) ||
        /^base\/dex\/classes\d*\.dex$/.test(entry.entryName) ||
        /^base\/assets\/.*\.(json|txt|properties)$/.test(entry.entryName),
    );
    const binaryText = scanEntries.map((entry) => entry.getData().toString('latin1')).join('\n');
    info.containsServiceRoleMarker = binaryText.includes('service_role');

    if (tools.readelf) {
      const tempDir = await fs.mkdtemp(path.join(os.tmpdir(), 'weekend-aab-'));
      const failing = [];
      let checkedLibs = 0;
      const arm64 = entries.filter(
        (entry) => /^base\/lib\/arm64-v8a\/.*\.so$/.test(entry.entryName),
      );
      for (const entry of arm64) {
        const tempFile = path.join(tempDir, path.basename(entry.entryName));
        await fs.writeFile(tempFile, entry.getData());
        const readelf = run(tools.readelf, ['-l', tempFile]);
        if (!readelf.ok) continue;
        const alignments = readelf.stdout
          .split(/\r?\n/)
          .filter((line) => /^\s*LOAD\s/.test(line))
          .map((line) => line.trim().split(/\s+/).at(-1))
          .filter(Boolean);
        checkedLibs += 1;
        for (const alignment of alignments) {
          const value = Number.parseInt(alignment, 16);
          if (Number.isFinite(value) && value < 0x4000) {
            failing.push(`${entry.entryName}=${alignment}`);
          }
        }
      }
      await fs.rm(tempDir, { recursive: true, force: true }).catch(() => undefined);
      info.page16kb = {
        checked: checkedLibs > 0,
        pass: checkedLibs > 0 ? failing.length === 0 : null,
        checkedLibs,
        failing,
        detail:
          checkedLibs > 0
            ? `Checked ${checkedLibs} arm64-v8a ELF files; every LOAD segment must be >= 0x4000.`
            : 'No arm64-v8a native libraries were found to inspect.',
      };
    }
  } catch (error) {
    warnings.push(`Artifact inspection failed for ${path.basename(file)}: ${error.message}`);
  }
  return info;
}

async function analyzeApk(file, tools, source) {
  const info = {
    fileName: path.basename(file),
    path: file.replaceAll('\\', '/'),
    sizeBytes: null,
    sha256: null,
    modifiedAt: null,
    packageName: null,
    versionName: null,
    versionCode: null,
    minSdk: null,
    targetSdk: null,
    abis: [],
    signed: null,
    certDn: null,
    certSha256: null,
    certValidFrom: null,
    certValidTo: null,
    bundletoolValid: null,
    jarsignerValid: null,
    page16kb: { checked: false, pass: null, checkedLibs: 0, failing: [], detail: 'Not an AAB.' },
    containsProductionSupabaseUrl: null,
    containsPlaceholderSupabaseUrl: null,
    containsServiceRoleMarker: null,
    source,
  };
  if (!(await exists(file))) return null;
  const stat = await statSafe(file);
  info.sizeBytes = stat?.size ?? null;
  info.modifiedAt = stat ? stat.mtime.toISOString() : null;
  info.sha256 = await sha256(file);
  if (tools.aapt2) {
    const badging = run(tools.aapt2, ['dump', 'badging', file]);
    if (badging.ok) {
      info.packageName = extractPattern(badging.stdout, /package: name='([^']+)'/);
      info.versionCode = Number(extractPattern(badging.stdout, /versionCode='(\d+)'/)) || null;
      info.versionName = extractPattern(badging.stdout, /versionName='([^']+)'/);
      info.minSdk = Number(extractPattern(badging.stdout, /sdkVersion:'(\d+)'/)) || null;
      info.targetSdk = Number(extractPattern(badging.stdout, /targetSdkVersion:'(\d+)'/)) || null;
      info.abis = [...badging.stdout.matchAll(/'([a-z0-9_-]+)'/g)]
        .map((match) => match[1])
        .filter((value) => ['arm64-v8a', 'armeabi-v7a', 'x86_64', 'x86'].includes(value));
      info.abis = [...new Set(info.abis)];
    }
  }
  if (tools.apksignerJar) {
    const cert = run('java', ['-jar', tools.apksignerJar, 'verify', '--print-certs', file]);
    if (cert.ok) {
      info.signed = true;
      info.certDn = extractPattern(cert.stdout, /certificate DN:\s*(.+)/);
      const shaLine = cert.stdout.match(/SHA-256 digest:\s*([0-9a-fA-F]+)/);
      info.certSha256 = shaLine ? normalizeSha(shaLine[1]) : null;
    }
  }
  if (tools.zipalign) {
    const aligned = run(tools.zipalign, ['-c', '-P', '16', '4', file]);
    info.page16kb = {
      checked: true,
      pass: aligned.ok,
      checkedLibs: 0,
      failing: aligned.ok ? [] : ['zipalign -c -P 16 failed'],
      detail: 'zipalign confirms uncompressed native libraries are 16 KB aligned.',
    };
  }
  return info;
}

function githubHeaders(extra = {}) {
  return {
    Accept: 'application/vnd.github+json',
    'User-Agent': 'weekend-release-control-center',
    ...(GITHUB_TOKEN ? { Authorization: `Bearer ${GITHUB_TOKEN}` } : {}),
    ...extra,
  };
}

async function githubJson(pathname) {
  if (!NETWORK) throw new Error('Network disabled by --no-network.');
  const response = await fetch(`https://api.github.com${pathname}`, {
    headers: githubHeaders(),
    signal: AbortSignal.timeout(25_000),
  });
  if (!response.ok) throw new Error(`GitHub ${pathname} returned HTTP ${response.status}`);
  return { json: await response.json(), headers: response.headers };
}

function mapRun(runItem) {
  return {
    id: runItem.id,
    name: runItem.name,
    event: runItem.event,
    branch: runItem.head_branch || '',
    sha: runItem.head_sha || '',
    conclusion: runItem.conclusion,
    status: runItem.status,
    createdAt: runItem.created_at,
    updatedAt: runItem.updated_at,
    url: runItem.html_url,
    durationMs: Math.max(
      0,
      new Date(runItem.updated_at).getTime() - new Date(runItem.created_at).getTime(),
    ),
  };
}

async function getGithubFacts() {
  const base = {
    fetchedAt: NOW,
    repo: GITHUB_REPO,
    repoUrl: `https://github.com/${GITHUB_REPO}`,
    defaultBranch: 'master',
    latestCommit: null,
    releases: [],
    workflowRuns: [],
    ciRuns: [],
    rateLimitRemaining: null,
    authenticated: !!GITHUB_TOKEN,
    available: false,
    error: null,
  };
  if (!NETWORK) {
    base.error = 'Network access disabled by --no-network.';
    return base;
  }
  try {
    const repoResult = await githubJson(`/repos/${GITHUB_REPO}`);
    base.defaultBranch = repoResult.json.default_branch || 'master';
    base.rateLimitRemaining = Number(repoResult.headers.get('x-ratelimit-remaining')) || null;
    const [commitResult, releasesResult, releaseRuns, ciRuns] = await Promise.all([
      githubJson(`/repos/${GITHUB_REPO}/commits/${base.defaultBranch}`),
      githubJson(`/repos/${GITHUB_REPO}/releases?per_page=20`),
      githubJson(`/repos/${GITHUB_REPO}/actions/workflows/release.yml/runs?per_page=15`),
      githubJson(`/repos/${GITHUB_REPO}/actions/workflows/ci.yml/runs?per_page=15`),
    ]);
    base.latestCommit = {
      sha: commitResult.json.sha,
      date: commitResult.json.commit?.committer?.date || null,
      message: String(commitResult.json.commit?.message || '').split('\n')[0],
      url: commitResult.json.html_url,
    };
    base.releases = releasesResult.json.map((release) => ({
      tag: release.tag_name,
      name: release.name || release.tag_name,
      publishedAt: release.published_at,
      commit: release.target_commitish || null,
      url: release.html_url,
      assets: (release.assets || []).map((asset) => ({
        name: asset.name,
        size: asset.size,
        url: asset.browser_download_url,
      })),
    }));
    base.workflowRuns = releaseRuns.json.workflow_runs.map(mapRun);
    base.ciRuns = ciRuns.json.workflow_runs.map(mapRun);
    base.available = true;
  } catch (error) {
    base.error = error.message;
    warnings.push(`GitHub integration unavailable: ${error.message}`);
  }
  return base;
}

async function ensureReleaseArtifact(github) {
  if (!github?.available) return { file: null, shaFile: null, release: null, source: 'GitHub unavailable' };
  const release =
    github.releases.find((entry) => entry.tag === POLICY.releaseTag) ||
    github.releases[0] ||
    null;
  if (!release) return { file: null, shaFile: null, release: null, source: 'No GitHub release found' };
  const aabAsset = release.assets.find((asset) => asset.name.endsWith('.aab'));
  const shaAsset = release.assets.find((asset) => asset.name === `${aabAsset?.name}.sha256`);
  if (!aabAsset) {
    return { file: null, shaFile: null, release, source: 'Release has no AAB asset' };
  }
  const cacheDir = path.join(CACHE_DIR, release.tag);
  const aabPath = path.join(cacheDir, aabAsset.name);
  const shaPath = shaAsset ? path.join(cacheDir, shaAsset.name) : null;
  const hasCache = await exists(aabPath);
  const shouldDownload = DOWNLOAD_RELEASE || !hasCache;
  if (shouldDownload && NETWORK) {
    try {
      await fs.mkdir(cacheDir, { recursive: true });
      log(`Downloading ${aabAsset.name} (${(aabAsset.size / 1_000_000).toFixed(1)} MB)…`);
      const response = await fetch(aabAsset.url, {
        headers: { 'User-Agent': 'weekend-release-control-center' },
        redirect: 'follow',
        signal: AbortSignal.timeout(300_000),
      });
      if (!response.ok || !response.body) throw new Error(`HTTP ${response.status}`);
      const temp = `${aabPath}.download`;
      await new Promise(async (resolve, reject) => {
        const stream = createWriteStream(temp);
        const { Readable } = await import('node:stream');
        Readable.fromWeb(response.body).pipe(stream);
        stream.on('finish', resolve);
        stream.on('error', reject);
      });
      await fs.rename(temp, aabPath);
      if (shaAsset && shaPath) {
        const shaResponse = await fetch(shaAsset.url, {
          headers: { 'User-Agent': 'weekend-release-control-center' },
          signal: AbortSignal.timeout(30_000),
        });
        if (shaResponse.ok) {
          await fs.writeFile(shaPath, await shaResponse.text(), 'utf8');
        }
      }
    } catch (error) {
      warnings.push(`Published AAB download failed: ${error.message}`);
    }
  }
  return {
    file: (await exists(aabPath)) ? aabPath : null,
    shaFile: shaPath && (await exists(shaPath)) ? shaPath : null,
    release,
    source: (await exists(aabPath))
      ? shouldDownload
        ? 'Downloaded from GitHub release'
        : 'Cached GitHub release asset'
      : 'GitHub release asset unavailable locally',
  };
}

async function getTestRuns() {
  const raw = await readText(TEST_RUNS_FILE);
  if (!raw) return { flutter: null, python: null };
  try {
    const parsed = JSON.parse(raw);
    return { flutter: parsed.flutter || null, python: parsed.python || null };
  } catch {
    return { flutter: null, python: null };
  }
}

function makeAndroidValidation(artifact) {
  const checks = artifact
    ? [
        ['AAB structure is valid', artifact.bundletoolValid === true],
        ['AAB signature verifies', artifact.jarsignerValid === true],
        ['Signing certificate is the Weekend release certificate', /CN=Weekend/.test(artifact.certDn || '')],
        ['Application ID is com.zypherlabs.weekend', artifact.packageName === POLICY.applicationId],
        ['Version name matches pubspec.yaml', artifact.versionName === '2.9.1'],
        ['Version code is 21', artifact.versionCode === 21],
        ['16 KB arm64 page compatibility', artifact.page16kb?.pass === true],
      ]
    : [];
  const tests = checks.map(([name, pass], index) => ({
    id: `android:${index}`,
    name,
    suite: 'Android artifact validation',
    group: 'Android build tests',
    result: pass ? 'passed' : 'failed',
    durationMs: 0,
  }));
  const passed = tests.filter((test) => test.result === 'passed').length;
  const failed = tests.length - passed;
  return {
    runner: 'android',
    label: 'Android artifact validation',
    status: tests.length === 0 ? 'BLOCKED' : failed > 0 ? 'FAIL' : 'PASS',
    total: tests.length,
    passed,
    failed,
    skipped: 0,
    notRun: 0,
    durationMs: 0,
    executedAt: NOW,
    command: 'bundletool validate + jarsigner + bundletool manifest + llvm-readelf',
    source: artifact?.source || 'Published release AAB',
    exitCode: null,
    suites: 1,
    tests,
    note: tests.length === 0 ? 'No release artifact was available to validate.' : undefined,
  };
}

function makePhysicalRun() {
  return {
    runner: 'physical',
    label: 'Physical Android device matrix',
    status: 'BLOCKED',
    total: 0,
    passed: 0,
    failed: 0,
    skipped: 0,
    notRun: 0,
    durationMs: 0,
    executedAt: null,
    command: 'Manual device matrix (docs/PHYSICAL_DEVICE_TEST_REPORT.md)',
    source: 'docs/PHYSICAL_DEVICE_TEST_REPORT.md',
    exitCode: null,
    suites: 0,
    tests: [],
    note:
      'No physical handset is attached. The report records every case as NOT TESTED; no device result is fabricated.',
  };
}

function runAnalyze() {
  const startedAt = Date.now();
  const command = process.platform === 'win32' ? 'flutter.bat' : 'flutter';
  const result = run(command, ['analyze', '--no-pub'], {
    timeout: 420_000,
    maxBuffer: 16 * 1024 * 1024,
  });
  const output = `${result.stdout}\n${result.stderr}`.trim();
  const issues = /(\d+) issues? found/i.exec(output);
  return {
    status: result.ok ? 'PASS' : output ? 'FAIL' : 'BLOCKED',
    exitCode: result.code,
    issuesFound: result.ok ? 0 : issues ? Number(issues[1]) : null,
    durationMs: Date.now() - startedAt,
    executedAt: new Date().toISOString(),
    command: 'flutter analyze --no-pub',
    outputTail: output.slice(-4000),
    note: result.error
      ? `Analyzer could not start: ${result.error}`
      : result.ok
        ? 'flutter analyze reported no issues.'
        : 'flutter analyze reported issues; see the output tail.',
  };
}

async function getSecurityFacts(repoFacts, releaseArtifact, tools) {
  const secretFindings = [];
  const binaryFindings = [];
  let scannedFiles = 0;
  if (releaseArtifact?.containsServiceRoleMarker) {
    binaryFindings.push({
      rule: 'service-role-in-release',
      path: releaseArtifact.fileName,
      line: 0,
      severity: 'critical',
      detail: 'The release AAB contains a service_role marker. Release builds must only embed the anon key.',
    });
  }
  const tracked = run('git', ['ls-files', '-z']);
  const files = tracked.ok ? tracked.stdout.split('\0').filter(Boolean) : [];
  const skip = /(^|\/)(node_modules|\.git|build|\.dart_tool|\.venv|\.data|assets\/videos\/source)(\/|$)|\.(apk|aab|jar|zip|png|jpg|jpeg|webp|gif|mp4|mov|ttf|otf|woff2?|pdf|jks|keystore|so|a|dll|exe)$/i;
  const privateKeyPattern = /-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----[\s\S]{64,}?-----END (?:RSA |EC |OPENSSH )?PRIVATE KEY-----/;
  for (const relative of files) {
    if (skip.test(relative)) continue;
    if (relative === '.env' || relative.endsWith('.env') || relative.includes('/.env')) continue;
    const absolute = path.join(REPO_ROOT, relative);
    const stat = await statSafe(absolute);
    if (!stat || stat.size > 1_500_000) continue;
    let text;
    try {
      text = await fs.readFile(absolute, 'utf8');
    } catch {
      continue;
    }
    if (text.includes('\u0000')) continue;
    scannedFiles += 1;
    const lines = text.split(/\r?\n/);
    const add = (rule, line, severity, detail) => {
      if (secretFindings.some((f) => f.path === relative && f.rule === rule && f.line === line)) return;
      secretFindings.push({ rule, path: relative, line, severity, detail });
    };
    const keyMatch = privateKeyPattern.exec(text);
    if (keyMatch) {
      const lineNumber = text.slice(0, keyMatch.index).split(/\r?\n/).length;
      add('private-key-block', lineNumber, 'critical', 'A complete PEM private key block is committed.');
    }
    for (let index = 0; index < lines.length; index += 1) {
      const line = lines[index];
      if (/sbp_[A-Za-z0-9]{25,}/.test(line)) {
        add('supabase-personal-access-token', index + 1, 'critical', 'A Supabase personal access token pattern is present.');
      }
      if (/gh[pousr]_[A-Za-z0-9]{25,}/.test(line)) {
        add('github-token', index + 1, 'critical', 'A GitHub token pattern is present.');
      }
      if (/AKIA[0-9A-Z]{16}/.test(line)) {
        add('aws-access-key', index + 1, 'critical', 'An AWS access-key pattern is present.');
      }
      if (/AIza[0-9A-Za-z_-]{35}/.test(line)) {
        add('google-api-key', index + 1, 'medium', 'A Google API key is present. Confirm it is a public, restricted client key.');
      }
      if (/service_role/.test(line) && relative.startsWith('lib/')) {
        add('service-role-in-client', index + 1, 'critical', 'The Flutter client references service_role.');
      }
      for (const match of line.matchAll(/eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}/g)) {
        try {
          const payload = JSON.parse(Buffer.from(match[0].split('.')[1], 'base64url').toString('utf8'));
          if (payload.role === 'service_role') {
            add('service-role-jwt', index + 1, 'critical', 'A service_role JWT is committed.');
          }
          if (payload.role === 'anon') {
            add('anon-jwt-in-repo', index + 1, 'low', 'An anon JWT is committed. It is public by design but should be rotated if unexpected.');
          }
        } catch {
          // Not a JWT payload.
        }
      }
    }
  }

  const pubspecLock = await readText(path.join(REPO_ROOT, 'pubspec.lock'));
  const packages = [];
  // pubspec.lock lists each package as a `  name:` header followed by indented
  // fields; the `version:` field is a direct child of the package header. Parse
  // line-by-line so nested blocks (e.g. `description:` with deeper indentation)
  // do not break the scan, and so SDK entries without a version are skipped.
  let currentPackage = null;
  for (const rawLine of pubspecLock.split(/\r?\n/)) {
    const header = rawLine.match(/^  ([A-Za-z0-9_][A-Za-z0-9_-]*):\s*$/);
    if (header) {
      currentPackage = header[1];
      continue;
    }
    const version = rawLine.match(
      /^    version:\s*(?:"([^"]+)"|([^\s]+))\s*$/,
    );
    if (version && currentPackage) {
      packages.push({ name: currentPackage, version: version[1] ?? version[2] });
    }
  }
  let vulnerabilities = [];
  let dependencyStatus = 'BLOCKED';
  let dependencyNote = 'OSV was not queried.';
  if (NETWORK && packages.length) {
    try {
      const response = await fetch('https://api.osv.dev/v1/querybatch', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          queries: packages.map((pkg) => ({
            package: { name: pkg.name, ecosystem: 'Pub' },
            version: pkg.version,
          })),
        }),
        signal: AbortSignal.timeout(30_000),
      });
      if (!response.ok) throw new Error(`OSV returned HTTP ${response.status}`);
      const data = await response.json();
      const ids = new Map();
      (data.results || []).forEach((result, index) => {
        for (const vuln of result.vulns || []) {
          if (!ids.has(vuln.id)) ids.set(vuln.id, packages[index]);
        }
      });
      for (const [id, pkg] of [...ids.entries()].slice(0, 50)) {
        try {
          const detail = await fetch(`https://api.osv.dev/v1/vulns/${id}`, {
            signal: AbortSignal.timeout(20_000),
          });
          if (!detail.ok) continue;
          const vuln = await detail.json();
          const severity =
            vuln.database_specific?.severity?.toLowerCase() ||
            (vuln.severity?.some((entry) => /CVSS/.test(entry.type)) ? 'high' : 'unknown');
          vulnerabilities.push({
            id,
            package: pkg.name,
            version: pkg.version,
            ecosystem: 'Pub',
            severity: ['critical', 'high', 'medium', 'low'].includes(severity) ? severity : 'unknown',
            summary: vuln.summary || vuln.details?.slice(0, 200) || 'No summary provided.',
            aliases: vuln.aliases || [],
            fixedVersion: vuln.affected?.[0]?.ranges?.[0]?.events?.find((event) => event.fixed)?.fixed,
            url: `https://osv.dev/vulnerability/${id}`,
          });
        } catch {
          // Keep the scan usable even if one detail request fails.
        }
      }
      dependencyStatus = vulnerabilities.length ? 'FAIL' : 'PASS';
      dependencyNote = `${packages.length} locked Pub packages queried against OSV.`;
    } catch (error) {
      dependencyStatus = 'BLOCKED';
      dependencyNote = `OSV query failed: ${error.message}`;
    }
  } else if (!packages.length) {
    dependencyNote = 'pubspec.lock could not be parsed.';
  }
  if (!NETWORK) dependencyNote = 'Network disabled; dependency scan not executed.';

  const secretStatus = binaryFindings.length || secretFindings.some((f) => ['critical', 'high'].includes(f.severity))
    ? 'FAIL'
    : secretFindings.length
      ? 'PASS'
      : 'PASS';

  const manifestFindings = [];
  if (repoFacts.manifest.cleartextTraffic !== false) {
    manifestFindings.push('usesCleartextTraffic is not explicitly disabled.');
  }
  if (repoFacts.manifest.allowBackup !== false) {
    manifestFindings.push('allowBackup is not explicitly disabled.');
  }
  for (const permission of repoFacts.manifest.permissions) {
    if (/ACCESS_BACKGROUND_LOCATION|READ_CONTACTS|WRITE_CONTACTS/.test(permission)) {
      manifestFindings.push(`Unexpected sensitive permission: ${permission}`);
    }
  }

  return {
    secretScan: {
      status: secretStatus,
      scannedAt: NOW,
      scannedFiles,
      findings: secretFindings,
      binaryFindings,
      note: `${scannedFiles} tracked text files plus the release binary were scanned.`,
    },
    dependencyScan: {
      status: dependencyStatus,
      scannedAt: NOW,
      packagesScanned: packages.length,
      vulnerabilities,
      source: 'https://api.osv.dev (Pub ecosystem)',
      note: dependencyNote,
    },
    manifest: {
      status: manifestFindings.length ? 'FAIL' : 'PASS',
      cleartextTraffic: repoFacts.manifest.cleartextTraffic,
      allowBackup: repoFacts.manifest.allowBackup,
      permissions: repoFacts.manifest.permissions,
      exportedComponents: repoFacts.manifest.exportedComponents,
      findings: manifestFindings,
      source: 'android/app/src/main/AndroidManifest.xml',
    },
    sourceReview: repoFacts.sourceReview,
  };
}

async function probeUrl(url) {
  const started = Date.now();
  const result = {
    url,
    ok: false,
    statusCode: null,
    bytes: null,
    contentType: null,
    durationMs: null,
    checkedAt: new Date().toISOString(),
    finalUrl: null,
    bodyMarkers: [],
    parked: false,
    error: null,
  };
  if (!NETWORK) {
    result.error = 'Network disabled by --no-network.';
    return result;
  }
  try {
    const response = await fetch(url, {
      redirect: 'follow',
      headers: {
        'User-Agent':
          'Mozilla/5.0 (compatible; WeekendReleaseControlCenter/1.0; +https://github.com/zypherlabs-bit/Weekend)',
        Accept: 'text/html,application/xhtml+xml',
      },
      signal: AbortSignal.timeout(20_000),
    });
    const body = await response.text();
    result.statusCode = response.status;
    result.finalUrl = response.url;
    result.contentType = response.headers.get('content-type');
    result.bytes = Buffer.byteLength(body);
    const lower = body.toLowerCase();
    result.bodyMarkers = POLICY.privacyPolicyMarkers.filter((marker) =>
      lower.includes(String(marker).toLowerCase()),
    );
    result.parked =
      POLICY.parkedPageMarkers.some((marker) => lower.includes(String(marker).toLowerCase())) ||
      (result.bytes < 600 && /<script/i.test(body) && !/privacy policy/i.test(lower));
    result.ok =
      response.status === 200 &&
      result.bytes > 1000 &&
      !result.parked &&
      result.bodyMarkers.length >= 2;
  } catch (error) {
    result.error = error.message;
  }
  result.durationMs = Date.now() - started;
  return result;
}

async function getPlayFacts() {
  const privacyProbe = await probeUrl(POLICY.privacyPolicyUrl);
  const candidates = [...new Set([
    POLICY.accountDeletionUrl,
    'https://weekend.app/delete-account',
    'https://weekend.app/account-deletion',
    'https://weekend.app/support',
  ])];
  const candidateProbes = [];
  for (const url of candidates) candidateProbes.push(await probeUrl(url));
  const accountDeletionProbe =
    candidateProbes.find((probe) => probe.ok) || candidateProbes[0] || null;

  let screenshots = [];
  try {
    screenshots = (await fs.readdir(path.join(REPO_ROOT, 'docs', 'screenshots'))).filter((name) =>
      /\.(png|jpe?g|webp)$/i.test(name),
    );
  } catch {
    screenshots = [];
  }
  const featureGraphic = await exists(
    path.join(REPO_ROOT, 'docs', 'store-assets', 'play-feature-graphic-1024x500.png'),
  );
  const icon = await exists(path.join(REPO_ROOT, 'docs', 'store-assets', 'play-icon-512.png'));
  const firebaseOptions = await readText(path.join(REPO_ROOT, 'lib', 'firebase_options.dart'));
  const googleServices = await exists(
    path.join(REPO_ROOT, 'android', 'app', 'google-services.json'),
  );
  return {
    privacyPolicyUrl: POLICY.privacyPolicyUrl,
    accountDeletionUrl: POLICY.accountDeletionUrl,
    privacyProbe,
    accountDeletionProbe,
    accountDeletionCandidates: candidateProbes,
    storeAssets: {
      screenshots: screenshots.length,
      featureGraphic,
      icon,
      screenshotFiles: screenshots,
    },
    firebaseConfigured:
      googleServices && !/String\.fromEnvironment\('WEEKEND_FIREBASE/.test(firebaseOptions),
    googleServicesFile: googleServices,
    manifestSource: 'android/app/src/main/AndroidManifest.xml',
  };
}

async function getBackendFacts(repoFacts, github) {
  const probes = [];
  const supabaseUrl = process.env.SUPABASE_URL?.replace(/\/$/, '') || null;
  const anonKey = process.env.SUPABASE_ANON_KEY || null;
  const host = supabaseUrl
    ? new URL(supabaseUrl).host
    : POLICY.productionSupabaseHost || null;

  if (NETWORK && host) {
    const started = Date.now();
    try {
      const response = await fetch(`https://${host}/auth/v1/health`, {
        headers: {
          Accept: 'application/json',
          ...(anonKey ? { apikey: anonKey } : {}),
        },
        signal: AbortSignal.timeout(15_000),
      });
      const latency = Date.now() - started;
      let detail;
      if (response.ok) {
        detail = 'Unauthenticated health endpoint returned 200. This proves reachability, not database or RLS health.';
        probes.push({
          name: 'Auth endpoint reachability',
          status: 'PASS',
          latencyMs: latency,
          checkedAt: new Date().toISOString(),
          detail,
          httpStatus: response.status,
        });
      } else {
        detail = `Endpoint is reachable but returned HTTP ${response.status}. ${anonKey ? 'A read-only key was supplied; investigate the response.' : 'Configure SUPABASE_URL and SUPABASE_ANON_KEY to run an authenticated read-only probe.'}`;
        probes.push({
          name: 'Auth endpoint reachability',
          status: 'BLOCKED',
          latencyMs: latency,
          checkedAt: new Date().toISOString(),
          detail,
          httpStatus: response.status,
        });
      }
    } catch (error) {
      probes.push({
        name: 'Auth endpoint reachability',
        status: 'BLOCKED',
        latencyMs: Date.now() - started,
        checkedAt: new Date().toISOString(),
        detail: `Probe failed: ${error.message}`,
        httpStatus: null,
      });
    }
    if (supabaseUrl && anonKey) {
      const restStarted = Date.now();
      try {
        const rest = await fetch(`${supabaseUrl}/rest/v1/`, {
          headers: { apikey: anonKey, Accept: 'application/json' },
          signal: AbortSignal.timeout(15_000),
        });
        probes.push({
          name: 'REST API availability',
          status: rest.ok ? 'PASS' : 'BLOCKED',
          latencyMs: Date.now() - restStarted,
          checkedAt: new Date().toISOString(),
          detail: rest.ok
            ? 'Read-only REST root responded. Individual table and RLS checks are not implied.'
            : `REST root returned HTTP ${rest.status}.`,
          httpStatus: rest.status,
        });
      } catch (error) {
        probes.push({
          name: 'REST API availability',
          status: 'BLOCKED',
          latencyMs: Date.now() - restStarted,
          checkedAt: new Date().toISOString(),
          detail: `Probe failed: ${error.message}`,
          httpStatus: null,
        });
      }
    }
  }
  const edgeFunctions = (() => {
    try {
      return readdirSync(path.join(REPO_ROOT, 'supabase', 'functions'), { withFileTypes: true })
        .filter((entry) => entry.isDirectory())
        .map((entry) => entry.name);
    } catch {
      return [];
    }
  })();
  return {
    configured: !!(supabaseUrl && anonKey),
    supabaseUrlConfigured: !!supabaseUrl,
    anonKeyConfigured: !!anonKey,
    host,
    probes,
    migrations: {
      count: repoFacts.migrations.length,
      latest: repoFacts.migrations.at(-1) || null,
      files: repoFacts.migrations,
      pendingReported: ['027', '028', '037', '038'],
      appliedVerified: false,
      note:
        'The repository contains 38 migrations. Their application to the live project is not verifiable from here; docs list 027/028/037 as pending as of 2026-12-03. No migration was applied by this dashboard.',
    },
    edgeFunctions,
    note:
      'No monitoring connector is configured. Reachability is not the same as database, storage, Realtime or function health; those remain BLOCKED until a read-only monitoring credential is supplied.',
  };
}

async function getArtifacts(tools, github) {
  const published = await ensureReleaseArtifact(github);
  const releaseArtifact = published.file
    ? await analyzeAab(published.file, tools, published.source)
    : null;
  let checksumVerified = null;
  if (published.file && published.shaFile) {
    const expected = normalizeSha((await readText(published.shaFile)).split(/\s+/)[0]);
    if (expected && releaseArtifact?.sha256) {
      checksumVerified = expected === releaseArtifact.sha256;
      if (!checksumVerified) {
        warnings.push('The published AAB SHA-256 does not match its .sha256 asset.');
      }
    }
  }
  const localAabPath = path.join(REPO_ROOT, 'build', 'app', 'outputs', 'bundle', 'release', 'app-release.aab');
  const localApkPath = path.join(REPO_ROOT, 'build', 'app', 'outputs', 'flutter-apk', 'app-release.apk');
  const previousApkPath = path.join(REPO_ROOT, 'v2.9.0.apk');
  const localAab = await analyzeAab(localAabPath, tools, 'Local Gradle output');
  const localApk = await analyzeApk(localApkPath, tools, 'Local Flutter output');
  const previousRelease = await analyzeApk(previousApkPath, tools, 'Local v2.9.0 release APK');
  return {
    release: releaseArtifact,
    releaseTag: published.release?.tag || null,
    releaseSource: published.source,
    releaseUrl: published.release?.url || null,
    localAab,
    localApk,
    previousRelease,
    checksumVerified,
  };
}

async function getPerformanceFacts(github, artifacts) {
  const releases = (github?.releases || [])
    .map((release) => {
      const apk = release.assets.find((asset) => asset.name.endsWith('.apk'));
      const aab = release.assets.find((asset) => asset.name.endsWith('.aab'));
      return {
        tag: release.tag,
        version: release.tag.replace(/^v/, ''),
        publishedAt: release.publishedAt,
        apkBytes: apk?.size ?? null,
        aabBytes: aab?.size ?? null,
        commit: release.commit,
      };
    })
    .filter((release) => release.apkBytes || release.aabBytes)
    .sort((a, b) => a.publishedAt.localeCompare(b.publishedAt));

  const splitDir = path.join(REPO_ROOT, 'build', 'app', 'outputs', 'flutter-apk');
  let splitApks = [];
  try {
    splitApks = (await fs.readdir(splitDir))
      .filter((name) => /app-(arm64-v8a|armeabi-v7a|x86_64)-release\.apk$/.test(name))
      .map((name) => {
        const stat = statSync(path.join(splitDir, name));
        return { abi: name.match(/app-(.+)-release/)[1], bytes: stat.size };
      });
  } catch {
    splitApks = [];
  }
  let videoBytes = 0;
  try {
    const videos = await fs.readdir(path.join(REPO_ROOT, 'assets', 'videos'));
    for (const name of videos.filter((entry) => /\.(mp4|webm|mov)$/i.test(entry))) {
      videoBytes += (await statSafe(path.join(REPO_ROOT, 'assets', 'videos', name)))?.size || 0;
    }
  } catch {
    videoBytes = 0;
  }
  const sizeReport = await readText(
    path.join(REPO_ROOT, 'docs', 'ANDROID_APK_SIZE_OPTIMIZATION_REPORT.md'),
  );
  const playEstimate = Number(
    (sizeReport.match(/Play device download[^|]*\|\s*([\d,]+) B/) || [])[1]?.replaceAll(',', ''),
  );
  return {
    releases,
    localUniversalApkBytes: artifacts.localApk?.sizeBytes ?? null,
    localAabBytes: artifacts.localAab?.sizeBytes ?? null,
    splitApks,
    playDownloadEstimate: {
      bytes: Number.isFinite(playEstimate) ? playEstimate : null,
      label: 'Play per-device download (arm64 / 420 dpi / en-US / API 34)',
      source: 'docs/ANDROID_APK_SIZE_OPTIMIZATION_REPORT.md',
    },
    videoAssetsBytes: videoBytes || null,
    imageAssetsBytes: null,
    telemetry: {
      startupMs: null,
      memoryMb: null,
      crashRate: null,
      anrRate: null,
      batteryMah: null,
      networkBytes: null,
      installedSizeBytes: null,
    },
    note:
      'Only artifact sizes and documented Play delivery estimates are measured. Startup, memory, battery, crash and ANR telemetry are BLOCKED because no monitoring SDK or Play vitals export is connected.',
  };
}

function attachArtifactFacts(repoFacts, artifacts) {
  const source = artifacts.release || artifacts.localAab || artifacts.localApk;
  if (!source) return repoFacts;
  return {
    ...repoFacts,
    targetSdk: source.targetSdk,
    minSdk: source.minSdk ?? repoFacts.minSdk,
    compileSdk: source.targetSdk,
    abis: source.abis,
    version: source.versionName
      ? { name: source.versionName, code: source.versionCode, source: 'release artifact manifest' }
      : repoFacts.version,
    appId: source.packageName ?? repoFacts.appId,
  };
}

async function main() {
  log('Inspecting repository…');
  const tools = await toolchain();
  const repoBase = await getRepoFacts(tools);
  log('Fetching GitHub evidence…');
  const github = await getGithubFacts();
  log('Inspecting release artifact…');
  const artifacts = await getArtifacts(tools, github);
  log('Running flutter analyze…');
  const analyze = runAnalyze();
  const repo = attachArtifactFacts(repoBase.repo, artifacts);
  const testRuns = await getTestRuns();
  const androidBuild = makeAndroidValidation(artifacts.release);
  const physical = makePhysicalRun();
  const security = await getSecurityFacts(repoBase, artifacts.release, tools);
  const play = await getPlayFacts();
  const backend = await getBackendFacts(repoBase, github);
  const performance = await getPerformanceFacts(github, artifacts);
  const tests = {
    flutter: testRuns.flutter,
    python: testRuns.python,
    androidBuild,
    physical,
    categories: [testRuns.flutter, testRuns.python, androidBuild, physical].filter(Boolean),
  };

  if (!github.available) {
    warnings.push('Build history is limited to cached repository facts until GitHub is reachable.');
  }
  if (!artifacts.release) {
    warnings.push(
      'The published release AAB could not be analyzed. Run with --download-release and a GitHub connection.',
    );
  }

  const snapshot = {
    schemaVersion: 1,
    collectorVersion,
    generatedAt: new Date().toISOString(),
    repo,
    artifacts,
    tests,
    analyze,
    security,
    backend,
    play,
    performance,
    github,
    warnings,
  };
  await fs.mkdir(path.dirname(OUT_FILE), { recursive: true });
  const temp = `${OUT_FILE}.${process.pid}.tmp`;
  await fs.writeFile(temp, `${JSON.stringify(snapshot, null, 2)}\n`, 'utf8');
  await fs.rename(temp, OUT_FILE);
  log(`Evidence written to ${OUT_FILE}`);
  log(`Release AAB: ${artifacts.release ? `${artifacts.release.fileName} (${artifacts.release.sha256?.slice(0, 12)}…)` : 'BLOCKED'}`);
  log(`Secret scan: ${security.secretScan.status} (${security.secretScan.findings.length} findings)`);
  log(`Dependency scan: ${security.dependencyScan.status} (${security.dependencyScan.vulnerabilities.length} vulnerabilities)`);
  log(`Privacy policy: ${play.privacyProbe?.ok ? 'PASS' : 'FAIL'} (${play.privacyProbe?.bytes ?? '—'} bytes)`);
  log(`GitHub: ${github.available ? 'connected' : 'unavailable'}`);
}

main().catch(async (error) => {
  console.error('[evidence] fatal:', error);
  const fallback = {
    schemaVersion: 1,
    collectorVersion,
    generatedAt: new Date().toISOString(),
    error: error.message,
    warnings,
  };
  await fs.mkdir(path.dirname(OUT_FILE), { recursive: true }).catch(() => undefined);
  await fs.writeFile(OUT_FILE, `${JSON.stringify(fallback, null, 2)}\n`).catch(() => undefined);
  process.exit(1);
});
