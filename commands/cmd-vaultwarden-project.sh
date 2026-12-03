#!/usr/bin/env bash

# workspace-name: Vaultwarden (password manager)

# Installed by the Vaultwarden plugin (plugins.sh --install vaultwarden); __WORKSPACE__ is the workspace it was
# installed into.
#
# Run Vaultwarden, the self-hosted password manager server, from its official image (1.37.5, the latest, or 1.36.0
# with --line), with the web vault it bundles: its data in the project's data/, its admin token made here and given to
# the server only as its argon2 hash. The web vault needs HTTPS (even on localhost): DDEV serves it through its router
# (https://<name>.ddev.site); --runtime docker, podman or kubernetes serves it with the server's own TLS and a
# self-signed certificate, Kubernetes over a localhost port-forward. Accounts are signed up by the step pack's first
# run (their keys are made in the browser). With --install the server is started and checked.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="vaultwarden";
distribution_title="Vaultwarden";
distribution_webroot="";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/vaultwarden/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/vaultwarden/args/arg-vaultwarden.sh || exit 1 ;

shift $#;

vaultwarden_build ;
