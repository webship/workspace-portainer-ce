#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, its DDEV project and its host name.')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help='Add the test content of the step pack to the project\'s own Docker engine: the images alpine:3.21 and webship-idle:1.0, the containers webship-web (running) and webship-worker (exited), the volume webship-data and the network webship-net. Without it the engine starts empty.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='Make the default accounts administrator (an administrator) and user (a standard user in the team Operators, which may use the environment local), with the workspace\'s shared password. What the test scenarios log in as.')
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the app in a browser when it is ready.')
ARGEOF
