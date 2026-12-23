---
name: env-config-db-testing
description: Set up and maintain strict environment separation (development, test, staging, production) with non-secret constants in committed YAML config files and secrets in environment variables, plus per-environment Drizzle migration folders and safe real-database E2E tests. Use when initializing a project, or when adding or changing config keys, env vars, `.env.example`, YAML config, `drizzle.config.ts`, schemas/migrations, Docker Compose services, or tests.
---

# Environment Separation, YAML Config, Migrations, and Testing

Two core rules for every project this skill touches:

1. **Environments are fully separated.** `development`, `test`, `staging`, and `production` each get their own config file, database, migration history, Redis key prefix, and provider keys. Nothing is shared.
2. **Non-secret constants live in YAML. Secrets live in env vars.** Every key has exactly one home, and the app refuses to start if a key is in the wrong place.

## 1. Environment mapping

| `NODE_ENV` | YAML config file | Drizzle migration folder | Migrations committed? | Redis key prefix |
| --- | --- | --- | --- | --- |
| unset / `development` | `<app>.config.dev.yaml` | `drizzle-dev/` | No (gitignored) | `<app>:development:` |
| `test` | `<app>.config.dev.yaml` | `drizzle-test/` | No (gitignored) | `<app>:<suite>-test:<uuid>:` |
| `staging` | `<app>.config.staging.yaml` | `drizzle-staging/` | Yes | `<app>:staging:` |
| `production` | `<app>.config.yaml` | `drizzle/` | Yes (maintainer only) | `<app>:production:` |

- All three YAML files are committed and must contain the same keys.
- `.env`, `.env.local`, and `.env.*.local` are never committed. `.env.example` is committed and holds only dummy or local values.

## 2. YAML vs `.env`

**Env vars only (`ENVIRONMENT_KEYS`):** `NODE_ENV`, `PORT`, `DATABASE_URL`, `REDIS_URL`, and every secret or credential (signing keys, API tokens, SMS/payment/storage keys).

**YAML only:** everything else, such as allowed origins, timeouts, TTLs, rate limits, sweep intervals, size limits, asset folders, provider base URLs, and the Redis key prefix.

### Loader (`src/config/load-config.ts`)
1. Pick the YAML file from `NODE_ENV`: `production` → `<app>.config.yaml`, `staging` → `<app>.config.staging.yaml`, anything else → `<app>.config.dev.yaml`.
2. Fail at startup if the file is missing, a secret/env-only key is in YAML, an unknown key is in YAML, or a YAML key is also set in the environment.
3. Treat `KEY:` (null) as unset, and join YAML arrays into comma-separated strings where the schema expects lists.
4. Validate the merged object with one Zod schema (`src/config/env.schema.ts`). Error messages name keys only and never print values.

### Schema guards (`env.schema.ts`, via `.superRefine`)
- Staging and production require HTTPS-only origins. Never mix `http://` and `https://`.
- Reject live/production provider keys outside `production`.
- Validate bounds, secret strength (e.g. HMAC keys of 64+ hex chars), and cross-field rules (`min <= max`).
- Derive per-environment defaults from `NODE_ENV` (e.g. asset folder `<app>/<NODE_ENV>`).
- If an optional provider secret is missing, the feature fails closed (`503` with a stable error code). Never fake success or log secrets/OTPs instead.

### Adding a config key
1. Add the key and its Zod rule to `env.schema.ts`.
2. Put it in **one** home:
   - Secret or host binding → `ENVIRONMENT_KEYS` + `.env.example`.
   - Anything else → all three YAML files, with a comment.
3. Cover it in `load-config.spec.ts`, including a test that invalid secret values never appear in error messages.

## 3. Local services (`compose.yaml`)
- PostgreSQL and Redis with healthchecks and named volumes, bound to `127.0.0.1`, with host ports overridable (`POSTGRES_PORT`, `REDIS_PORT`).
- PostgreSQL runs in UTC (`TZ: UTC`, `PGTZ: UTC`). Redis uses `--appendonly yes` and `--maxmemory-policy noeviction`.
- `.env.example` URLs match `compose.yaml`. The Redis client uses `keyPrefix: env.REDIS_KEY_PREFIX`.

## 4. Drizzle migrations
- `drizzle.config.ts` loads `.env` (`import 'dotenv/config'`), fails if `DATABASE_URL` is missing, and sets `out` from `NODE_ENV` per the table above.
- **`DATABASE_URL` picks the database. `NODE_ENV` picks the migration folder.** Check both before every migration command.
- Scripts: `db:generate`, `db:migrate`, `db:check`, and `db:generate:test` (`NODE_ENV=test drizzle-kit generate`).

Rules:
1. Never hand-edit generated SQL or `meta/` files. The only exception is custom migrations from `drizzle-kit generate --custom` (e.g. `CREATE EXTENSION`).
2. Never `drizzle-kit push` to staging or production. Generate, review the SQL, `db:check`, then `db:migrate`.
3. Never copy dev or staging migrations into `drizzle/`. Agents do not generate production migrations unless the user explicitly asks.
4. After every `schema.ts` change, run `pnpm db:generate:test`.
5. Staging: `NODE_ENV=staging pnpm db:generate --name=<name>`, review, `db:check`, then migrate against the direct (unpooled) URL with `?sslmode=verify-full`, and commit `drizzle-staging/` together with the schema change.

Known ordering issues (fix by splitting generations, never by editing SQL):
- **Extension-backed indexes** (e.g. `pg_trgm`): generate a custom extension migration first, then the index migration. Do the same in every environment.
- **Composite FKs referencing a new `UNIQUE`:** first generate with the new columns and `UNIQUE` (keep the old FKs), then generate again with the composite FKs.

## 5. Testing
- **Unit tests** (`vitest.config.ts`, `*.spec.ts`): no DB, Redis, or network.
- **E2E tests** (`vitest.config.e2e.ts`, `*.e2e-spec.ts`): real PostgreSQL + Redis, run with `fileParallelism: false` and `.env` loaded.

E2E rules:
1. Read only `TEST_DATABASE_URL` / `TEST_REDIS_URL` (document them, commented out, in `.env.example`). Never read `DATABASE_URL` / `REDIS_URL`. Gate suites with `describe.runIf(enabled)`.
2. Refuse to run unless the database name ends in `_test`:
   ```ts
   if (enabled && !new URL(TEST_DATABASE_URL!).pathname.endsWith('_test')) {
     throw new Error('TEST_DATABASE_URL must name a dedicated *_test database');
   }
   ```
3. In `beforeAll`, drop the `drizzle` and `public` schemas, recreate `public`, and `migrate(db, { migrationsFolder: './drizzle-test' })`.
4. Give each suite its own Redis prefix (`<app>:<suite>-test:${randomUUID()}:`) and clean it up in `afterAll`.
5. Build config in code with `envSchema.parse({ NODE_ENV: 'test', ... })`, set sweep intervals to `0`, and call workers directly.
6. Replace all external providers (SMS, email, payment, storage, webhooks) with DI fakes. Never call real APIs.
7. Test locks, unique constraints, idempotency, and rate limits against the real database. Do not mock them.

## 6. Pre-flight checklist
- [ ] Each new key is in either `ENVIRONMENT_KEYS` + `.env.example` or all three YAML files, never both.
- [ ] Config errors show key names, never values.
- [ ] Schema changes have generated migrations in the right folder. Nothing in `drizzle/` unless asked. No hand-edited SQL. `db:check` passes.
- [ ] E2E tests check for a `*_test` database, use a UUID Redis prefix, disable sweeps, and fake providers.
- [ ] Report which checks ran (typecheck, unit, E2E, `db:check`) and which were skipped.
- [ ] Never print or commit secrets or credentialed URLs.
