#!/usr/bin/env bash

# Portainer CE for the Webship Workspace: make a container-management app (the Community Edition, from its official
# image) in a project of its own, managing a Docker engine of its own (Docker in Docker, never the host's socket);
# with --install the test content of the step pack (images, containers, a volume and a network in that engine), and
# with --add-users its default accounts; run the docker CLI on its engine; and wire its step pack into the testing
# setup.
#
# Placed by `plugins.sh --install portainer-ce` in core/scripts/plugins/portainer-ce/functions/, where bootstrap
# sources it after the core's own functions. Everything runs in the project's containers (DDEV by default), never on
# the host:
#   web        nginx, sending the project's address to the app (and its WebSockets);
#   portainer  the app, from the official image, its data in a volume of the project;
#   engine     a Docker engine of the project, on the project's network only (tcp://engine:2375); the app's one
#              environment, named "local".
# Each container is capped at 1 GB.
#
# DDEV has no project type for it, so a project is recognised by a file (.ddev/config.portainer-ce.yaml, written by
# the builder), and four names are the ones the core's tools look for (with a dash, as the plugin is named, and with
# an underscore):
#   set_portainer_ce_users          the default accounts               (cmd-tools-add-users.sh <project> portainer-ce)
#   add_portainer_ce_users          write them into the app            (the same tool, and --add-users of the builder)
#   cancel_portainer_ce_users       remove them                        (cmd-tools-cancel-users.sh <project> portainer-ce)
#   testing_configure_portainer_ce  the step pack in the testing stack (cmd-tools-testing.sh <project>)

# The step pack the app is tested with and the release line it is required at.
readonly PORTAINER_CE_STEPS_PACKAGE='@webship-js/portainer-ce-steps';
readonly PORTAINER_CE_STEPS_VERSION='^2.0.0';

# The releases of the images: the app (an LTS release) and the Docker engine it manages.
readonly PORTAINER_CE_VERSION="${PORTAINER_CE_VERSION:-2.45.6}";
readonly PORTAINER_CE_ENGINE_VERSION="${PORTAINER_CE_ENGINE_VERSION:-29.10.2}";

# The image the test content is made from, and the image made from it whose containers keep running.
readonly PORTAINER_CE_SEED_IMAGE='alpine:3.21';
readonly PORTAINER_CE_IDLE_IMAGE='webship-idle:1.0';

# The environment the app manages, and the team of the standard accounts.
readonly PORTAINER_CE_ENVIRONMENT='local';
readonly PORTAINER_CE_TEAM='Operators';

# The default accounts, the ones a scenario logs in as: administrator does everything (the environment, users,
# teams, settings); user is a standard user, a member of the team "Operators", which may use the environment "local".
# Accounts are configuration, created once in the app; a test suite never creates or deletes one. The sign-in page
# asks for the username, and the user menu at the top of the app shows it.
function set_portainer_ce_users() {
  users=(administrator user);
  local u ;
  for u in "${users[@]}" ; do
    printf -v "user_${u}_name" '%s' "${u}" ;
    printf -v "user_${u}_mail" '%s' "${u}@example.com" ;
    printf -v "user_${u}_password" '%s' 'dD.123123ddd' ;
  done
  user_administrator_role='administrator' ;
  user_user_role='standard' ;
}
function set_portainer-ce_users() { set_portainer_ce_users "$@" ; }

# Is this folder a Portainer CE project? The builder leaves .ddev/config.portainer-ce.yaml in it.
function portainer_ce_is_project() {
  [ -f "${1}/.ddev/config.portainer-ce.yaml" ] ;
}

# Go to the project a tool was asked about, or say why not.
function portainer_ce_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}";
  if [ ! -d "${project_path}" ] ; then
    echo "No project ${PROJECT_NAME} in ${WORKSPACE_ROOT}/${doc_name}." ;
    return 1 ;
  fi
  if ! portainer_ce_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not a Portainer CE project (it has no .ddev/config.portainer-ce.yaml)." ;
    return 1 ;
  fi
  cd "${project_path}" || return 1 ;
}

# The files the container tool is told about the project: the app and its engine as two services, nginx in front of
# the app, the memory caps, and the plugin's claim on the project.
function portainer_ce_write_ddev_config() {
  local project_path="$1";
  mkdir -p "${project_path}/.ddev/nginx_full" "${project_path}/public" || return 1 ;
  cat > "${project_path}/.ddev/config.portainer-ce.yaml" <<YAMLEOF
# Portainer CE in this project. Written by the Portainer CE builder of the workspace; build again rather than editing
# by hand. The web container serves no files of its own: its nginx sends the project's address to the app (the
# "portainer" service, .ddev/docker-compose.portainer-ce.yaml), which manages the project's own Docker engine (the
# "engine" service). PORTAINER_URL is where the app answers inside the project.
web_environment:
  - PORTAINER_URL=http://portainer:9000
YAMLEOF
  cat > "${project_path}/.ddev/docker-compose.portainer-ce.yaml" <<YAMLEOF
# Written by the Portainer CE builder of the workspace.
#   engine     a Docker engine of the project (Docker in Docker), on the project's network only (tcp://engine:2375,
#              never published on the host). The app manages this engine and nothing else: the host's Docker socket
#              is never mounted.
#   portainer  the app, from its official image, with this engine as its one environment; its data in a volume.
services:
  web:
    mem_limit: 1g
  engine:
    image: docker:${PORTAINER_CE_ENGINE_VERSION}-dind
    container_name: ddev-\${DDEV_SITENAME}-engine
    privileged: true
    restart: "no"
    command: ["dockerd", "--host=tcp://0.0.0.0:2375", "--host=unix:///var/run/docker.sock", "--tls=false"]
    environment:
      DOCKER_TLS_CERTDIR: ""
    mem_limit: 1g
    labels:
      com.ddev.site-name: \${DDEV_SITENAME}
      com.ddev.approot: \${DDEV_APPROOT}
    volumes:
      - engine-data:/var/lib/docker
  portainer:
    image: portainer/portainer-ce:${PORTAINER_CE_VERSION}
    container_name: ddev-\${DDEV_SITENAME}-portainer
    restart: "no"
    command: ["-H", "tcp://engine:2375"]
    depends_on:
      - engine
    expose:
      - "9000"
    mem_limit: 1g
    labels:
      com.ddev.site-name: \${DDEV_SITENAME}
      com.ddev.approot: \${DDEV_APPROOT}
    volumes:
      - app-data:/data
volumes:
  engine-data:
  app-data:
YAMLEOF
  cat > "${project_path}/.ddev/nginx_full/nginx-site.conf" <<'NGINXEOF'
# Written by the Portainer CE builder of the workspace. Every request goes to the app (the "portainer" service, its
# plain HTTP port 9000), WebSockets included (a container's console uses them). DDEV's router ends HTTPS and forwards
# plain HTTP here, so the app is told the scheme the router forwarded.
map $http_x_forwarded_proto $forwarded_scheme {
    default $http_x_forwarded_proto;
    ''      $scheme;
}
map $http_upgrade $connection_upgrade {
    default upgrade;
    ''      close;
}
server {
    listen 80 default_server;
    listen 443 ssl default_server;
    ssl_certificate /etc/ssl/certs/master.crt;
    ssl_certificate_key /etc/ssl/certs/master.key;
    include /etc/nginx/monitoring.conf;
    error_log /dev/stdout info;
    access_log /var/log/nginx/access.log;
    client_max_body_size 64m;
    location / {
        resolver 127.0.0.11 valid=10s ipv6=off;
        set $app http://portainer:9000;
        proxy_pass $app;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto $forwarded_scheme;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-For $remote_addr;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;
        proxy_http_version 1.1;
        proxy_buffering off;
        proxy_read_timeout 300;
    }
}
NGINXEOF
  printf '%s\n' '<!doctype html><title>Container management</title><p>Every request of this project goes to the container-management app.</p>' > "${project_path}/public/index.html" ;
}

# A command in a container of the project, with stdin closed: an open stdin pipe keeps some tools waiting for input
# when a builder runs in the background.
function portainer_ce_web() { ddev exec "$*" < /dev/null ; }
function portainer_ce_engine() { ddev exec -s engine "$*" < /dev/null ; }

# The session token of the builder (an Authorization or X-Setup-Token header line) and every request body travel in
# files only their owner reads, in .ddev/ of the project, never on a command line.
readonly PORTAINER_CE_TOKEN_FILE='.ddev/.portainer-ce-token';

# A call to the app's API from the web container. $3 is a body file under the project (or empty).
function portainer_ce_api() {
  local method="$1" path="$2" body="${3:-}" args ;
  args="-sS --max-time 60 -X ${method} -H 'Content-Type: application/json'" ;
  [ -s "${PORTAINER_CE_TOKEN_FILE}" ] && args="${args} -H @/var/www/html/${PORTAINER_CE_TOKEN_FILE}" ;
  [ -n "${body}" ] && args="${args} --data-binary @/var/www/html/${body}" ;
  portainer_ce_web "curl ${args} http://portainer:9000/api${path}" ;
}

# A request body: python3 writes the JSON, the password coming in through the environment (PORTAINER_CE_PASSWORD).
function portainer_ce_body() {
  (umask 077 ; python3 -c "$2" > "$1") ;
}

function portainer_ce_json() { python3 -c "import json,sys; d=json.load(sys.stdin); $1" ; }

# Wait until the engine and the app answer in the project.
function portainer_ce_wait() {
  local i ;
  for i in $(seq 1 90) ; do
    if portainer_ce_engine 'docker version --format "{{.Server.Version}}"' > /dev/null 2>&1 \
      && portainer_ce_web 'curl -fsS -o /dev/null --max-time 5 http://portainer:9000/api/system/status' > /dev/null 2>&1 ; then
      return 0 ;
    fi
    sleep 2 ;
  done
  echo "The app or its engine did not answer; the last lines of their logs:" ;
  ddev logs -s portainer --tail 20 < /dev/null 2>&1 | tail -20 ;
  ddev logs -s engine --tail 20 < /dev/null 2>&1 | tail -20 ;
  return 1 ;
}

# The release of the app, from its own API.
function portainer_ce_release() {
  portainer_ce_web 'curl -fsS --max-time 10 http://portainer:9000/api/system/status' 2>/dev/null | portainer_ce_json 'print(d.get("Version","unknown"))' 2>/dev/null || echo 'not answering' ;
}

# A session of the first administrator, for the builder and the tool.
function portainer_ce_sign_in() {
  set_portainer_ce_users ;
  export PORTAINER_CE_PASSWORD="${user_administrator_password}" ;
  rm -f "${PORTAINER_CE_TOKEN_FILE}" ;
  portainer_ce_body .ddev/.portainer-ce-auth.json 'import json,os; print(json.dumps({"Username":"administrator","Password":os.environ["PORTAINER_CE_PASSWORD"]}))' ;
  local answer ;
  answer="$(portainer_ce_api POST /auth .ddev/.portainer-ce-auth.json)" ;
  rm -f .ddev/.portainer-ce-auth.json ;
  (umask 077 ; printf '%s' "${answer}" | portainer_ce_json 'print("Authorization: Bearer " + d["jwt"])' > "${PORTAINER_CE_TOKEN_FILE}" 2>/dev/null) || {
    rm -f "${PORTAINER_CE_TOKEN_FILE}" ;
    echo "The administrator could not sign in to the app." ;
    return 1 ;
  }
}

# The first administrator, at once (the app shuts itself down when nobody makes one within five minutes of its
# start): the setup token the app wrote in its log goes in an X-Setup-Token header, from a file, never printed. Then
# the app's anonymous statistics are turned off and its environment is named "local".
function portainer_ce_first_run() {
  set_portainer_ce_users ;
  export PORTAINER_CE_PASSWORD="${user_administrator_password}" ;
  (umask 077 ; ddev logs -s portainer < /dev/null 2>&1 | sed -n 's/^setup_token=\([0-9a-f]*\).*/X-Setup-Token: \1/p' | tail -n 1 > "${PORTAINER_CE_TOKEN_FILE}") ;
  [ -s "${PORTAINER_CE_TOKEN_FILE}" ] || { echo "The app wrote no setup token in its log." ; return 1 ; } ;
  portainer_ce_body .ddev/.portainer-ce-admin.json 'import json,os; print(json.dumps({"Username":"administrator","Password":os.environ["PORTAINER_CE_PASSWORD"]}))' ;
  portainer_ce_api POST /users/admin/init .ddev/.portainer-ce-admin.json | portainer_ce_json 'print("  administrator: the first administrator (id %s)" % d["Id"])' || {
    rm -f .ddev/.portainer-ce-admin.json "${PORTAINER_CE_TOKEN_FILE}" ;
    echo "The first administrator could not be made." ;
    return 1 ;
  }
  rm -f .ddev/.portainer-ce-admin.json "${PORTAINER_CE_TOKEN_FILE}" ;
  portainer_ce_sign_in || return 1 ;
  portainer_ce_body .ddev/.portainer-ce-settings.json 'import json; print(json.dumps({"EnableTelemetry": False}))' ;
  portainer_ce_api PUT /settings .ddev/.portainer-ce-settings.json > /dev/null ;
  local endpoint_id ;
  endpoint_id="$(portainer_ce_api GET /endpoints | portainer_ce_json 'print(d[0]["Id"])')" ;
  portainer_ce_body .ddev/.portainer-ce-endpoint.json "import json; print(json.dumps({'Name':'${PORTAINER_CE_ENVIRONMENT}'}))" ;
  portainer_ce_api PUT "/endpoints/${endpoint_id}" .ddev/.portainer-ce-endpoint.json > /dev/null ;
  rm -f .ddev/.portainer-ce-settings.json .ddev/.portainer-ce-endpoint.json "${PORTAINER_CE_TOKEN_FILE}" ;
  echo "  environment ${PORTAINER_CE_ENVIRONMENT}: the project's Docker engine" ;
}

# The test content of the step pack, in the engine: the scenarios read these and leave them as they are.
function portainer_ce_add_test_content() {
  portainer_ce_engine "docker pull -q ${PORTAINER_CE_SEED_IMAGE}" > /dev/null || return 1 ;
  portainer_ce_engine "docker volume inspect webship-data > /dev/null 2>&1 || docker volume create webship-data" > /dev/null ;
  portainer_ce_engine "docker network inspect webship-net > /dev/null 2>&1 || docker network create webship-net" > /dev/null ;
  portainer_ce_engine "docker rm -f webship-web webship-worker > /dev/null 2>&1; true" ;
  portainer_ce_engine "docker run -d --name webship-web --network webship-net -v webship-data:/data --label org.webship.role=web ${PORTAINER_CE_SEED_IMAGE} sleep infinity" > /dev/null || return 1 ;
  portainer_ce_engine "docker run --name webship-worker --label org.webship.role=worker ${PORTAINER_CE_SEED_IMAGE} echo done" > /dev/null || return 1 ;
  portainer_ce_engine "docker commit --change 'CMD sleep infinity' --change 'LABEL org.webship.role=idle' webship-worker ${PORTAINER_CE_IDLE_IMAGE}" > /dev/null || return 1 ;
  echo "  engine: ${PORTAINER_CE_SEED_IMAGE} and ${PORTAINER_CE_IDLE_IMAGE}, the containers webship-web (running) and webship-worker (exited), the volume webship-data, the network webship-net" ;
}

# Was the test content added (--install)? The engine then holds the container webship-web.
function portainer_ce_is_installed() {
  portainer_ce_engine 'docker inspect webship-web' > /dev/null 2>&1 ;
}

# Build a Portainer CE project from nothing: the containers, the first administrator, and with --install the test
# content of the step pack (with its accounts when asked for).
function portainer_ce_build() {
  trim_project_name ;
  if ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]] ; then
    echo "The project name \"${PROJECT_NAME}\" must be small letters, digits and dashes: it is the host name of the app." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;

  drop_database ;
  rm -rf "${PROJECT_NAME}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  # nginx in the web container (in front of the app), no database container.
  ddev config --project-type=php --docroot=public --webserver-type=nginx-fpm --project-name=${PROJECT_NAME} \
    --omit-containers=db --nodejs-version=$(ddev_nodejs_version) < /dev/null || exit 1 ;
  portainer_ce_write_ddev_config "${project_path}" || exit 1 ;
  ddev_up start -y || exit 1 ;
  portainer_ce_wait || exit 1 ;
  portainer_ce_first_run || exit 1 ;

  if [ "${ADD_USERS}" == 'yes' ] ; then
    set_portainer_ce_users ;
    add_portainer_ce_users || exit 1 ;
    cd "${project_path}" || exit 1 ;
  fi
  if [ "${INSTALL}" == 'yes' ] ; then
    portainer_ce_add_test_content || { echo "The test content could not be made in the engine." ; exit 1 ; } ;
  fi
  echo "${doc_name} ${PROJECT_NAME} has been built: Portainer CE $(portainer_ce_release), managing the project's own Docker engine ${PORTAINER_CE_ENGINE_VERSION}." ;
  echo "Go to https://${PROJECT_NAME}.ddev.site (administrator, the workspace's shared password)" ;

  if [ "${LAUNCH}" == 'yes' ] ; then
    ddev launch ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name};
}

# Write the default accounts into the app: administrator is the first administrator (its password set back); every
# other account a standard user, a member of the team "Operators", which may use the environment "local".
function add_portainer_ce_users() {
  portainer_ce_enter_project || return 1 ;
  portainer_ce_sign_in || { cd ${WORKSPACE_ROOT}/${doc_name}; return 1 ; } ;
  local u n p r id team_id endpoint_id list ;
  list="$(portainer_ce_api GET /users)" ;
  team_id="$(portainer_ce_api GET /teams | portainer_ce_json "print(next((str(t['Id']) for t in d if t['Name']=='${PORTAINER_CE_TEAM}'), ''))")" ;
  if [ -z "${team_id}" ] ; then
    portainer_ce_body .ddev/.portainer-ce-team.json "import json; print(json.dumps({'Name':'${PORTAINER_CE_TEAM}'}))" ;
    team_id="$(portainer_ce_api POST /teams .ddev/.portainer-ce-team.json | portainer_ce_json 'print(d["Id"])')" ;
    rm -f .ddev/.portainer-ce-team.json ;
  fi
  for u in "${users[@]}" ; do
    n="user_${u}_name"; p="user_${u}_password"; r="user_${u}_role";
    export PORTAINER_CE_USERNAME="${!n}" PORTAINER_CE_PASSWORD="${!p}" ;
    echo " ---------------------------------------------------------------- ";
    echo "      User name: ${!n}";
    echo "           Role: ${!r:-standard}";
    echo " ================================================================= ";
    id="$(printf '%s' "${list}" | portainer_ce_json "print(next((str(x['Id']) for x in d if x['Username']=='${!n}'), ''))")" ;
    local role=2 ; [ "${!r}" == 'administrator' ] && role=1 ;
    if [ -z "${id}" ] ; then
      portainer_ce_body .ddev/.portainer-ce-user.json "import json,os; print(json.dumps({'Username':os.environ['PORTAINER_CE_USERNAME'],'Password':os.environ['PORTAINER_CE_PASSWORD'],'Role':${role}}))" ;
      id="$(portainer_ce_api POST /users .ddev/.portainer-ce-user.json | portainer_ce_json 'print(d["Id"])')" ;
    elif [ "${!n}" != 'administrator' ] ; then
      portainer_ce_body .ddev/.portainer-ce-user.json "import json,os; print(json.dumps({'Role':${role},'NewPassword':os.environ['PORTAINER_CE_PASSWORD']}))" ;
      portainer_ce_api PUT "/users/${id}" .ddev/.portainer-ce-user.json > /dev/null ;
    fi
    rm -f .ddev/.portainer-ce-user.json ;
    if [ "${role}" == 2 ] && ! portainer_ce_api GET "/teams/${team_id}/memberships" | portainer_ce_json "import sys; sys.exit(0 if any(m['UserID']==${id} for m in d) else 1)" ; then
      portainer_ce_body .ddev/.portainer-ce-member.json "import json; print(json.dumps({'UserID':${id},'TeamID':${team_id},'Role':2}))" ;
      portainer_ce_api POST /team_memberships .ddev/.portainer-ce-member.json > /dev/null ;
      rm -f .ddev/.portainer-ce-member.json ;
    fi
  done
  endpoint_id="$(portainer_ce_api GET /endpoints | portainer_ce_json "print(next((str(e['Id']) for e in d if e['Name']=='${PORTAINER_CE_ENVIRONMENT}'), ''))")" ;
  portainer_ce_body .ddev/.portainer-ce-access.json "import json; print(json.dumps({'TeamAccessPolicies':{'${team_id}':{'RoleId':0}}}))" ;
  portainer_ce_api PUT "/endpoints/${endpoint_id}" .ddev/.portainer-ce-access.json > /dev/null ;
  rm -f .ddev/.portainer-ce-access.json "${PORTAINER_CE_TOKEN_FILE}" ;
  echo "The password is the workspace's shared test password. The team ${PORTAINER_CE_TEAM} may use the environment ${PORTAINER_CE_ENVIRONMENT}." ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}
function add_portainer-ce_users() { add_portainer_ce_users "$@" ; }

# Remove the default accounts from the app, all but the first administrator (the app keeps one administrator; its
# password stays the shared one).
function cancel_portainer_ce_users() {
  portainer_ce_enter_project || return 1 ;
  portainer_ce_sign_in || { cd ${WORKSPACE_ROOT}/${doc_name}; return 1 ; } ;
  local u n id list ;
  list="$(portainer_ce_api GET /users)" ;
  for u in "${users[@]}" ; do
    n="user_${u}_name" ;
    [ "${!n}" == 'administrator' ] && { echo "  administrator: kept (the first administrator)" ; continue ; } ;
    id="$(printf '%s' "${list}" | portainer_ce_json "print(next((str(x['Id']) for x in d if x['Username']=='${!n}'), ''))")" ;
    if [ -n "${id}" ] ; then
      portainer_ce_api DELETE "/users/${id}" > /dev/null ;
      echo "  ${!n}: removed" ;
    fi
  done
  rm -f "${PORTAINER_CE_TOKEN_FILE}" ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}
function cancel_portainer-ce_users() { cancel_portainer_ce_users "$@" ; }

# What the app and its engine hold, one sorted line each, to compare test runs.
function portainer_ce_counts() {
  portainer_ce_sign_in || return 1 ;
  echo "accounts: $(portainer_ce_api GET /users | portainer_ce_json 'print(" ".join(sorted("%s(%s)" % (u["Username"], u["Role"]) for u in d)))')" ;
  echo "teams: $(portainer_ce_api GET /teams | portainer_ce_json 'print(" ".join(sorted(t["Name"] for t in d)) or "none")')" ;
  echo "stacks: $(portainer_ce_api GET /stacks | portainer_ce_json 'print(" ".join(sorted(s["Name"] for s in d)) or "none")')" ;
  echo "environments: $(portainer_ce_api GET /endpoints | portainer_ce_json 'print(" ".join(sorted(e["Name"] for e in d)))')" ;
  rm -f "${PORTAINER_CE_TOKEN_FILE}" ;
  echo "containers: $(portainer_ce_engine 'docker ps -a --format "{{.Names}}:{{.State}}"' | sort | tr '\n' ' ')" ;
  echo "images: $(portainer_ce_engine 'docker image ls --format "{{.Repository}}:{{.Tag}}"' | sort | tr '\n' ' ')" ;
  echo "volumes: $(portainer_ce_engine 'docker volume ls --format "{{.Name}}"' | sort | tr '\n' ' ')" ;
  echo "networks: $(portainer_ce_engine 'docker network ls --format "{{.Name}}"' | sort | tr '\n' ' ')" ;
}

# What cmd-tools-portainer-ce-cli.sh does: the first of --docker, --restart, --logs, --counts, --add-users,
# --cancel-users that was asked for; with none of them, what the app is.
function portainer_ce_cli_tool() {
  trim_project_name ;
  portainer_ce_enter_project || exit 1 ;

  if ! ddev describe -j 2>/dev/null | grep -q '"status":"running"' ; then
    ddev start -y < /dev/null || exit 1 ;
  fi

  if [ ! "${DOCKER}" == '_none_' ] ; then
    # Unquoted on purpose: --docker "ps -a" is a command and its arguments, run on the project's own engine.
    portainer_ce_engine "docker ${DOCKER}" ;
    exit $? ;
  fi

  if [ "${RESTART}" == 'yes' ] ; then
    ddev restart < /dev/null || exit 1 ;
    portainer_ce_wait || exit 1 ;
    echo "Portainer CE $(portainer_ce_release): served again at https://${PROJECT_NAME}.ddev.site" ;
  elif [ "${LOGS}" == 'yes' ] ; then
    ddev logs -s portainer --tail 100 < /dev/null | grep -v 'setup_token=' ;
  elif [ "${COUNTS}" == 'yes' ] ; then
    portainer_ce_counts || exit 1 ;
  elif [ "${ADD_USERS}" == 'yes' ] ; then
    set_portainer_ce_users ;
    add_portainer_ce_users || exit 1 ;
  elif [ "${CANCEL_USERS}" == 'yes' ] ; then
    set_portainer_ce_users ;
    cancel_portainer_ce_users || exit 1 ;
  else
    echo "${doc_name}/${PROJECT_NAME}: Portainer CE $(portainer_ce_release) at https://${PROJECT_NAME}.ddev.site" ;
    echo "Engine: Docker $(portainer_ce_engine 'docker version --format "{{.Server.Version}}"' 2>/dev/null || echo 'not answering') (the project's own, Docker in Docker)" ;
    if portainer_ce_is_installed ; then echo "Test content: ${PORTAINER_CE_STEPS_PACKAGE}" ; else echo "Test content: none (build again with --install)" ; fi
    echo "Holds:" ;
    portainer_ce_counts ;
  fi
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The step pack in the testing stack of a Portainer CE project. The core's testing_configure calls this in
# the project folder once webship-js is scaffolded and before the dependencies are installed; for a
# project that is not Portainer CE it changes nothing.
#
# It adds the pack to package.json, lists its step definitions in cucumber.js after webship-js's own,
# gives cucumber.js the tags that keep the pack's assertions that must fail out of a normal run, the
# users registry of the default accounts (a handle a scenario reads, mapped to the username the sign-in
# page asks for), and the address of the app, and writes a first feature when the project has none of
# its own. Every part is skipped when it is already there, so a second run adds what the first missed
# and never resets a suite. The suite lives in tests/ of the project, next to the app.
function testing_configure_portainer_ce() {
  local project_path="$1";
  portainer_ce_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Portainer CE: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi

  echo "Adding the Portainer CE step pack (${PORTAINER_CE_STEPS_PACKAGE} ${PORTAINER_CE_STEPS_VERSION}).";
  set_portainer_ce_users ;
  local registry="" user user_mail user_password ;
  for user in "${users[@]}" ; do
    user_mail="user_${user}_name"; user_password="user_${user}_password";
    registry="${registry}${user}|${!user_mail}|${!user_password}"$'\n' ;
  done

  local site_name ;
  site_name="$(sed -n 's/^name:[[:space:]]*"\{0,1\}\([A-Za-z0-9._-]*\)"\{0,1\}[[:space:]]*$/\1/p' "${project_path}/.ddev/config.yaml" | head -n 1)" ;

  python3 - "${project_path}" "${PORTAINER_CE_STEPS_PACKAGE}" "${PORTAINER_CE_STEPS_VERSION}" "${registry}" "https://${site_name:-${PROJECT_NAME}}.ddev.site" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, registry, address = sys.argv[1:6]

# package.json: the pack as a dev dependency, at the release line this plugin was proven on. The
# project's package.json is the app's too (the app is at the project's root): only the dev
# dependencies change.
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
    line = "'node_modules/%s/tests/step-definitions/**/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + line + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + line + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + line)
    print('  cucumber.js: the step definitions of %s' % pack)

if not re.search(r"^[ \t]*tags:", src, re.M):
    default = re.search(r"^([ \t]*)default:[ \t]*\{[ \t]*$", src, re.M)
    if default:
        pad = default.group(1) + '  '
        block = [
            pad + "// The pack's assertions that must fail are no part of a normal run.",
            pad + "tags: process.env.CUCUMBER_TAGS || 'not @wip and not @must-fail',",
        ]
        src = src[:default.end()] + '\n' + '\n'.join(block) + src[default.end():]
        print('  cucumber.js: the tags that keep the assertions that must fail out of a normal run')

world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if not world:
    sys.exit("  cucumber.js has no worldParameters block to add the users registry to.")
pad = world.group(1) + '  '
additions = []
if not re.search(r"^[ \t]*users:[ \t]*\{", src, re.M):
    rows = [r.split('|') for r in registry.splitlines() if r.strip()]
    additions += [
        pad + "// The users registry: a handle a scenario reads, mapped to the username the sign-in page asks for (the",
        pad + "// default accounts: cmd-tools-portainer-ce-cli.sh --add-users). WEBSHIP_USER_<HANDLE>_USERNAME and",
        pad + "// _PASSWORD replace them.",
        pad + "users: {",
    ]
    for handle, username, password in rows:
        additions.append(pad + "  %s: { username: '%s', password: '%s' }," % (handle, username, password))
    additions.append(pad + "},")
    print('  cucumber.js: the users registry (%s)' % ', '.join(r[0] for r in rows))
if additions:
    src = src[:world.end()] + '\n' + '\n'.join(additions) + src[world.end():]

# The address the suite opens when LAUNCH_URL is not set: the placeholder of the scaffold becomes the site's.
placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the site (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF

  # A first feature, when the project has none for the app yet.
  local feature="${WORKSPACE_SCRIPTS}/plugins/portainer-ce/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" \
      && echo "  tests/features/site.feature: a first feature for the sign-in, the accounts in their roles, a list and a volume" ;
  fi

  # The scenarios log in as the default accounts: make sure the app has them.
  if ( cd "${project_path}" && portainer_ce_is_project . ) ; then
    local here ; here="$(pwd)" ;
    if ( PROJECT_NAME="${site_name:-${PROJECT_NAME}}" ; cd "${project_path}" && portainer_ce_sign_in > /dev/null 2>&1 && rm -f "${PORTAINER_CE_TOKEN_FILE}" ) ; then
      echo "  the default accounts sign in (administrator; add the others with cmd-tools-portainer-ce-cli.sh ${PROJECT_NAME:-<name>} --add-users)" ;
    else
      echo "  the app did not take the administrator's sign-in: build it again, or check it with cmd-tools-portainer-ce-cli.sh ${PROJECT_NAME:-<name>}" ;
    fi
    cd "${here}" || true ;
  fi
}
function testing_configure_portainer-ce() { testing_configure_portainer_ce "$@" ; }
