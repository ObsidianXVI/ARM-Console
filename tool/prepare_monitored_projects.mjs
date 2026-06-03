#!/usr/bin/env node

import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { createInterface } from 'node:readline/promises';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const SCRIPT_DIR = resolve(fileURLToPath(new URL('.', import.meta.url)));
const ROOT_DIR = resolve(SCRIPT_DIR, '..');
const DEFAULT_PROJECTS_FILE = resolve(ROOT_DIR, 'projects.json');

const REQUIRED_SERVICES = [
  {
    service: 'firestore.googleapis.com',
    label: 'Cloud Firestore',
    reason: 'ARM telemetry issues and cases are stored in Firestore.',
  },
  {
    service: 'storage.googleapis.com',
    label: 'Cloud Storage',
    reason: 'ARM screenshots and other evidence assets are stored in Cloud Storage.',
  },
  {
    service: 'identitytoolkit.googleapis.com',
    label: 'Firebase Authentication',
    reason: 'Google sign-in and ID tokens depend on Firebase Auth / Identity Toolkit.',
  },
];

async function main() {
  const args = parseArgs(process.argv.slice(2));
  const projectsFile = resolve(process.cwd(), args.projectsFile ?? DEFAULT_PROJECTS_FILE);

  ensureCommandExists('gcloud');
  const activeAccount = getActiveGcloudAccount();
  if (!activeAccount) {
    throw new Error(
      'No active gcloud account found. Run `gcloud auth login` or `gcloud auth application-default login` first.',
    );
  }

  const projects = loadProjects(projectsFile, args.projectNames);
  if (projects.length === 0) {
    throw new Error(`No target projects found in ${projectsFile}`);
  }

  const rl = createInterface({
    input: process.stdin,
    output: process.stdout,
  });

  try {
    banner(
      `Preparing ${projects.length} monitored project${projects.length === 1 ? '' : 's'} using ${projectsFile}`,
    );
    println(`Active gcloud account: ${activeAccount}`);
    println(
      'This script checks Firebase-side prerequisites for each monitored project and asks before it enables missing services or creates missing infrastructure.',
    );
    println('It does not modify monitored-project app code or console registry data.');
    println('');

    for (const project of projects) {
      await prepareProject(rl, project);
    }
  } finally {
    rl.close();
  }
}

async function prepareProject(rl, project) {
  banner(`Project: ${project.name} (${project.projectId})`);
  println(`Auth domain: ${project.authDomain || '(not set)'}`);
  println(`Storage bucket: ${project.storageBucket || '(not set)'}`);

  const missingConfig = REQUIRED_CONFIG_FIELDS.filter((field) => !project[field]);
  if (missingConfig.length > 0) {
    println(`[blocked] Missing required Firebase config fields: ${missingConfig.join(', ')}`);
    println('Add these values to the project entry before rerunning this script.');
    println('');
    return;
  }

  println('[checked] Required Firebase client config fields are present.');

  const enabledServices = await listEnabledServices(project.projectId);
  for (const entry of REQUIRED_SERVICES) {
    const isEnabled = enabledServices.has(entry.service);
    println(
      `${isEnabled ? '[ok]' : '[missing]'} ${entry.label}: ${entry.service} ${isEnabled ? 'is enabled' : 'is not enabled'}`,
    );
    println(`        ${entry.reason}`);
    if (!isEnabled) {
      const shouldEnable = await askYesNo(
        rl,
        `Enable ${entry.label} for ${project.projectId} now?`,
      );
      if (shouldEnable) {
        println(`--> enabling ${entry.service} on ${project.projectId}`);
        runGcloud(
          [
            'services',
            'enable',
            entry.service,
            '--project',
            project.projectId,
            '--quiet',
          ],
          { stdio: 'inherit' },
        );
        println(`[done] ${entry.label} enabled.`);
      } else {
        println(`[skipped] ${entry.label} left disabled.`);
      }
    }
  }

  const firestoreState = describeFirestoreDatabase(project.projectId);
  if (firestoreState.ok) {
    println('[ok] Firestore database exists.');
  } else {
    println(`[missing] Firestore database not found: ${firestoreState.message}`);
    const shouldCreate = await askYesNo(
      rl,
      `Create a native Firestore database for ${project.projectId} now?`,
    );
    if (shouldCreate) {
      const location = await askText(
        rl,
        'Firestore location to use (for example nam5 or us-central1):',
      );
      if (!location.trim()) {
        println('[skipped] No location provided, so the database was not created.');
      } else {
        println(`--> creating Firestore database in ${location.trim()}`);
        runGcloud(
          [
            'firestore',
            'databases',
            'create',
            '--project',
            project.projectId,
            '--location',
            location.trim(),
          ],
          { stdio: 'inherit' },
        );
        println('[done] Firestore database created.');
      }
    } else {
      println('[skipped] Firestore database creation was declined.');
    }
  }

  if (project.storageBucket) {
    const bucketState = describeBucket(project.projectId, project.storageBucket);
    if (bucketState.ok) {
      println('[ok] Storage bucket exists and is reachable.');
    } else {
      println(`[missing] Storage bucket not found or not reachable: ${bucketState.message}`);
      const shouldCreateBucket = await askYesNo(
        rl,
        `Create bucket gs://${project.storageBucket} now?`,
      );
      if (shouldCreateBucket) {
        const location = await askText(
          rl,
          'Cloud Storage location to use (for example us or us-central1):',
        );
        if (!location.trim()) {
          println('[skipped] No location provided, so the bucket was not created.');
        } else {
          println(`--> creating gs://${project.storageBucket} in ${location.trim()}`);
          runGcloud(
            [
              'storage',
              'buckets',
              'create',
              `gs://${project.storageBucket}`,
              '--project',
              project.projectId,
              '--location',
              location.trim(),
              '--uniform-bucket-level-access',
              '--public-access-prevention',
            ],
            { stdio: 'inherit' },
          );
          println('[done] Storage bucket created.');
        }
      } else {
        println('[skipped] Storage bucket creation was declined.');
      }
    }
  } else {
    println(
      '[warn] No storage bucket is configured, so screenshot/evidence asset reads cannot be validated yet.',
    );
  }

  println('');
  println('Summary of actions for this project:');
  println(' - Verified the Firebase client config needed by the monitored app.');
  println(' - Checked required Firebase/Google Cloud services.');
  println(' - Ensured Firestore exists, or offered to create it.');
  println(' - Checked the configured Storage bucket, or offered to create it.');
  println(' - Left app-specific telemetry rules and instrumentation untouched.');
  println('');
}

function loadProjects(filePath, projectNames) {
  const raw = JSON.parse(readFileSync(filePath, 'utf8'));
  const entries = Array.isArray(raw)
    ? raw.map((item) => [item.name ?? item.projectId, item])
    : Object.entries(raw);

  return entries
    .map(([name, config]) => normalizeProject(name, config))
    .filter((project) => {
      if (projectNames.length === 0) {
        return true;
      }
      return projectNames.has(project.name) || projectNames.has(project.projectId);
    });
}

function normalizeProject(name, config) {
  return {
    name,
    projectId: String(config.projectId ?? '').trim(),
    apiKey: String(config.apiKey ?? '').trim(),
    appId: String(config.appId ?? '').trim(),
    messagingSenderId: String(config.messagingSenderId ?? '').trim(),
    authDomain: String(config.authDomain ?? '').trim(),
    storageBucket: String(config.storageBucket ?? '').trim(),
  };
}

function parseArgs(argv) {
  const projectNames = new Set();
  let projectsFile = null;

  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    if (arg === '--projects-file') {
      projectsFile = argv[++index];
    } else if (arg === '--project') {
      projectNames.add(argv[++index]);
    } else if (arg === '--help' || arg === '-h') {
      printHelpAndExit();
    } else {
      throw new Error(`Unknown argument: ${arg}`);
    }
  }

  return {
    projectsFile,
    projectNames,
  };
}

function printHelpAndExit() {
  println('Usage: node tool/prepare_monitored_projects.mjs [--projects-file PATH] [--project NAME_OR_ID]');
  println('');
  println('Examples:');
  println('  node tool/prepare_monitored_projects.mjs');
  println('  node tool/prepare_monitored_projects.mjs --project "Zeaus Marketing"');
  process.exit(0);
}

function ensureCommandExists(command) {
  const result = spawnSync(command, ['--version'], { encoding: 'utf8' });
  if (result.error) {
    throw new Error(`Required command not found: ${command}`);
  }
}

function getActiveGcloudAccount() {
  const result = spawnSync(
    'gcloud',
    ['auth', 'list', '--filter=status:ACTIVE', '--format=value(account)'],
    { encoding: 'utf8' },
  );
  if (result.status !== 0) {
    return '';
  }
  return (result.stdout ?? '').trim();
}

function listEnabledServices(projectId) {
  const result = runGcloud(
    [
      'services',
      'list',
      '--enabled',
      '--project',
      projectId,
      '--format=json(name)',
    ],
    { allowFailure: true },
  );
  if (!result.ok) {
    return new Set();
  }
  try {
    const parsed = JSON.parse(result.stdout || '[]');
    return new Set(parsed.map((item) => item.name));
  } catch {
    return new Set();
  }
}

function describeFirestoreDatabase(projectId) {
  const result = runGcloud(
    ['firestore', 'databases', 'describe', '--project', projectId, '--format=json'],
    { allowFailure: true },
  );
  if (result.ok) {
    return { ok: true, message: '' };
  }
  return { ok: false, message: compactError(result.stderr || result.stdout || 'unknown error') };
}

function describeBucket(projectId, bucketName) {
  const result = runGcloud(
    [
      'storage',
      'buckets',
      'describe',
      `gs://${bucketName}`,
      '--project',
      projectId,
      '--format=json(name)',
    ],
    { allowFailure: true },
  );
  if (result.ok) {
    return { ok: true, message: '' };
  }
  return { ok: false, message: compactError(result.stderr || result.stdout || 'unknown error') };
}

function runGcloud(args, options = {}) {
  const result = spawnSync('gcloud', args, {
    encoding: 'utf8',
    stdio: options.stdio ?? ['ignore', 'pipe', 'pipe'],
  });
  if (options.allowFailure) {
    return {
      ok: result.status === 0,
      stdout: result.stdout ?? '',
      stderr: result.stderr ?? '',
    };
  }
  if (result.status !== 0) {
    throw new Error(
      `Command failed: gcloud ${args.join(' ')}\n${result.stderr || result.stdout || 'unknown error'}`,
    );
  }
  return {
    ok: true,
    stdout: result.stdout ?? '',
    stderr: result.stderr ?? '',
  };
}

async function askYesNo(rl, question) {
  while (true) {
    const answer = (await rl.question(`${question} [y/N] `)).trim().toLowerCase();
    if (answer === '' || answer === 'n' || answer === 'no') {
      return false;
    }
    if (answer === 'y' || answer === 'yes') {
      return true;
    }
    println('Please answer y or n.');
  }
}

async function askText(rl, question) {
  return rl.question(`${question} `);
}

function compactError(message) {
  return String(message).replace(/\s+/g, ' ').trim();
}

function banner(message) {
  println('');
  println('============================================================');
  println(message);
  println('============================================================');
}

function println(message = '') {
  process.stdout.write(`${message}\n`);
}

const REQUIRED_CONFIG_FIELDS = ['projectId', 'apiKey', 'appId', 'messagingSenderId'];

main().catch((error) => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
