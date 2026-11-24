#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: eas-switch-and-build.sh [options]

Run from the Expo app directory with EAS CLI, Node.js, npm, and app dependencies installed.
By default, log in interactively and queue an Android production build.

  --skip-login                 Use the active EAS session and queue without prompts
  --expected-user USERNAME     Require this EAS username before continuing
  --account OWNER              Require this Expo project owner, relinking if needed
  --platform android|ios|all   Build platform (default: android)
  --profile PROFILE            Build profile from eas.json (default: production)
  --google-services-file PATH  Firebase client file (default: ./google-services.json)
  -h, --help                   Show this help
EOF
}

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

need_value() {
  [[ -n "${2:-}" && "$2" != --* ]] || die "$1 requires a value."
}

skip_login=false
expected_user=
account=
platform=android
profile=production
google_services_file=./google-services.json

while (( $# )); do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --skip-login) skip_login=true ;;
    --expected-user) need_value "$@"; expected_user="$2"; shift ;;
    --account) need_value "$@"; account="$2"; shift ;;
    --platform) need_value "$@"; platform="$2"; shift ;;
    --profile) need_value "$@"; profile="$2"; shift ;;
    --google-services-file) need_value "$@"; google_services_file="$2"; shift ;;
    *) die "Unknown option $1. Run with --help." ;;
  esac
  shift
done

case "$platform" in
  android|ios|all) ;;
  *) die "Invalid platform $platform. Use android, ios, or all." ;;
esac

[[ -z "${EXPO_TOKEN:-}" ]] || die 'Run with EXPO_TOKEN unset to use the browser-backed EAS session.'
[[ -f eas.json && -f package.json ]] || die 'Run from the Expo app directory containing eas.json and package.json.'
for command in eas node npx; do
  command -v "$command" >/dev/null || die "Required command not found: $command"
done

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
metadata="$(node "$script_dir/project-config.cjs" inspect "$platform" "$profile" "$google_services_file")"
{
  IFS= read -r project_id
  IFS= read -r android_package
  IFS= read -r environment
  IFS= read -r firebase_project
} <<< "$metadata"

export FORCE_COLOR=0
if [[ "$skip_login" == false ]]; then
  [[ -t 0 ]] || die 'Run in a terminal for device login, or complete login first and pass --skip-login.'
  if identity="$(eas whoami 2>&1)"; then
    old_user="${identity%%$'\n'*}"
    printf 'Previous EAS username: %s\n' "$old_user"
    eas logout
  elif [[ "$identity" == *"Not logged in"* ]]; then
    printf 'Previous EAS session: signed out\n'
  else
    die "$identity"
  fi
  printf 'Approve the eas-cli request in your signed-in Chrome and select the browser number in this terminal.\n'
  eas login --device
fi

identity="$(eas whoami)" || die 'EAS login is required.'
username="${identity%%$'\n'*}"
[[ "$username" =~ ^[a-zA-Z0-9_-]+$ ]] || die 'Could not read an EAS username from eas whoami.'
[[ -z "$expected_user" || "$username" == "$expected_user" ]] ||
  die "EAS is signed in as $username. Expected $expected_user."
printf 'Current EAS username: %s\n' "$username"
destination="${account:-$username}"

project_full_name() {
  sed -n 's/^[[:space:]]*fullName:[[:space:]]*//p' <<< "$1"
}

cleanup_relink() {
  if [[ "$rollback_config" == true ]]; then
    if ! cp -p -- "$backup_dir/app.json" app.json; then
      printf 'Could not restore app.json. Backup kept at %s/app.json\n' "$backup_dir" >&2
      return
    fi
    printf 'Restored app.json. Check the init output for any project created on Expo before retrying.\n' >&2
  fi
  rm -f -- "$backup_dir/app.json"
  rmdir -- "$backup_dir"
}

linked_project=
if [[ -n "$project_id" ]]; then
  if project_info="$(eas project:info 2>&1)"; then
    linked_project="$(project_full_name "$project_info")"
    [[ "$linked_project" =~ ^@[^/[:space:]]+/[^/[:space:]]+$ ]] ||
      die "Could not identify the linked EAS project from eas project:info."
  elif [[ "$project_info" == *"Entity not authorized: AppEntity"* ||
          "$project_info" == *"Could not find project with id: $project_id"* ||
          "$project_info" == *"App with id '$project_id' does not exist"* ]]; then
    printf '%s\n' "$project_info" >&2
    printf 'The current session cannot access the configured EAS project.\n'
  else
    die "$project_info"
  fi
fi

if [[ -z "$linked_project" || ( -n "$account" && "$linked_project" != "@$account/"* ) ]]; then
  [[ -f app.json && ! -L app.json ]] ||
    die 'Automatic relinking requires a regular app.json. Update the source of the Expo owner and project ID, then retry.'
  backup_dir="$(mktemp -d)"
  rollback_config=false
  trap cleanup_relink EXIT
  cp -p -- app.json "$backup_dir/app.json"
  trap 'exit 130' INT
  trap 'exit 143' TERM
  printf 'Linking to an EAS project owned by @%s.\n' "$destination"
  rollback_config=true
  node "$script_dir/project-config.cjs" unlink "$project_id"
  eas init --force --non-interactive --account "$destination" --no-icon
  rollback_config=false
  cleanup_relink
  trap - EXIT INT TERM

  project_info="$(eas project:info)"
  linked_project="$(project_full_name "$project_info")"
  [[ "$linked_project" == "@$destination/"* ]] ||
    die "Could not verify the EAS project under @$destination."
fi
printf 'Linked EAS project: %s\n' "$linked_project"

if [[ "$platform" != ios ]]; then
  printf 'Uploading Firebase client config for %s to EAS environment %s (Firebase project %s).\n' \
    "$android_package" "$environment" "$firebase_project"
  eas env:set --name GOOGLE_SERVICES_JSON --value "$google_services_file" \
    --type file --visibility secret --scope project --environment "$environment" --non-interactive

  project_path="${linked_project#@}"
  printf 'Android FCM V1 credentials: https://expo.dev/accounts/%s/projects/%s/credentials/android/%s\n' \
    "${project_path%%/*}" "${project_path#*/}" "$android_package"
fi

build_args=(--platform "$platform" --profile "$profile" --no-wait)
if [[ "$skip_login" == true ]]; then
  build_args+=(--non-interactive)
fi
eas build "${build_args[@]}"
