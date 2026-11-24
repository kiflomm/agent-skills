---
name: eas-switch-and-build
description: >-
  Switch EAS CLI to the Expo account signed in to the user's browser. Use when
  asked to log out of or switch EAS accounts, build under another Expo account,
  or do the EAS account switch and build. For a build, verify the project link,
  upload google-services.json, queue the build, and check Android FCM V1.
---

# Switch EAS account and build

Work from the Expo app directory. Default to Android and the `production` build profile. Honor any platform, profile, or Expo project owner the user specifies. For a logout-only or login-only request, stop after the requested account action.

## Switch the CLI session

Run these commands with `EXPO_TOKEN` unset for the command process so EAS uses the browser-backed session. Record the first line of `eas whoami` as the old username. Skip logout if EAS reports there is no active session.

```bash
eas whoami
eas logout
eas login --device --non-interactive
```

Keep the Expo approval URL and the request ID from the CLI's resume command. Use the user's signed-in browser, such as Chrome. If browser controls can access that session, open the URL in a new tab, click **Continue**, read the account shown, and tell the user which account is about to be used. Check the expected account, application `eas-cli`, and platform `linux` for a Linux terminal before clicking **Approve**. Read the match number and close the tab.

If the signed-in session is unavailable through browser controls, give the user the approval URL and ask them to confirm the account, application, and platform in their browser, approve, and return the username and any match number. Resume the same request in the same CLI environment. Add `--match` when Expo displayed a number.

```bash
eas login --device --non-interactive --resume "$request_id" --match "$match_number"
eas whoami
```

Compare the first line of `eas whoami` to the approved username before changing the project or starting a build.

## Link the project and queue the build

For Android, check that `app.config.js` or the project's existing dynamic config uses `process.env.GOOGLE_SERVICES_JSON` for `android.googleServicesFile`. Add the mapping with the local file path as a fallback if needed, preserving the existing config. Find the app's local client `google-services.json` before proceeding.

Run the bundled [helper](scripts/eas-switch-and-build.sh) from the app directory using its absolute path. It accepts `--help`. A person in a terminal can omit `--skip-login` to use the interactive device flow.

```bash
env -u EXPO_TOKEN bash /path/to/eas-switch-and-build/scripts/eas-switch-and-build.sh \
  --skip-login --expected-user "$approved_username"
```

Use `--platform`, `--profile`, or `--google-services-file` for overrides. Pass `--account` when the user wants the build under a particular Expo owner, including the newly signed-in account if they asked to move the build there. The helper keeps an accessible link by default. If the new login cannot access the old project, it clears `extra.eas.projectId` and `owner` in `app.json`, runs `eas init --force` for the signed-in account or explicit owner, and verifies the result before uploading.

If dynamic config owns the link fields, set the intended owner and project ID at their source. If the target project needs to be created, temporarily clear the stale link at its source and run `eas init --force --account "$owner" --non-interactive --no-icon`. If EAS prints the ID and asks for a manual config edit, apply that ID and verify the link with `eas project:info` before retrying the helper.

The helper uploads the Android file as a project-scoped secret named `GOOGLE_SERVICES_JSON` in the Android build profile's effective EAS environment. It queues the build with `--no-wait`. Allow about 10 minutes for submission and capture the build URL. If submission ends ambiguously, check recent builds on the target project before retrying. If EAS requires interactive signing setup, use the app's intended signing credentials before retrying. Review the config diff against the starting state before reporting.

## Check Android FCM V1

After queueing the build, open the linked project's credentials in the signed-in browser.

```text
https://expo.dev/accounts/<owner>/projects/<slug>/credentials/android/<package>
```

Under **FCM V1 service account key**, record the Firebase Project ID and Private key ID if present. Compare the project ID to `project_info.project_id` in the uploaded client file. For Tugza Edu the expected value is `tugzaedu`. If browser access is unavailable, use the read-only credentials display in `eas credentials -p android` when interactive access is available. Report an unavailable check as unverified.

If the key is missing or mismatched, report it. Upload a private service account key only with the user's explicit approval. The user can also upload the appropriate JSON through `eas credentials -p android` → **Google Service Account** → **FCM V1**. For Tugza Edu the file may be named `tugzaedu-firebase-adminsdk-fbsvc-*.json`.

## Report

- Old and new EAS usernames and the linked Expo project if a build was requested.
- Build URL and submission status for each requested platform.
- Android FCM V1 status and available key metadata.
- Uncommitted `app.json` changes to `projectId`, `owner`, and `versionCode`, plus any other config edits you made.
- When relinked to a different project, explain that the old project's environment variables stay with the old project. A build log about missing plaintext and sensitive variables covers those visibility levels. The secret file upload is verified separately by the upload command.

[Expo CLI reference](https://docs.expo.dev/eas/cli/) · [Environment variables](https://docs.expo.dev/eas/environment-variables/manage/) · [FCM V1 credentials](https://docs.expo.dev/push-notifications/fcm-credentials/)
