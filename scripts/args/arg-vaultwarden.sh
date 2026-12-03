#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, and its project on the container runtime.')
parser.add_argument('--runtime',
                    dest='RUNTIME',
                    default="_none_",
                    choices=['ddev', 'docker', 'podman', 'kubernetes'],
                    help='The container runtime to build on: ddev (the default, or container.runtime of settings.yml), docker (Docker Compose), podman or kubernetes. The web vault needs HTTPS: off DDEV the server serves its own TLS.')
parser.add_argument('--line',
                    dest='LINE',
                    default="1.37.5",
                    choices=['1.37.5', '1.36.0'],
                    help='The line of Vaultwarden: 1.37.5, the latest (web vault 2026.10.1), or 1.36.0 (web vault 2026.4.1). [default %(default)s]')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help="Start the server and check that it answers.")
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help="Say how the default accounts are made: by the step pack's first run, through the web vault's forms (a Vaultwarden account's keys are made in the browser).")
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the web vault in a browser when it is ready.')
ARGEOF
