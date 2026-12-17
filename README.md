<p align="center"><img src="https://raw.githubusercontent.com/webship/workspace-vaultwarden/1.0.x/assets/logo.svg" alt="Vaultwarden icon" width="96"></p>

# @webship.co/workspace-vaultwarden

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-vaultwarden) · [GitHub](https://github.com/webship/workspace-vaultwarden) · [Issues](https://github.com/webship/workspace-vaultwarden/issues) · [Releases](https://github.com/webship/workspace-vaultwarden/releases) · [Docs](https://webship.co/docs/webship-workspace/1.0.x/plugins/vaultwarden) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Vaultwarden for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that runs
Vaultwarden, the self-hosted password manager server, from its official image with the web vault it bundles; the
[Vaultwarden step pack](https://github.com/webship/vaultwarden-steps) wired into the testing setup of such a project;
and its AI items — two agents, a skill, a command and two prompts for building and testing Vaultwarden projects — each
listed in the workspace folder of its kind.

- **The official image of a line, by digest:** 1.37.5, the latest (web vault 2026.10.1), or 1.36.0 with `--line` (web
  vault 2026.4.1). It runs as the project's own user, the server as the container's main process under an init, so a
  stop reaches it.
- **HTTPS on every runtime.** The web vault calls its API only over HTTPS, even on localhost ("Insecure URL not
  allowed. All URLs must use HTTPS."). DDEV serves it through its router (`https://<name>.ddev.site`). On Docker
  Compose, Podman and Kubernetes the server serves its own TLS (`ROCKET_TLS`), with a self-signed certificate the
  builder makes (openssl; its key 0600). On Kubernetes, the NodePort carries that TLS too; a port-forward gives the
  vault a localhost address. A plain-http address never works.
- **The admin panel's token** (`/admin`) is made by the builder and kept in `.webship-vaultwarden/admin-token` (0600).
  The server gets only its argon2 hash, made by the server's own `hash` command; the token never goes on a command line.
- **Accounts are never made from the command line:** a Vaultwarden account's keys are made in the browser at its
  signup. The step pack's first run signs the default accounts up through the web vault's forms.
- **Its database** (SQLite, in the project's `data/`) is backed up and restored through the plugin's database hook:
  the server's own backup (a consistent copy while it serves), and a restore checked whole first (`PRAGMA
  integrity_check`, in a throwaway run of Python's image by digest), then put in place with the server stopped.
- **A development and test server:** signups are open, and the sign-in, admin and unauthenticated rate limits are
  raised, since a suite signs in many times a minute.

The workspace is container-based (DDEV by default): a project is a row like any other, so the row menus the core draws
(start, stop, launch, backup, restore, clone, remove, tests) work on it. It needs Webship Workspace 1.0.42 or newer,
the core with the database hook (webship/workspace#937), and says so on an older one before it makes anything.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require vaultwarden --with-needs     # npm install into the dashboard
bash core/scripts/plugins.sh --activate vaultwarden --with-needs    # plugins.vaultwarden in settings.yml
bash core/scripts/plugins.sh --install vaultwarden                  # the builder, functions, args, AI items
bash core/scripts/plugins.sh --configure vaultwarden                # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require vaultwarden --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page.

| What | Lands in |
| --- | --- |
| `cmd-vaultwarden-project.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `vaultwarden-builder`, `vaultwarden-tester` | `ai-agents/` |
| The skill `vaultwarden-scenarios` | `ai-skills/` |
| The command `/vaultwarden-test` | `ai-commands/` |
| The prompts `vaultwarden-build-and-test`, `vaultwarden-scenarios-for-a-project` | `ai-prompts/` |

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there).
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its items are placed in.

Everything the server does runs in its own container, through the container tool the workspace already needs. The
builder uses `openssl` for the certificate off DDEV, and `script` (util-linux) to give the server's `hash` command the
terminal it reads from.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-vaultwarden-project.sh` | The builder, in the Build list as **Vaultwarden (password manager)** |
| `scripts/functions/fun-vaultwarden.sh` | The bash functions behind it; the names the core's tools look for (`set_vaultwarden_users`, `add_vaultwarden_users`, `cancel_vaultwarden_users`, `testing_configure_vaultwarden`) and the database hook (`vaultwarden_is_project`, `vaultwarden_export_db`, `vaultwarden_import_db`, `vaultwarden_db_extension`) |
| `scripts/args/arg-vaultwarden.sh` | Its argparse; the Build form draws the builder's flags from it |
| `scripts/docker-compose.vaultwarden.yaml` | On DDEV, the server's service, copied into the project's `.ddev/` |
| `testing/site.feature` | The first feature a project gets when testing is set up |
| `ai/` | The agents, the skill, the command and the prompts |
| `src/index.ts` | `register(api)`: what the assistant is told about Vaultwarden here |
| `features/vaultwarden.feature`, `features/vaultwarden-runtimes.feature` | Scenarios for the dashboard's own browser suite |

## Users and roles

The accounts the plugin makes on a site, the ones a scenario signs in as, each with a real role of Vaultwarden (the build makes them with its own tools).

| User | Role in Vaultwarden | What they can do |
| --- | --- | --- |
| `tester` | user (personal vault) | Own vault |
| `other` | user (personal vault) | Second vault, sharing target |

Roles as Vaultwarden documents them: https://bitwarden.com/help/user-types-access-control/

## The commands

### Build and serve

```bash
cd ~/workspace/dev
bash cmd-vaultwarden-project.sh vault1 --install                     # 1.37.5, https://vault1.ddev.site
bash cmd-vaultwarden-project.sh vault1 --install --line 1.36.0
bash cmd-vaultwarden-project.sh vault1 --install --runtime docker    # https://127.0.0.1:<port>, a self-signed certificate
```

| Flag | What it does |
| --- | --- |
| `--line 1.37.5` / `--line 1.36.0` | The line of Vaultwarden: its official image, by digest |
| `--install` | Starts it and checks that the server answers |
| `--add-users` | Says how the default accounts are made: by the step pack's first run |
| `--runtime ddev` / `docker` / `podman` / `kubernetes` | The container runtime |
| `--launch` | Opens the web vault in a browser |

The project's folder: `data/` (the server's data) and `.webship-vaultwarden/` (0700): `admin-token`, `env.sh` (the
server's settings, the token only as its hash), `tls/` off DDEV, `line`. The admin panel is at `<address>/admin`; read
its token from `admin-token` when you need it, and never paste it anywhere else.

### On Kubernetes

The web vault needs HTTPS (WebCrypto, and its own check of the address), so a plain-http NodePort does not work. The
builder's NodePort answers over the server's own TLS on the node's address (`https://<node address>:<NodePort>`), with
its self-signed certificate. A port-forward gives the vault a localhost address:

```bash
kubectl --context kind-<cluster> -n ws-<name> port-forward svc/web 8443:80   # then https://localhost:8443
```

### Its database

The row's Backup runs the server's own `/vaultwarden backup` (SQLite's `VACUUM INTO`, a consistent copy while it
serves) and moves the copy out of `data/` into a `.sqlite3` file beside the archive. The row's Restore checks the file
whole first (`PRAGMA integrity_check`, in a throwaway run of Python's image by digest, with no network), then stops
the server, puts the file in place with the old `-wal` and `-shm` removed, and starts it again.

### Test a project

```bash
bash cmd-tools-testing.sh vault1          # webship-js, the step pack, the accounts, the admin token, a first feature
bash cmd-tools-testing.sh vault1 --run    # the first run signs tester and other up
```

The testing setup adds `@webship-js/vaultwarden-steps` ^2.0.0, its step definitions, the accounts `tester` and
`other` (`VAULTWARDEN_TESTER_PASSWORD`, `VAULTWARDEN_OTHER_PASSWORD`, the workspace's by default), the admin token
(`VAULTWARDEN_ADMIN_TOKEN`, or read at the run from the project's `admin-token`; never written into `cucumber.js`),
the project's address, the two console lines a stock web vault logs and the admin panel's 401 the first feature asks
for, and a first feature. A scenario reads:

```gherkin
Feature: The vault
  Background:
    Given the password manager has the account "tester"

  Scenario: A login added and deleted for good
    Given I am signed in to the password manager as "tester"
    When I add the login "Webship mail" for "webship-user" with a generated password
    Then the vault should list "Webship mail" for "webship-user"
    When I delete the item "Webship mail"
    And I delete the item "Webship mail" for good
    Then the vault should not list "Webship mail"
```

### Runtimes

| Runtime | The address | Proven with this builder |
| --- | --- | --- |
| DDEV (the default) | `https://<name>.ddev.site` | Yes: the pack 9/9, the first feature 3/3, Backup and Restore; a stop in 2.2 s |
| Docker Compose (`--runtime docker`) | `https://127.0.0.1:<port>` | Yes: the pack 9/9, Backup and Restore; a stop in 0.5 s |
| Podman (`--runtime podman`) | `https://127.0.0.1:<port>` | Yes: the pack 9/9, Backup and Restore; a stop in 0.7 s |
| Kubernetes (`--runtime kubernetes`) | `https://<node address>:<NodePort>`, or `https://localhost:<port>` through a port-forward | Yes (kind): the pack 9/9 on the NodePort and through a port-forward, Backup and Restore |

Each proof built 1.37.5 with `--install` (on core 1.0.54; 1.36.0 too on DDEV, the pack 9/9), ran the step pack's
suite on it, and backed it up, changed it and restored it, the server answering after.

Off DDEV the dashboard's row still links the `http://` form of the address, which the server's TLS does not answer:
open the `https://` one.

Lando and Docksal are runtimes of the workspace too, not proven with this builder yet: it says so and stops, before
anything is made.

### Users

| Account | Made by |
| --- | --- |
| `webship-tester@example.com`, `webship-other@example.com` | The step pack's first run, through the web vault's forms (`Given the password manager has the account "…"`), with the workspace's password |

`cmd-tools-cancel-users.sh <name> vaultwarden` says to disable or delete an account in the admin panel (Users).

## The AI items

| Item | Kind | What it is for |
| --- | --- | --- |
| `vaultwarden-builder` | agent | Builds and fixes Vaultwarden projects: the server, its HTTPS, its admin token, its database's backup and restore |
| `vaultwarden-tester` | agent | Writes and runs scenarios with the step pack |
| `vaultwarden-scenarios` | skill | The step pack's phrases, the rules that keep a suite green, four example features |
| `/vaultwarden-test <project>` | command | Sets the pack up when missing, matches every step, runs, reports |
| `vaultwarden-build-and-test` | prompt | Builds a project and proves it |
| `vaultwarden-scenarios-for-a-project` | prompt | Writes and runs scenarios for a project's vault and admin panel |

Every item says the workspace is container-based (DDEV by default), and the agents and the skill send the reader to
the book *Automated Functional Testing Recipes* first.

## Develop it

```bash
npm install
npm test        # builds, then the unit tests: the manifest, the scripts, the AI items, the needs
npm run lint    # the TypeScript compiler, no output
```

CI runs the same on Node.js 24 and 26, checks that every shell script parses, and runs the plugin's webship-js
features against a dashboard with the plugin installed (`featuresSite`:
`cmd-vaultwarden-project.sh ci-vaultwarden --install --runtime docker`).

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

## License

ISC (see `LICENSE`). The package carries no code of Vaultwarden (AGPL-3.0) or of its web vault (GPL-3.0): the builder
pulls the official image.

## Logo

The logo is Simple Icons' Vaultwarden icon (`icons/vaultwarden.svg` of simple-icons 16.39.0, CC0-1.0), in the colour
the set lists for it (`#000000`); its path is unmodified. It is not covered by this package's licence.

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.
