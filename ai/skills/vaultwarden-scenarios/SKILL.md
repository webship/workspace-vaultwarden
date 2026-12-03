---
name: vaultwarden-scenarios
description: The phrases of the Vaultwarden step pack (@webship-js/vaultwarden-steps) for webship-js scenarios of a Vaultwarden project (the self-hosted password manager server) built in the container-based Webship Workspace (DDEV by default) with cmd-vaultwarden-project.sh — accounts signed up and in, the vault locked and unlocked, logins added with the generated password, searched, trashed, restored and deleted for good, folders, and the admin panel. Use when writing or fixing a feature for such a project, or when a step about the password manager does not match.
---

# Scenarios for a Vaultwarden project

The web vault is a single page that encrypts every item in the browser before the server sees it, and calls its API
only over HTTPS. The pack's steps do what a person does in it and wait for the web vault's route and the element they
need, never for a fixed time. Its phrases say "the password manager" and "the vault", never the platform's name. The
workspace is container-based (DDEV by default). The pack's own features are its examples: `examples/accounts.feature`
(signing in and out, a wrong master password, locking), `examples/items.feature` (logins: added, found, trashed,
restored, deleted for good), `examples/folders.feature` and `examples/admin.feature` (the admin panel and the server).

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Vaultwarden.** Start with `ch10-authentication-authorization.md` (signing in, a refusal, the admin panel),
  `ch27-testing-spa.md` (a single page: wait for its route and element, never a fixed time) and
  `ch44-javascript-and-friendly-errors.md` (the browser's errors, and the ones let through).

## Keeping a suite green

- An account a scenario needs is made with `Given the password manager has the account "…"`: it signs in when the
  account is there, and signs it up when it is not.
- What a scenario adds, it deletes for good in the same scenario (`When I delete the item "…"`, then `… for good`).
- Master passwords and the admin token come from the environment; never in a feature.
- A test server needs its rate limits raised (the builder does it): a suite signs in many times a minute.

## The phrases

28 step definitions; each has five examples in its JSDoc block.

### `vaultwarden-accounts.steps.js` (10)

- `Given the password manager has the account "<account>"`: signed up through the forms when it does not sign in.
- `Given I am signed in to the password manager as "<account>"`: whoever was signed in forgotten first; the extension
  page and the tour passed by.
- `When I try to sign in to the password manager as "<account>" with a wrong master password`
- `Then the password manager should say "<message>"`: a toast or a field's error that contains it.
- `When I lock the vault` / `When I unlock the vault as "<account>"`
- `When I try to unlock the vault with a wrong master password`
- `Then the vault should be locked` / `unlocked`
- `When I sign out of the password manager` / `Then I should not be signed in to the password manager`

### `vaultwarden-items.steps.js` (9)

- `When I add the login "<name>" for "<user name>"` (`with a generated password`) (`in the folder "<folder>"`)
- `Then the vault should list "<name>"` (`for "<user name>"`) / `Then the vault should not list "<name>"`
- `When I search the vault for "<text>"` / `Then the vault search should find "<name>"` / `should find nothing`
- `When I delete the item "<name>"`: to the trash. `When I delete the item "<name>" for good`: from the trash.
- `When I restore the item "<name>"` / `Then the trash should list "<name>"` / `should not list`

### `vaultwarden-folders.steps.js` (3)

- `When I add the folder "<name>"` / `When I delete the folder "<name>" from the vault`
- `Then the vault should have the folder "<name>"` / `should not have`

### `vaultwarden-admin.steps.js` (6)

- `Given I am signed in to the admin panel`: with `worldParameters.vaultwarden.adminToken`.
- `When I try the admin panel with a wrong token` / `Then the admin panel should refuse the token`
- `Then the admin panel should list the account "<account>"` / `should not list`
- `When I delete the account "<account>" in the admin panel`: its email typed in the panel's prompt.
- `Then the password manager's server should be alive`: `/alive` answers 200.
