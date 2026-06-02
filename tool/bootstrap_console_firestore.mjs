#!/usr/bin/env node

import { execFileSync } from "node:child_process";
import { createServer } from "node:http";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

const cwd = process.cwd();
const envPath = resolve(cwd, ".env");
const projectsPath = resolve(cwd, "projects.json");

function parseDotEnv(source) {
  const values = {};
  for (const rawLine of source.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith("#")) {
      continue;
    }
    const separatorIndex = line.indexOf("=");
    if (separatorIndex <= 0) {
      continue;
    }
    const key = line.slice(0, separatorIndex).trim();
    let value = line.slice(separatorIndex + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    values[key] = value;
  }
  return values;
}

function slugify(value) {
  return value
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

function activeGcloudEmail() {
  try {
    return execFileSync(
      "gcloud",
      [
        "auth",
        "list",
        "--filter=status:ACTIVE",
        "--format=value(account)",
      ],
      { encoding: "utf8" },
    ).trim();
  } catch {
    return "";
  }
}

const envValues = parseDotEnv(readFileSync(envPath, "utf8"));
const projectEntries = JSON.parse(readFileSync(projectsPath, "utf8"));
const bootstrapEmail = process.argv[2] || activeGcloudEmail();

if (!bootstrapEmail) {
  throw new Error(
    "No bootstrap email found. Pass one as the first argument or configure an active gcloud account.",
  );
}

const firebaseConfig = {
  apiKey: envValues.FB_API_KEY,
  authDomain: envValues.FB_AUTH_DOMAIN,
  projectId: envValues.FB_PROJECT_ID,
  storageBucket: envValues.FB_STORAGE_BUCKET,
  messagingSenderId: envValues.FB_MESSAGING_SENDER_ID,
  appId: envValues.FB_APP_ID,
  measurementId: envValues.FB_MEASUREMENT_ID || undefined,
};

for (const [key, value] of Object.entries(firebaseConfig)) {
  if (!value && ["apiKey", "projectId", "messagingSenderId", "appId"].includes(key)) {
    throw new Error(`Missing required Firebase config value: ${key}`);
  }
}

const consoleProjects = Object.entries(projectEntries).map(([name, config]) => ({
  id: slugify(name),
  name,
  environment: "production",
  description: "Bootstrapped from local projects.json.",
  firebase: {
    apiKey: config.apiKey,
    appId: config.appId,
    messagingSenderId: config.messagingSenderId,
    projectId: config.projectId,
    authDomain: config.authDomain || null,
    databaseUrl: config.databaseUrl || null,
    storageBucket: config.storageBucket || null,
    measurementId: config.measurementId || null,
    androidClientId: config.androidClientId || null,
    iosClientId: config.iosClientId || null,
    iosBundleId: config.iosBundleId || null,
  },
  developerEmails: [bootstrapEmail],
  viewerEmails: [],
  isReadOnlyConsole: true,
  connection: {
    status: "unknown",
    summary:
      "Bootstrapped from local projects.json. Run validation in the console to confirm live access.",
    checkedAt: null,
  },
}));

const payload = {
  firebaseConfig,
  bootstrapEmail,
  consoleProjects,
  accessProjectIds: consoleProjects.map((project) => project.id).sort(),
};

function htmlDocument(data) {
  const json = JSON.stringify(data);
  return `<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>ARM Console Firestore Bootstrap</title>
    <style>
      :root { color-scheme: light; font-family: ui-sans-serif, system-ui, sans-serif; }
      body { margin: 0; background: #f4f7fb; color: #13243a; }
      main { max-width: 760px; margin: 48px auto; padding: 32px; background: white; border-radius: 20px; box-shadow: 0 18px 50px rgba(19,36,58,.12); }
      h1 { margin-top: 0; font-size: 28px; }
      p, li { line-height: 1.5; }
      button { border: 0; background: #0b57d0; color: white; padding: 14px 18px; border-radius: 999px; font-size: 15px; cursor: pointer; }
      button[disabled] { opacity: .6; cursor: wait; }
      code, pre { font-family: ui-monospace, SFMono-Regular, monospace; }
      pre { padding: 16px; background: #0f172a; color: #e2e8f0; border-radius: 16px; overflow: auto; }
      .status { margin-top: 20px; padding: 16px; border-radius: 16px; background: #eef4ff; }
      .error { background: #fff1f2; color: #9f1239; }
      .ok { background: #ecfdf3; color: #166534; }
    </style>
  </head>
  <body>
    <main>
      <h1>ARM Console Firestore Bootstrap</h1>
      <p>This one-time page signs into the <code>${data.firebaseConfig.projectId}</code> Firebase project and seeds the console registry collections the app expects.</p>
      <ul>
        <li>Bootstrap email: <code>${data.bootstrapEmail}</code></li>
        <li>Projects to seed: <code>${data.consoleProjects.map((project) => project.id).join(", ")}</code></li>
      </ul>
      <button id="sign-in">Sign in and seed Firestore</button>
      <div id="status" class="status">Waiting for sign-in.</div>
      <pre id="output">${json}</pre>
    </main>
    <script type="module">
      import { initializeApp } from 'https://www.gstatic.com/firebasejs/12.13.0/firebase-app.js';
      import { getAuth, GoogleAuthProvider, signInWithPopup } from 'https://www.gstatic.com/firebasejs/12.13.0/firebase-auth.js';
      import { getFirestore, writeBatch, doc, serverTimestamp } from 'https://www.gstatic.com/firebasejs/12.13.0/firebase-firestore.js';

      const payload = ${json};
      const status = document.getElementById('status');
      const button = document.getElementById('sign-in');
      const app = initializeApp(payload.firebaseConfig);
      const auth = getAuth(app);
      const db = getFirestore(app);

      function setStatus(message, className = '') {
        status.textContent = message;
        status.className = 'status ' + className;
      }

      button.addEventListener('click', async () => {
        button.disabled = true;
        setStatus('Opening Google sign-in…');
        try {
          const provider = new GoogleAuthProvider();
          provider.setCustomParameters({ prompt: 'select_account' });
          const credential = await signInWithPopup(auth, provider);
          const user = credential.user;
          const email = (user.email || '').trim().toLowerCase();
          if (!user.emailVerified) {
            throw new Error('Signed-in account must have a verified email.');
          }
          if (email !== payload.bootstrapEmail.toLowerCase()) {
            throw new Error('Signed-in email does not match the bootstrap email.');
          }

          setStatus('Writing console_projects and console_access…');
          const batch = writeBatch(db);
          for (const project of payload.consoleProjects) {
            batch.set(doc(db, 'console_projects', project.id), {
              ...project,
              createdAt: serverTimestamp(),
              updatedAt: serverTimestamp(),
              createdBy: email,
              updatedBy: email,
            }, { merge: true });
          }
          batch.set(doc(db, 'console_access', email), {
            email,
            developerProjectIds: payload.accessProjectIds,
            viewerProjectIds: [],
            projectIds: payload.accessProjectIds,
            updatedAt: serverTimestamp(),
            updatedBy: email,
          }, { merge: true });
          await batch.commit();
          setStatus('Seed complete. You can return to the ARM Console app and sign in again.', 'ok');
        } catch (error) {
          console.error(error);
          setStatus(String(error?.message || error), 'error');
        } finally {
          button.disabled = false;
        }
      });
    </script>
  </body>
</html>`;
}

const server = createServer((request, response) => {
  response.writeHead(200, { "content-type": "text/html; charset=utf-8" });
  response.end(htmlDocument(payload));
});

server.listen(0, "127.0.0.1", () => {
  const address = server.address();
  if (!address || typeof address === "string") {
    throw new Error("Could not start bootstrap server.");
  }

  process.stdout.write(
    `Bootstrap page ready for ${bootstrapEmail} at http://127.0.0.1:${address.port}\n`,
  );
});
