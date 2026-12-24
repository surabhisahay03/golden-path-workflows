#!/usr/bin/env bash
# Usage: create-provenance.sh OUTPUT
# Writes a SLSA v1 provenance predicate. All values come from the GitHub context
# of the platform workflow. No value comes from an application input.
set -euo pipefail
: "${WORKFLOW_REPOSITORY:?}" "${WORKFLOW_REF:?}" "${WORKFLOW_SHA:?}"
run="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID/attempts/$GITHUB_RUN_ATTEMPT"
jq -n --arg server "$GITHUB_SERVER_URL" --arg repository "$GITHUB_REPOSITORY" --arg ref "$GITHUB_REF" \
  --arg sha "$GITHUB_SHA" --arg repository_id "$GITHUB_REPOSITORY_ID" --arg event "$GITHUB_EVENT_NAME" \
  --arg platform "$WORKFLOW_REPOSITORY" --arg platform_ref "$WORKFLOW_REF" --arg platform_sha "$WORKFLOW_SHA" \
  --arg run "$run" --arg finished "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '{
  buildDefinition: {
    buildType: "\($server)/\($platform)/build-types/release/v1",
    externalParameters: {source: {repository: "\($server)/\($repository)", ref: $ref}},
    internalParameters: {github: {event_name: $event, repository_id: $repository_id}},
    resolvedDependencies: [
      {uri: "git+\($server)/\($repository)@\($ref)", digest: {gitCommit: $sha}},
      {uri: "git+\($server)/\($platform)", digest: {gitCommit: $platform_sha}}
    ]
  },
  runDetails: {
    builder: {id: "\($server)/\($platform_ref)"},
    metadata: {invocationId: $run, finishedOn: $finished}
  }
}' > "$1"
