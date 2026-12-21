#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The Portainer CE project in this workspace.')
parser.add_argument('-d', '--docker',
                    default="_none_",
                    help='The docker CLI on the project\'s own engine (never the host\'s), with its arguments. A value that starts with a dash is joined to the flag with =. Example: --docker "ps -a"')
parser.add_argument('-r', '--restart',
                    action='store_true',
                    default=False,
                    help='Restart the project\'s containers (the app, its engine and nginx).')
parser.add_argument('--logs',
                    action='store_true',
                    default=False,
                    help='Show the end of the app\'s log.')
parser.add_argument('--counts',
                    action='store_true',
                    default=False,
                    help='Say what the app and its engine hold (accounts, teams, stacks, containers, images, volumes, networks), to compare test runs.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='Make the default accounts administrator and user again (their passwords and roles back).')
parser.add_argument('-x', '--cancel-users',
                    action='store_true',
                    default=False,
                    help='Remove the default accounts from the app, all but the first administrator.')
ARGEOF
