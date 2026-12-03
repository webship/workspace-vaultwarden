/**
 * Vaultwarden for Webship Workspace: a plugin for Vaultwarden, the self-hosted password manager server.
 *
 * What the package carries is placed by the installer from the manifest: the builder in the sites folders, its
 * functions, argparse and machine files (the project's compose service on DDEV, a first feature) under
 * core/scripts/plugins/vaultwarden/, its AI items (ai/) in the AI folders. The builder runs the official image of a
 * line by digest, with the web vault it bundles, over HTTPS (DDEV's router, or the server's own TLS elsewhere); its
 * SQLite database is the plugin's to back up and restore (the core's database hook: the server's own backup, a
 * restore checked first). The step pack (@webship-js/vaultwarden-steps) goes into the testing setup of such a project
 * with the core's `cmd-tools-testing.sh <project>`. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name, which its functions are named after. */
export const PLATFORM = 'vaultwarden';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-vaultwarden-project.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['vaultwarden-builder', 'vaultwarden-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['vaultwarden-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['vaultwarden-test'];

/** The prompts the installer places in the AI Prompts folder: whole launch commands for a new session. */
export const PROMPTS = ['vaultwarden-build-and-test', 'vaultwarden-scenarios-for-a-project'];

/** What the assistant is told about Vaultwarden in this workspace. */
export function assistantContext(): string {
  return [
    'Vaultwarden (a plugin, @webship.co/workspace-vaultwarden): its builder runs Vaultwarden, the self-hosted password manager server, from its',
    'official image by digest with the web vault it bundles, with `bash cmd-vaultwarden-project.sh <name> --install` from a sites folder (dev,',
    'test, sandboxes, demos), at https://<name>.ddev.site: 1.37.5 by default, or `--line 1.36.0`. The web vault needs HTTPS, even on localhost:',
    'DDEV serves it through its router; `--runtime docker`, `podman` or `kubernetes` serves the server\'s own TLS with a self-signed certificate,',
    'Kubernetes over a localhost port-forward. Its admin panel is at /admin, its token in <project>/.webship-vaultwarden/admin-token (the server',
    'has only its argon2 hash). Its data is in the project\'s data/; the row\'s Backup and Restore use the server\'s own backup and a restore',
    'checked first (the core\'s database hook). Accounts are never made from the command line: their keys are made in the browser, so the step',
    'pack signs tester and other up through the web vault\'s forms at its first run. `bash cmd-tools-testing.sh <name>` sets up webship-js with',
    'the step pack @webship-js/vaultwarden-steps: its steps sign up, in and out, lock and unlock the vault, add logins with the generated',
    'password, search, trash, restore and delete them, keep folders, and use the admin panel, waiting on the web vault\'s routes and messages.',
    `For building or fixing a Vaultwarden project, hand over to the agent \`${AGENTS[0]}\`; for testing one, to \`${AGENTS[1]}\`.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <project>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never print or paste the admin token or a master password.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
