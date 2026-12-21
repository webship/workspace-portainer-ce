#!/usr/bin/env bash

# Installed by the Portainer CE plugin (plugins.sh --install portainer-ce); __WORKSPACE__ is the workspace it was
# installed into.
#
# The tools of a Portainer CE app of this workspace, in its containers: what the app is, the docker CLI on the
# project's own engine, a restart, the app's log, what the app and its engine hold, and the default accounts.

# Bootstrap.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

distribution_name="portainer-ce";

ARGPARSE_DESCRIPTION="The tools of a Portainer CE app of __WORKSPACE__: status, docker on its own engine, a restart, the log, the default accounts"
source ${WORKSPACE_SCRIPTS}/plugins/portainer-ce/args/arg-portainer-ce-cli.sh || exit 1 ;

shift $#;

portainer_ce_cli_tool ;
