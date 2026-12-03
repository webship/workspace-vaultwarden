#!/usr/bin/env bash

# Vaultwarden for the Webship Workspace: run Vaultwarden, the self-hosted password manager server, from its official
# image (with the web vault it bundles), and wire the Vaultwarden step pack into the testing setup of such a project.
#
# Placed by `plugins.sh --install vaultwarden` in core/scripts/plugins/vaultwarden/functions/, where bootstrap sources
# it after the core's own functions. Everything runs in containers, never on the host: the server is the official
# image of its line, pinned by digest, run as the project's own user, as the container's main process under an init.
#
# The web vault calls its API only over HTTPS, even on localhost, so every runtime serves it over HTTPS: DDEV through
# its router (https://<name>.ddev.site); Docker Compose, Podman and Kubernetes through the server's own TLS (ROCKET_TLS)
# with a self-signed certificate the builder makes (openssl), its key in .webship-vaultwarden/ (0600). On Kubernetes
# the vault is reached over a localhost port-forward to that TLS port: a plain-http NodePort does not work.
#
# The project's folder: data/ (the server's data: its SQLite database, its keys, attachments) and .webship-vaultwarden/
# (0700): admin-token (0600, the admin panel's token, made here), env.sh (0600: the server's settings, the token only
# as its argon2 hash, made by the server's own `hash` command), tls/ (the certificate, off DDEV), line.
#
# Accounts: a signup is encrypted in the browser (its keys are made there), so the plugin makes none itself; the step
# pack's "the password manager has the account" signs them up through the web vault's forms at its first run.
#
# Its database is the plugin's to back up and restore (the core's database hook, webship/workspace#937):
# vaultwarden_export_db runs the server's own `/vaultwarden backup` (VACUUM INTO, a consistent copy while it serves);
# vaultwarden_import_db checks the file with PRAGMA integrity_check in a throwaway run of Python's image (the server's
# image has no sqlite3), then stops the server, puts the file in place (its old -wal and -shm removed) and starts it.
#
# A project of this builder is recognised by its mark (.ddev/config.vaultwarden.yaml on DDEV, `platform: vaultwarden`
# in compose.yaml elsewhere), and these names are the ones the core's tools look for:
#   set_vaultwarden_users          the default accounts                   (cmd-tools-add-users.sh <project> vaultwarden)
#   add_vaultwarden_users          says the pack's first run makes them    (the same tool, and --add-users)
#   cancel_vaultwarden_users       says the admin panel disables them      (cmd-tools-cancel-users.sh <project> vaultwarden)
#   testing_configure_vaultwarden  the step pack in the testing stack      (cmd-tools-testing.sh <project>)
#   vaultwarden_is_project, vaultwarden_export_db, vaultwarden_import_db, vaultwarden_db_extension
#                                  the database hook                       (the row's Backup and Restore, core 1.0.42)

readonly VAULTWARDEN_STEPS_PACKAGE='@webship-js/vaultwarden-steps';
readonly VAULTWARDEN_STEPS_VERSION='^2.0.0';

# The lines the builder is proven with: the official image of each, by digest (docker.io/vaultwarden/server:<line>),
# with the web vault it bundles (1.37.5: 2026.10.1; 1.36.0: 2026.4.1).
readonly VAULTWARDEN_LINES='1.37.5 1.36.0';
readonly VAULTWARDEN_DEFAULT_LINE='1.37.5';
readonly VAULTWARDEN_IMAGE_1_37_5='docker.io/vaultwarden/server@sha256:4fe17f415f90087377d37c755e0ea3cf189dcc6794e49cdd2a9adbb4937d9e1f';
readonly VAULTWARDEN_IMAGE_1_36_0='docker.io/vaultwarden/server@sha256:d626d04934cd1192ad8ced1adb975099fca78cec33ab467d2d3c923cde7f3b0c';

# Python 3.13's official image, by digest: a throwaway run checks a database before a restore.
readonly VAULTWARDEN_PYTHON_IMAGE='docker.io/library/python@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7';

# The port the server listens on (as the project's user, so not 80), the builder's own folder, the data folder.
readonly VAULTWARDEN_PORT='8080';
readonly VAULTWARDEN_OWN='.webship-vaultwarden';
readonly VAULTWARDEN_DATA='data';
readonly VAULTWARDEN_DB_EXTENSION='.sqlite3';
readonly VAULTWARDEN_RUNTIMES='ddev docker podman kubernetes';

# The default accounts, the ones a scenario signs in as (their master passwords the workspace's, at least 12
# characters). Signed up by the step pack's first run, never by the builder.
function set_vaultwarden_users() {
  users=(tester other);
  user_tester_name='Webship Tester' ; user_tester_mail='webship-tester@example.com' ; user_tester_password='dD.123123ddd' ;
  user_tester_fullname='Webship Tester' ; user_tester_role='user' ;
  user_other_name='Webship Other' ; user_other_mail='webship-other@example.com' ; user_other_password='dD.123123ddd' ;
  user_other_fullname='Webship Other' ; user_other_role='user' ;
}

function vaultwarden_image() {
  case "${1:-${VAULTWARDEN_DEFAULT_LINE}}" in
    1.37.5) echo "${VAULTWARDEN_IMAGE_1_37_5}" ;;
    1.36.0) echo "${VAULTWARDEN_IMAGE_1_36_0}" ;;
    *) return 1 ;;
  esac
}

function vaultwarden_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of ; else echo 'ddev' ; fi
}

# The project's address: DDEV's own (HTTPS through its router); elsewhere the runtime layer's, over the server's TLS.
function vaultwarden_url() {
  local url ;
  if declare -f rt_url > /dev/null ; then url="$(rt_url)" ; else url="https://${PROJECT_NAME}.ddev.site" ; fi
  echo "${url/#http:/https:}" ;
}

function vaultwarden_is_project() {
  local project_path="$1";
  [ -f "${project_path}/.ddev/config.vaultwarden.yaml" ] && return 0 ;
  declare -f rt_is_platform > /dev/null && rt_is_platform "${project_path}" vaultwarden ;
}

# The service of the project the server runs in (DDEV: its own service; another runtime: the web container).
function vaultwarden_service() {
  if [ "$(vaultwarden_runtime)" = 'ddev' ] ; then echo 'vaultwarden' ; else echo 'web' ; fi
}

# The command the server's container runs, from the project's root in it (/var/www/html): its settings, then the
# server itself, as the main process.
function vaultwarden_serve_line() {
  echo "set -a && . ./${VAULTWARDEN_OWN}/env.sh && set +a && exec /vaultwarden" ;
}

# A value in single quotes for env.sh, so a $ of the token's hash or the braces of ROCKET_TLS stay as written.
function vaultwarden_quote() {
  printf "'%s'" "${1//\'/\'\\\'\'}" ;
}

# The admin token's argon2 hash, made by the server's own `hash` command (it reads from a terminal: given one, script);
# only its ADMIN_TOKEN line kept. The token goes on the input, never on a command line.
function vaultwarden_hash_token() {
  local image="$1" token_file="$2" ;
  printf '%s\n%s\n' "$(cat "${token_file}")" "$(cat "${token_file}")" \
    | script -qec "docker run --rm -it --entrypoint /vaultwarden ${image} hash --preset owasp" /dev/null 2> /dev/null \
    | tr -d '\r' | sed -n "s/^ADMIN_TOKEN='\(.*\)'$/\1/p" ;
}

# The builder's own files: the admin token (made once, kept on later builds), the server's settings with the token's
# hash, and off DDEV the TLS certificate (self-signed, for the project's address).
function vaultwarden_write_own() {
  local project_path="$1" line="$2" url="$3" runtime="$4" own hash image tls='' ;
  own="${project_path}/${VAULTWARDEN_OWN}" ; image="$(vaultwarden_image "${line}")" ;
  mkdir -p -m 700 "${own}" "${project_path}/${VAULTWARDEN_DATA}" || return 1 ;
  ( umask 077 ; [ -s "${own}/admin-token" ] || python3 -c 'import secrets; print(secrets.token_urlsafe(32))' > "${own}/admin-token" ) || return 1 ;
  hash="$(vaultwarden_hash_token "${image}" "${own}/admin-token")" ;
  [ -n "${hash}" ] || { echo "The admin token could not be hashed by the server's own hash command." ; return 1 ; } ;
  if [ "${runtime}" != ddev ] ; then
    mkdir -p -m 700 "${own}/tls" || return 1 ;
    openssl req -x509 -newkey rsa:2048 -nodes -days 825 -subj "/CN=localhost" \
      -addext "subjectAltName=DNS:localhost,IP:127.0.0.1$(vaultwarden_cert_ip "${url}")" \
      -keyout "${own}/tls/key.pem" -out "${own}/tls/cert.pem" 2> /dev/null || { echo "The TLS certificate could not be made (openssl)." ; return 1 ; } ;
    chmod 600 "${own}/tls/key.pem" ;
    tls="ROCKET_TLS=$(vaultwarden_quote "{certs=\"/var/www/html/${VAULTWARDEN_OWN}/tls/cert.pem\",key=\"/var/www/html/${VAULTWARDEN_OWN}/tls/key.pem\"}")" ;
  fi
  ( umask 077 ; {
    echo "# The server's settings, written by the Vaultwarden builder of the workspace; build again rather than editing by hand."
    echo "DATA_FOLDER=/var/www/html/${VAULTWARDEN_DATA}"
    echo "WEB_VAULT_FOLDER=/web-vault/"
    echo "ROCKET_ADDRESS=0.0.0.0"
    echo "ROCKET_PORT=${VAULTWARDEN_PORT}"
    echo "DOMAIN=$(vaultwarden_quote "${url}")"
    echo "SIGNUPS_ALLOWED=true"
    echo "# The admin panel's token, as its argon2 hash (the token itself is in admin-token)."
    echo "ADMIN_TOKEN=$(vaultwarden_quote "${hash}")"
    echo "# A development and test server: a suite signs in many times a minute, so its rate limits are raised."
    echo "LOGIN_RATELIMIT_SECONDS=1" ; echo "LOGIN_RATELIMIT_MAX_BURST=1000"
    echo "ADMIN_RATELIMIT_SECONDS=1" ; echo "ADMIN_RATELIMIT_MAX_BURST=1000"
    echo "UNAUTHENTICATED_RATELIMIT_SECONDS=1" ; echo "UNAUTHENTICATED_RATELIMIT_MAX_BURST=1000"
    if [ -n "${tls}" ] ; then echo "${tls}" ; fi
  } > "${own}/env.sh" ) || return 1 ;
  printf '%s\n' "${line}" > "${own}/line" ;
}

# The address's IP for the certificate, when it is not 127.0.0.1 (a node address).
function vaultwarden_cert_ip() {
  local host ; host="$(echo "$1" | sed -E 's#^[a-z]+://([^/:]+).*#\1#')" ;
  [[ "${host}" =~ ^[0-9.]+$ ]] && [ "${host}" != 127.0.0.1 ] && echo ",IP:${host}" ;
}

# What DDEV is told: the server's service (the plugin's docker-compose.vaultwarden.yaml), its image in .env, the mark.
function vaultwarden_write_ddev_config() {
  local project_path="$1" line="$2" from="${WORKSPACE_SCRIPTS}/plugins/vaultwarden" ;
  if [ ! -f "${from}/docker-compose.vaultwarden.yaml" ] ; then
    echo "docker-compose.vaultwarden.yaml is not in ${from}: install the plugin (plugins.sh --install vaultwarden)." ;
    return 1 ;
  fi
  mkdir -p "${project_path}/.ddev" || return 1 ;
  cp "${from}/docker-compose.vaultwarden.yaml" "${project_path}/.ddev/docker-compose.vaultwarden.yaml" || return 1 ;
  printf 'VAULTWARDEN_IMAGE=%s\n' "$(vaultwarden_image "${line}")" > "${project_path}/.ddev/.env" || return 1 ;
  printf '%s\n' "# Vaultwarden ${line} in this project: its service (docker-compose.vaultwarden.yaml), its image in .env, its" \
    "# data in ../${VAULTWARDEN_DATA}/, its settings in ../${VAULTWARDEN_OWN}/. Written by the Vaultwarden builder of the workspace;" \
    "# build again rather than editing by hand." > "${project_path}/.ddev/config.vaultwarden.yaml" ;
}

# On another runtime than DDEV: the plugin's claim, the official image as the stack, and the server.
function vaultwarden_runtime_config() {
  local line="$1" ;
  rt_claim vaultwarden || return 1 ;
  rt_stack image "$(vaultwarden_image "${line}")" || return 1 ;
  # The image's own health check (and the server) read the settings from this file. The check itself, with a start
  # period: the image's runs once a minute, and Podman runs it at the start, before the server is up, so a start that
  # waits for health would fail.
  printf '%s\n' "ENV ENV_FILE=/var/www/html/${VAULTWARDEN_OWN}/env.sh" \
    'HEALTHCHECK --interval=5s --timeout=5s --start-period=60s --retries=6 CMD ["/healthcheck.sh"]' | rt_web_build vaultwarden || return 1 ;
  rt_serve "${VAULTWARDEN_PORT}" "$(vaultwarden_serve_line)" ;
}

# Wait until the server answers its health check (/alive) from inside its container, up to 3 minutes.
function vaultwarden_wait() {
  local attempt scheme=http ;
  [ "$(vaultwarden_runtime)" = ddev ] || scheme=https ;
  for attempt in $(seq 1 90) ; do
    if ddev exec -s "$(vaultwarden_service)" -d / "bash -c 'exec 3<>/dev/tcp/127.0.0.1/${VAULTWARDEN_PORT}'" < /dev/null > /dev/null 2>&1 ; then return 0 ; fi
    sleep 2 ;
  done
  echo "The server does not answer on its port." ;
  return 1 ;
}

function vaultwarden_build() {
  trim_project_name ;
  local base_url runtime line="${LINE:-${VAULTWARDEN_DEFAULT_LINE}}" ;
  runtime="$(vaultwarden_runtime)" ;
  if ! vaultwarden_image "${line}" > /dev/null ; then
    echo "Vaultwarden ${line} is not a line this builder is proven with: ${VAULTWARDEN_LINES}. Nothing was changed." ;
    exit 1 ;
  fi
  if [ "${RUNTIME:-_none_}" != '_none_' ] && [ "${RUNTIME}" != "${runtime}" ] ; then
    echo "--runtime ${RUNTIME} needs a Webship Workspace with the container runtimes (webship/workspace#694): update the workspace, or build on DDEV." ;
    exit 1 ;
  fi
  case " ${VAULTWARDEN_RUNTIMES} " in
    *" ${runtime} "*) ;;
    *) echo "Vaultwarden builds on DDEV, Docker Compose, Podman and Kubernetes for now (--runtime ddev, docker, podman or kubernetes), not on ${runtime}: that runtime is not proven for it yet. Nothing was changed." ; exit 1 ;;
  esac
  if ! declare -F export_project_db > /dev/null ; then
    echo "Vaultwarden's database is backed up and restored through the core's database hook: it needs Webship Workspace 1.0.42 or newer (webship/workspace#937). Update the workspace. Nothing was changed." ;
    exit 1 ;
  fi
  if [ ${#PROJECT_NAME} -gt 40 ] || ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] ; then
    echo "The project name ${PROJECT_NAME} must be small letters, digits and dashes (its address and its containers take it). Nothing was changed." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;
  drop_database ;
  rm -rf "${PROJECT_NAME:?}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  ddev config --project-type=generic --webserver-type=generic --docroot="" --project-name=${PROJECT_NAME} \
    --omit-containers=db --auto < /dev/null || exit 1 ;
  if [ "${runtime}" != 'ddev' ] ; then
    vaultwarden_runtime_config "${line}" || { echo "The server's stack could not be written through the runtime layer." ; exit 1 ; } ;
  fi
  base_url="$(vaultwarden_url)" ;
  echo "Writing the server's settings: the admin token and its argon2 hash${runtime:+, on ${runtime}}$([ "${runtime}" != ddev ] && echo ', a TLS certificate')." ;
  vaultwarden_write_own "${project_path}" "${line}" "${base_url}" "${runtime}" || exit 1 ;
  if [ "${runtime}" == 'ddev' ] ; then
    vaultwarden_write_ddev_config "${project_path}" "${line}" || exit 1 ;
  fi

  if [ "${INSTALL}" == 'yes' ] || [ "${ADD_USERS}" == 'yes' ] ; then
    echo "Starting the project: Vaultwarden ${line}${runtime:+ on ${runtime}}." ;
    ddev_up start -y < /dev/null || exit 1 ;
    vaultwarden_wait || exit 1 ;
    if [ "${ADD_USERS}" == 'yes' ] ; then
      set_vaultwarden_users ;
      add_vaultwarden_users ;
    fi
    echo "${doc_name} ${PROJECT_NAME} is served: Vaultwarden ${line}, with its web vault." ;
    echo "Go to ${base_url}   (the admin panel: ${base_url}/admin, its token in ${PROJECT_NAME}/${VAULTWARDEN_OWN}/admin-token)" ;
    [ "${runtime}" = kubernetes ] && echo "The web vault needs HTTPS or localhost: reach it through a port-forward to localhost (the README says how)." ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready: Vaultwarden ${line}, at ${base_url} once started." ;
    if [ "${runtime}" = 'ddev' ] ; then echo "Serve it with: cd ${PROJECT_NAME} && ddev start   (or build with --install)" ;
    else echo "Serve it with Start in its row of the dashboard (or build with --install)" ; fi
  fi
  [ "${LAUNCH}" == 'yes' ] && ddev launch ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

function vaultwarden_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;
  if ! vaultwarden_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not a project of the Vaultwarden builder." ;
    return 1 ;
  fi
  cd "${project_path}" || return 1 ;
}

# The accounts are not made here: a signup is encrypted in the browser (its keys are made there), so the step pack's
# first run signs them up through the web vault's forms (Given the password manager has the account "…").
function add_vaultwarden_users() {
  local user user_name ;
  for user in "${users[@]}" ; do
    user_name="user_${user}_mail" ;
    echo "  ${!user_name}: signed up by the step pack's first run (cmd-tools-testing.sh <project> --run)." ;
  done
  echo "  A Vaultwarden account's keys are made in the browser at its signup, so the builder makes none from the command line." ;
}

function cancel_vaultwarden_users() {
  echo "  Disable or delete an account in the admin panel (/admin, Users): nothing was changed here." ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The database hook (webship/workspace#937): the row's Backup and Restore ask these first, on every runtime.
# ---------------------------------------------------------------------------------------------------------------------

function vaultwarden_db_extension() {
  echo "${VAULTWARDEN_DB_EXTENSION}" ;
}

# Write the server's database to <file>: the server's own backup (VACUUM INTO data/db_<time>.sqlite3, a consistent
# copy while it serves), moved out of the data folder to <file>.
function vaultwarden_export_db() {
  local file="$1" made project ; project="$(basename "$(pwd)")" ;
  made="$(ddev exec -s "$(vaultwarden_service)" -d /var/www/html "sh -c 'set -a && . ./${VAULTWARDEN_OWN}/env.sh && set +a && /vaultwarden backup'" < /dev/null 2>&1 \
    | sed 's/\x1b\[[0-9;]*m//g' | sed -n "s#.*Backup to '\([^']*\)' was successful.*#\1#p" | tail -1)" ;
  made="${made#/var/www/html/}" ;
  if [ -z "${made}" ] || [ ! -s "${made}" ] || [ "$(head -c 15 "${made}")" != 'SQLite format 3' ] ; then
    echo "The database of ${project} could not be backed up by the server." >&2 ;
    [ -n "${made}" ] && rm -f "${made}" ;
    return 1 ;
  fi
  mv "${made}" "${file}" || return 1 ;
  echo "The database of ${project} (SQLite, the server's own backup) is in ${file}." ;
}

# Put <file> back as the server's database: checked first (PRAGMA integrity_check, in a throwaway run of Python's
# image), then, the server stopped, put in place with the old -wal and -shm removed, and the server started again.
function vaultwarden_import_db() {
  local file="$1" project answer dir ; project="$(basename "$(pwd)")" ;
  if [ "$(head -c 15 "${file}" 2> /dev/null)" != 'SQLite format 3' ] ; then
    echo "${file##*/} is not a SQLite database. Nothing was changed." >&2 ;
    return 1 ;
  fi
  dir="$(cd "$(dirname "${file}")" && pwd)" ;
  answer="$(docker run --rm --network none -v "${dir}:/check:ro" "${VAULTWARDEN_PYTHON_IMAGE}" python -c "
import sqlite3, sys
c = sqlite3.connect('file:/check/' + sys.argv[1] + '?mode=ro&immutable=1', uri=True)
print(c.execute('PRAGMA integrity_check').fetchone()[0])" "$(basename "${file}")" 2>&1 | tail -1)" ;
  if [ "${answer}" != ok ] ; then
    echo "${file##*/} is not whole (${answer:-no answer}). The database of ${project} is as it was." >&2 ;
    return 1 ;
  fi
  ddev stop < /dev/null > /dev/null 2>&1 ;
  cp "${file}" "${VAULTWARDEN_DATA}/db.sqlite3.new" && rm -f "${VAULTWARDEN_DATA}/db.sqlite3-wal" "${VAULTWARDEN_DATA}/db.sqlite3-shm" \
    && mv "${VAULTWARDEN_DATA}/db.sqlite3.new" "${VAULTWARDEN_DATA}/db.sqlite3" || { echo "The file could not be put in place." >&2 ; return 1 ; } ;
  ddev start -y < /dev/null > /dev/null 2>&1 || { echo "The server did not start again after the restore." >&2 ; return 1 ; } ;
  echo "The database of ${project} is now ${file##*/}." ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The step pack in the testing stack
# ---------------------------------------------------------------------------------------------------------------------

# The step pack in the testing stack of a project of this builder: the pack in package.json, its step definitions in
# cucumber.js after webship-js's own, the project's address where the scaffold has its placeholder, the accounts the
# scenarios name (worldParameters.users: tester and other, their master passwords from the environment, the
# workspace's by default), the admin token (from VAULTWARDEN_ADMIN_TOKEN, or read at the run from the project's own
# .webship-vaultwarden/admin-token, never written into cucumber.js), the console lines a stock web vault logs and the
# refusals the first feature asks for, and a first feature. Every part is skipped when it is already done.
function testing_configure_vaultwarden() {
  local project_path="$1" address ;
  vaultwarden_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Vaultwarden: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi
  address="$(cd "${project_path}" && PROJECT_NAME="${PROJECT_NAME:-$(basename "${project_path}")}" vaultwarden_url)" ;
  echo "Adding the Vaultwarden step pack (${VAULTWARDEN_STEPS_PACKAGE} ${VAULTWARDEN_STEPS_VERSION}).";
  python3 - "${project_path}" "${VAULTWARDEN_STEPS_PACKAGE}" "${VAULTWARDEN_STEPS_VERSION}" "${address}" "${VAULTWARDEN_OWN}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, address, own = sys.argv[1:6]

pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    entry = "'node_modules/%s/tests/step-definitions/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + entry + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + entry + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + entry)
    print('  cucumber.js: the step definitions of %s' % pack)

wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if wp and not re.search(r"^\s*users:\s*\{", src, re.M):
    indent = wp.group(1) + '  '
    users = ["users: {",
             "  tester: { email: process.env.VAULTWARDEN_TESTER_EMAIL || 'webship-tester@example.com', name: 'Webship Tester', password: process.env.VAULTWARDEN_TESTER_PASSWORD || 'dD.123123ddd' },",
             "  other: { email: process.env.VAULTWARDEN_OTHER_EMAIL || 'webship-other@example.com', name: 'Webship Other', password: process.env.VAULTWARDEN_OTHER_PASSWORD || 'dD.123123ddd' },",
             "},"]
    src = src[:wp.end()] + '\n' + '\n'.join(indent + l for l in users) + src[wp.end():]
    print('  cucumber.js: the accounts tester and other (VAULTWARDEN_TESTER_PASSWORD, VAULTWARDEN_OTHER_PASSWORD)')
    wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)

if wp and not re.search(r"^\s*vaultwarden:\s*\{", src, re.M):
    indent = wp.group(1) + '  '
    lines = ["// The admin panel's token: from the environment, or the project's own file, read at the run (never written here).",
             "vaultwarden: {",
             "  adminToken: process.env.VAULTWARDEN_ADMIN_TOKEN || (() => { try { return require('fs').readFileSync(require('path').join(__dirname, '%s/admin-token'), 'utf8').trim(); } catch (e) { return ''; } })()," % own,
             "},"]
    src = src[:wp.end()] + '\n' + '\n'.join(indent + l for l in lines) + src[wp.end():]
    print('  cucumber.js: the admin token, read at the run from %s/admin-token' % own)
    wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)

if wp and 'Null or undefined account' not in src:
    patterns = [
        '^Unhandled error in angular Error: Null or undefined account(?:$|\\s)',
        '^Unhandled error in angular Error: You cannot build a user key without a valid UserId, building for key organizations_organizations(?:$|\\s)',
        '^Failed to load resource: the server responded with a status of 401 \\([^)]*\\) @ [^ ]+/admin$',
    ]
    joined = json.dumps('|'.join(patterns))
    empty = re.search(r"(\bignore:\s*)(''|\"\"|null)", src)
    block = re.search(r"^([ \t]*)javascript:[ \t]*\{[ \t]*$", src, re.M)
    if empty:
        src = src[:empty.start(2)] + joined + src[empty.end(2):]
    elif block:
        src = src[:block.end()] + '\n' + block.group(1) + '  ignore: ' + joined + ',' + src[block.end():]
    else:
        indent = wp.group(1) + '  '
        src = src[:wp.end()] + '\n' + indent + "// Two lines a stock web vault logs, and the admin panel's refusal the first feature asks for." + '\n' + indent + 'javascript: { ignore: ' + joined + ' },' + src[wp.end():]
    print("  cucumber.js: the two lines a stock web vault logs, and the admin panel's 401, let through")

placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if address and placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the server (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF
  local feature="${WORKSPACE_SCRIPTS}/plugins/vaultwarden/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" && echo "  tests/features/site.feature: a first feature" ;
  fi
}
