#!/usr/bin/env bash
# Usage: create-provenance.sh OUTPUT
# Writes a SLSA v1 provenance predicate. All values come from the GitHub context
# of the platform workflow. No value comes from an application input.
set -euo pipefail
: "${WORKFLOW_REPOSITORY:?}" "${WORKFLOW_REF:?}" "${WORKFLOW_SHA:?}"

# env.NAME reads an environment variable. GitHub sets the GITHUB_* variables.
jq --null-input --arg finished "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '
  "\(env.GITHUB_SERVER_URL)/\(env.GITHUB_REPOSITORY)" as $source
  | "\(env.GITHUB_SERVER_URL)/\(env.WORKFLOW_REPOSITORY)" as $platform
  | {
    buildDefinition: {
      buildType: "\($platform)/build-types/release/v1",
      externalParameters: {source: {repository: $source, ref: env.GITHUB_REF}},
      internalParameters: {
        github: {event_name: env.GITHUB_EVENT_NAME, repository_id: env.GITHUB_REPOSITORY_ID}
      },
      resolvedDependencies: [
        {uri: "git+\($source)@\(env.GITHUB_REF)", digest: {gitCommit: env.GITHUB_SHA}},
        {uri: "git+\($platform)", digest: {gitCommit: env.WORKFLOW_SHA}}
      ]
    },
    runDetails: {
      builder: {id: "\(env.GITHUB_SERVER_URL)/\(env.WORKFLOW_REF)"},
      metadata: {
        invocationId: "\($source)/actions/runs/\(env.GITHUB_RUN_ID)/attempts/\(env.GITHUB_RUN_ATTEMPT)",
        finishedOn: $finished
      }
    }
  }' > "$1"
