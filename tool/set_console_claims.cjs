#!/usr/bin/env node

function parseArgs(argv) {
  const options = {
    claimKeys: ['arm_console_superuser'],
  };

  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    switch (arg) {
      case '--help':
      case '-h':
        options.help = true;
        break;
      case '--email':
        options.email = argv[++index];
        break;
      case '--uid':
        options.uid = argv[++index];
        break;
      case '--project':
        options.projectId = argv[++index];
        break;
      case '--claim':
        options.claimKeys = argv[++index]
            .split(',')
            .map((value) => value.trim())
            .filter((value) => value.length > 0);
        break;
      case '--value':
        options.value = argv[++index];
        break;
      case '--remove':
        options.remove = true;
        break;
      case '--revoke-refresh-tokens':
        options.revokeRefreshTokens = true;
        break;
      default:
        throw new Error(`Unknown argument: ${arg}`);
    }
  }

  return options;
}

function printUsage() {
  console.error(
    [
      'Usage:',
      '  bash tool/set_console_claims.sh --project <firebase-project-id> --email <user@example.com>',
      '  bash tool/set_console_claims.sh --project <firebase-project-id> --uid <firebase-uid>',
      '',
      'Options:',
      '  --claim <comma,separated,claims>   Default: arm_console_superuser',
      '  --value <json-literal>             Default: true',
      '  --remove                           Remove the listed claims instead of setting them',
      '  --revoke-refresh-tokens            Revoke refresh tokens after updating claims',
    ].join('\n'),
  );
}

function parseValue(rawValue) {
  if (rawValue == null) {
    return true;
  }

  try {
    return JSON.parse(rawValue);
  } catch (_) {
    return rawValue;
  }
}

function serializeClaims(claims) {
  return JSON.stringify(claims, null, 2);
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  if (options.help) {
    printUsage();
    return;
  }
  if (!options.projectId || (!options.email && !options.uid)) {
    printUsage();
    process.exitCode = 1;
    return;
  }

  if (!options.email && !options.uid) {
    throw new Error('Provide either --email or --uid.');
  }
  if (options.email && options.uid) {
    throw new Error('Provide only one of --email or --uid.');
  }
  if (!options.claimKeys || options.claimKeys.length == 0) {
    throw new Error('At least one claim key is required.');
  }

  const { initializeApp, applicationDefault, getApps } = require('firebase-admin/app');
  const { getAuth } = require('firebase-admin/auth');

  if (getApps().length == 0) {
    initializeApp({
      credential: applicationDefault(),
      projectId: options.projectId,
    });
  }

  const auth = getAuth();
  const user = options.email
    ? await auth.getUserByEmail(options.email)
    : await auth.getUser(options.uid);
  const nextClaims = { ...(user.customClaims || {}) };

  if (options.remove) {
    for (const claimKey of options.claimKeys) {
      delete nextClaims[claimKey];
    }
  } else {
    const value = parseValue(options.value);
    for (const claimKey of options.claimKeys) {
      nextClaims[claimKey] = value;
    }
  }

  await auth.setCustomUserClaims(
    user.uid,
    Object.keys(nextClaims).length == 0 ? null : nextClaims,
  );

  if (options.revokeRefreshTokens) {
    await auth.revokeRefreshTokens(user.uid);
  }

  console.log(
    JSON.stringify(
      {
        uid: user.uid,
        email: user.email,
        claims: nextClaims,
        removed: options.remove === true,
        refreshTokensRevoked: options.revokeRefreshTokens === true,
      },
      null,
      2,
    ),
  );
}

main().catch((error) => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
