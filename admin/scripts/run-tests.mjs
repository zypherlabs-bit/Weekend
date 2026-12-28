#!/usr/bin/env node
/**
 * Executes the weekend test suite and writes a machine-readable evidence file.
 * It never invents results: if a runner cannot start, the run is BLOCKED.
 */
import { spawn } from 'node:child_process';
import { promises as fs } from 'node:fs';
import path from 'node:path';
import { XMLParser } from 'fast-xml-parser';

const ADMIN_ROOT = process.cwd();
const REPO_ROOT = process.env.REPO_ROOT || path.resolve(ADMIN_ROOT, '..');
const EVIDENCE_FILE = path.join(ADMIN_ROOT, 'data', 'evidence', 'test-runs.json');
const kindIndex = process.argv.indexOf('--kind');
const kind = kindIndex >= 0 ? process.argv[kindIndex + 1] : 'flutter';

const WIDGET_FILES = new Set([
  'ad_card_test.dart',
  'glass_design_system_test.dart',
  'intro_video_player_test.dart',
  'profile_viewer_screen_test.dart',
  'signup_wizard_test.dart',
  'theme_mode_widget_test.dart',
  'vpn_blocked_screen_test.dart',
  'weekend_design_system_test.dart',
  'widget_test.dart',
]);
const CONTRACT_FILES = new Set([
  'database_contract_test.dart',
  'interactions_contract_test.dart',
  'production_data_test.dart',
]);
const INTEGRATION_FILES = new Set(['live_wiring_test.dart']);

function groupForFlutter(suitePath) {
  const file = path.basename(suitePath || 'unknown');
  if (WIDGET_FILES.has(file)) return 'Widget tests';
  if (CONTRACT_FILES.has(file)) return 'Database & security contracts';
  if (INTEGRATION_FILES.has(file)) return 'Integration / wiring';
  return 'Unit tests';
}

function groupForPython(className) {
  const file = String(className || '').split('.')[1] || 'python';
  if (file === 'test_security') return 'Security contracts';
  if (file.includes('rls') || file.includes('supabase')) return 'Database & RLS';
  if (file === 'test_android_playstore' || file === 'test_release') return 'Release & Play contracts';
  if (file === 'test_2fa' || file === 'test_passkey' || file === 'test_biometric') {
    return 'Authentication contracts';
  }
  return 'Python contracts';
}

async function readJsonSafe(file, fallback) {
  try {
    return JSON.parse(await fs.readFile(file, 'utf8'));
  } catch {
    return fallback;
  }
}

async function writeEvidence(run) {
  const current = await readJsonSafe(EVIDENCE_FILE, {});
  current[kind] = run;
  current.updatedAt = new Date().toISOString();
  await fs.mkdir(path.dirname(EVIDENCE_FILE), { recursive: true });
  const temp = `${EVIDENCE_FILE}.${process.pid}.tmp`;
  await fs.writeFile(temp, `${JSON.stringify(current, null, 2)}\n`, 'utf8');
  await fs.rename(temp, EVIDENCE_FILE);
}

function baseRun(overrides) {
  return {
    runner: kind === 'flutter' ? 'flutter' : 'python',
    label: kind === 'flutter' ? 'Flutter test suite' : 'Python contract suite',
    status: 'BLOCKED',
    total: 0,
    passed: 0,
    failed: 0,
    skipped: 0,
    notRun: 0,
    durationMs: 0,
    executedAt: new Date().toISOString(),
    command: kind === 'flutter' ? 'flutter test --reporter json' : 'python -m pytest -q --junitxml=…',
    source: 'admin/data/evidence/test-runs.json',
    exitCode: null,
    suites: 0,
    tests: [],
    ...overrides,
  };
}

function runFlutter() {
  return new Promise(async (resolve) => {
    const startedAt = Date.now();
    const command = process.platform === 'win32' ? 'flutter.bat' : 'flutter';
    const child = spawn(command, ['test', '--reporter', 'json'], {
      cwd: REPO_ROOT,
      shell: process.platform === 'win32',
      env: process.env,
      windowsHide: true,
    });
    let lineBuffer = '';
    const tests = new Map();
    const suites = new Map();
    let errors = [];
    let lastSuite = null;

    const consume = (line) => {
      if (!line.trim().startsWith('{')) return;
      let event;
      try {
        event = JSON.parse(line);
      } catch {
        return;
      }
      if (event.type === 'suite') {
        suites.set(event.suite.id, event.suite.path);
      } else if (event.type === 'testStart') {
        lastSuite = event.test.suiteID;
        tests.set(event.test.id, {
          id: `flutter:${event.test.id}`,
          name: event.test.name,
          suite: suites.get(event.test.suiteID) || '',
          group: groupForFlutter(suites.get(event.test.suiteID)),
          result: 'passed',
          durationMs: 0,
          start: event.time,
        });
      } else if (event.type === 'testDone') {
        const test = tests.get(event.testID);
        if (!test) return;
        test.durationMs = Math.max(0, event.time - (test.start || event.time));
        if (event.skipped) test.result = 'skipped';
        else if (event.result !== 'success') test.result = 'failed';
      } else if (event.type === 'error') {
        const test = tests.get(event.testID);
        if (!test) return;
        test.result = 'failed';
        test.error = event.error || 'Unknown test error';
        test.stackTrace = event.stackTrace || '';
        errors.push({ test: test.name, error: event.error });
      }
    };

    child.stdout.on('data', (chunk) => {
      lineBuffer += chunk.toString('utf8');
      const lines = lineBuffer.split(/\r?\n/);
      lineBuffer = lines.pop() || '';
      for (const line of lines) consume(line);
    });
    child.stderr.on('data', () => undefined);

    child.on('error', async (error) => {
      const run = baseRun({
        status: 'BLOCKED',
        durationMs: Date.now() - startedAt,
        note: `Flutter could not start: ${error.message}`,
      });
      await writeEvidence(run);
      console.error(run.note);
      resolve(1);
    });

    child.on('exit', async (code) => {
      if (lineBuffer) consume(lineBuffer);
      const realTests = [...tests.values()].filter((test) => !test.name.startsWith('loading '));
      const failed = realTests.filter((test) => test.result === 'failed').length;
      const skipped = realTests.filter((test) => test.result === 'skipped').length;
      const passed = realTests.filter((test) => test.result === 'passed').length;
      const run = baseRun({
        status: code === 0 && failed === 0 && realTests.length > 0 ? 'PASS' : failed > 0 ? 'FAIL' : 'BLOCKED',
        total: realTests.length,
        passed,
        failed,
        skipped,
        durationMs: Date.now() - startedAt,
        executedAt: new Date().toISOString(),
        exitCode: code,
        suites: new Set(realTests.map((test) => test.suite).filter(Boolean)).size,
        tests: realTests.map(({ start, ...test }) => test),
        note:
          realTests.length === 0
            ? 'No test cases were reported. Check the Flutter test output.'
            : `${realTests.length} tests across ${new Set(realTests.map((t) => t.suite).filter(Boolean)).size} suites.`,
      });
      await writeEvidence(run);
      console.log(`Flutter: ${passed} passed, ${failed} failed, ${skipped} skipped, ${realTests.length} total.`);
      resolve(failed > 0 || code !== 0 ? 1 : 0);
    });
  });
}

function arrayify(value) {
  if (!value) return [];
  return Array.isArray(value) ? value : [value];
}

function runPython() {
  return new Promise(async (resolve) => {
    const startedAt = Date.now();
    const xmlPath = path.join(ADMIN_ROOT, '.data', 'pytest-junit.xml');
    await fs.mkdir(path.dirname(xmlPath), { recursive: true });
    const command = process.platform === 'win32' ? 'py' : 'python3';
    const args = ['-m', 'pytest', '-q', `--junitxml=${xmlPath}`];
    const child = spawn(command, args, {
      cwd: REPO_ROOT,
      env: process.env,
      windowsHide: true,
    });
    let stderr = '';
    child.stderr.on('data', (chunk) => {
      stderr += chunk.toString('utf8').slice(-4000);
    });
    child.stdout.on('data', () => undefined);

    child.on('error', async (error) => {
      const run = baseRun({
        status: 'BLOCKED',
        executedAt: new Date().toISOString(),
        durationMs: Date.now() - startedAt,
        note: `Python could not start: ${error.message}`,
      });
      await writeEvidence(run);
      console.error(run.note);
      resolve(1);
    });

    child.on('exit', async (code) => {
      let tests = [];
      let parseNote = '';
      try {
        const xml = await fs.readFile(xmlPath, 'utf8');
        const parser = new XMLParser({
          ignoreAttributes: false,
          attributeNamePrefix: '@_',
          textNodeName: '#text',
        });
        const parsed = parser.parse(xml);
        const cases = arrayify(parsed?.testsuites?.testsuite).flatMap((suite) =>
          arrayify(suite?.testcase),
        );
        tests = cases.map((testCase, index) => {
          const failure = arrayify(testCase.failure)[0];
          const error = arrayify(testCase.error)[0];
          const skipped = arrayify(testCase.skipped)[0];
          const result = failure || error ? 'failed' : skipped ? 'skipped' : 'passed';
          const failureText = failure?.['#text'] || failure || error?.['#text'] || error || '';
          return {
            id: `python:${testCase['@_classname'] || 'unknown'}#${testCase['@_name'] || index}`,
            name: testCase['@_name'] || `test_${index}`,
            suite: `tests/python/${String(testCase['@_classname'] || '').split('.')[1] || 'unknown'}.py`,
            group: groupForPython(testCase['@_classname']),
            result,
            durationMs: Math.round(Number(testCase['@_time'] || 0) * 1000),
            error: result === 'failed' ? String(failureText).slice(0, 4000) : undefined,
            stackTrace: result === 'failed' ? String(failureText).slice(0, 12000) : undefined,
          };
        });
      } catch (error) {
        parseNote = `JUnit XML could not be parsed: ${error.message}`;
      }
      const failed = tests.filter((test) => test.result === 'failed').length;
      const skipped = tests.filter((test) => test.result === 'skipped').length;
      const passed = tests.filter((test) => test.result === 'passed').length;
      const run = baseRun({
        status: code === 0 && failed === 0 && tests.length > 0 ? 'PASS' : failed > 0 ? 'FAIL' : 'BLOCKED',
        total: tests.length,
        passed,
        failed,
        skipped,
        durationMs: Date.now() - startedAt,
        executedAt: new Date().toISOString(),
        exitCode: code,
        suites: new Set(tests.map((test) => test.suite)).size,
        tests,
        note: parseNote || `${tests.length} pytest cases. ${stderr ? stderr.split(/\r?\n/).slice(-3).join(' ') : ''}`.trim(),
      });
      await writeEvidence(run);
      console.log(`Python: ${passed} passed, ${failed} failed, ${skipped} skipped, ${tests.length} total.`);
      resolve(failed > 0 || code !== 0 ? 1 : 0);
    });
  });
}

const exitCode = kind === 'python' ? await runPython() : await runFlutter();
process.exit(exitCode);
