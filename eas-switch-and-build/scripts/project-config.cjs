const { execFileSync } = require('node:child_process');
const { readFileSync, writeFileSync } = require('node:fs');
const { resolve } = require('node:path');

function readJson(file) {
  try {
    return JSON.parse(readFileSync(file, 'utf8'));
  } catch {
    throw new Error(`Could not read valid JSON from ${file}.`);
  }
}

function resolveProfile(profiles, name, depth = 0) {
  if (depth >= 5) {
    throw new Error('Build profile inheritance exceeds the EAS limit or contains a cycle.');
  }
  if (!Object.hasOwn(profiles, name) || !profiles[name]) {
    throw new Error(`Build profile "${name}" is missing from eas.json.`);
  }

  const profile = profiles[name];
  if (!profile.extends) {
    return profile;
  }

  const base = resolveProfile(profiles, profile.extends, depth + 1);
  return {
    ...base,
    ...profile,
    env: { ...base.env, ...profile.env },
    android: {
      ...base.android,
      ...profile.android,
      env: { ...base.android?.env, ...profile.android?.env },
    },
  };
}

function expoConfig(env = {}) {
  const output = execFileSync('npx', ['--no-install', 'expo', 'config', '--json'], {
    encoding: 'utf8',
    env: { ...process.env, ...env, EXPO_NO_DOTENV: '1' },
    stdio: ['ignore', 'pipe', 'inherit'],
  });

  try {
    return JSON.parse(output);
  } catch {
    throw new Error('Expo config did not return valid JSON.');
  }
}

function androidBuildConfig(profile, firebaseFile) {
  const file = resolve(firebaseFile);
  const firebase = readJson(file);
  const firebaseProject = firebase.project_info?.project_id;
  if (!firebaseProject || !Array.isArray(firebase.client) || firebase.private_key) {
    throw new Error(`Expected a Firebase client google-services.json at ${file}.`);
  }

  const env = { ...profile.env, ...profile.android?.env };
  if (Object.hasOwn(env, 'GOOGLE_SERVICES_JSON')) {
    throw new Error('Remove the build profile env override for GOOGLE_SERVICES_JSON so EAS can provide the secret file.');
  }
  const probe = `${file}.eas-config-check`;
  const android = expoConfig({ ...env, GOOGLE_SERVICES_JSON: probe }).android;
  if (!android?.googleServicesFile || resolve(android.googleServicesFile) !== probe) {
    throw new Error('Configure android.googleServicesFile to use process.env.GOOGLE_SERVICES_JSON with a local fallback.');
  }

  const packageName = android.package;
  const hasMatchingClient = firebase.client.some(
    (client) => client?.client_info?.android_client_info?.package_name === packageName,
  );
  if (!packageName || !hasMatchingClient) {
    throw new Error(`The Firebase client file does not include the build's Android package "${packageName}".`);
  }

  const { environment, distribution = 'store', developmentClient } = {
    ...profile,
    ...profile.android,
  };
  const defaultEnvironment = distribution === 'store'
    ? 'production'
    : developmentClient ? 'development' : 'preview';
  return [packageName, environment ?? defaultEnvironment, firebaseProject];
}

function inspect(platform, profileName, firebaseFile) {
  const { build = {} } = readJson('eas.json');
  const profile = resolveProfile(build, profileName);
  const projectId = expoConfig().extra?.eas?.projectId ?? '';
  const android = platform === 'ios'
    ? ['', '', '']
    : androidBuildConfig(profile, firebaseFile);
  // Keep a final line so Bash can read empty metadata fields.
  process.stdout.write([projectId, ...android, 'end'].join('\n'));
}

function unlink(resolvedProjectId) {
  const config = readJson('app.json');
  const expo = config.expo ?? config;
  const projectId = expo.extra?.eas?.projectId ?? '';
  if (projectId !== resolvedProjectId) {
    throw new Error('The EAS project ID comes from dynamic config. Update its source before relinking.');
  }
  if (projectId) {
    delete expo.extra.eas.projectId;
  }
  delete expo.owner;
  writeFileSync('app.json', `${JSON.stringify(config, null, 2)}\n`);
}

try {
  const [action, ...args] = process.argv.slice(2);
  if (action === 'inspect') {
    inspect(...args);
  } else if (action === 'unlink') {
    unlink(...args);
  } else {
    throw new Error('Unknown project config action.');
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
