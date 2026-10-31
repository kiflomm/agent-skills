---
name: tbooster-web-parity
description: >-
  Compare and port features between the tbooster-web website and the mobile
  tbooster-web module. Use when working on features/tbooster-web or
  app/tbooster-web, checking website updates, live production checks, closing
  feature gaps, or updating docs/fux.md.
---

# Tbooster Web ↔ Mobile Parity

When building, auditing, or updating the mobile `tbooster-web` module, **always consult the website codebase** as the source of truth for intended behavior. For live UI/behavior checks, use the production site below.

## Codebases

| Role | Path |
|------|------|
| Website (source of truth) | `/home/kiflom/Documents/tugza_projects/tbooster-web` |
| Mobile module (implementation) | `features/tbooster-web/` + `app/tbooster-web/` (this repo) |
| Gap analysis | `docs/fux.md` |

Both repos are often open as sibling Cursor workspaces. Prefer reading website files directly when deciding how mobile should behave.

## Live production check

Use the production site when verifying live behavior, screenshots, or “what shipped on web”:

| | |
|--|--|
| Login URL | https://talentdm.smartg2g.com/en/auth/login |
| Phone | `+251937409089` |
| Password | `12345678` |

**Launching-soon gate:** If the homepage (or post-login home) shows copy like **“We are launching soon!”**, navigate to:

https://talentdm.smartg2g.com/en?admin=onlyforadmin

Then continue the session from there. Do not treat the coming-soon page as missing product features.

## When to use this skill

- Porting or implementing a website feature on mobile
- Checking whether the website has newer behavior than mobile
- Live-checking production UI against the mobile module
- Comparing routes, APIs, UI, or payment/auth flows
- Updating or reconciling `docs/fux.md`

## Workflow

1. **Read `docs/fux.md` first** for known gaps, closed items, priority order, and key file pairs.
2. **Inspect the website** under `/home/kiflom/Documents/tugza_projects/tbooster-web` for the feature (components, `app/[locale]/…` routes, `api/`, hooks).
3. **Compare** to the matching mobile paths in `features/tbooster-web/` and `app/tbooster-web/`.
4. **Live-check on production** when UI/behavior is unclear from code alone (login + launching-soon bypass above).
5. **Implement** mobile to match website behavior where product expects parity (adapt for React Native / Expo; prefer native-wind).
6. **Update `docs/fux.md`** in the same turn: move items across sections, bump the Date line, refresh file references. Follow `.cursor/rules/tbooster-web-fux-doc.mdc`.

## Mapping hints

- Website routes: `app/[locale]/…` → Mobile: `app/tbooster-web/(dashboard)/…`
- Website components / API: `components/`, `api/`, `hooks/`, `lib/` → Mobile: `features/tbooster-web/ui/`, `api/`, `hooks/`, `lib/`
- Settings IA: website `SETTINGS_GROUPS` / `lib/settings-routes.ts` ↔ mobile `lib/settings-sections.ts`
- Admin `/admin/*` is out of scope unless the user asks

## Do not

- Invent website behavior without checking `tbooster-web`
- Treat `docs/fux.md` as current without verifying against both codebases when the claim matters
- Skip updating `docs/fux.md` after meaningful mobile module changes
