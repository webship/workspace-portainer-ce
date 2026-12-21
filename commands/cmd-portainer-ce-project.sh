#!/usr/bin/env bash

# workspace-name: Portainer CE (a container-management app, with its own Docker engine)

# Installed by the Portainer CE plugin (plugins.sh --install portainer-ce); __WORKSPACE__ is the workspace it was
# installed into.
#
# Build a container-management app in containers: Portainer CE from its official image at https://<name>.ddev.site,
# managing a Docker engine of the project's own (Docker in Docker; the host's Docker socket is never mounted), each
# container capped at 1 GB. The first administrator is made at once. With --install the test content of the step
# pack in that engine; with --add-users its default accounts administrator and user (and the team of user).

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="portainer-ce";
distribution_title="Portainer CE";
distribution_webroot="public";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} app in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/portainer-ce/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/portainer-ce/args/arg-portainer-ce.sh || exit 1 ;

shift $#;

portainer_ce_build ;
