#!/usr/bin/env bash
set -euo pipefail

AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-us-east-1}"
STACKS_JSON=$(aws cloudformation list-stacks \
  --stack-status-filter CREATE_IN_PROGRESS CREATE_FAILED CREATE_COMPLETE ROLLBACK_IN_PROGRESS ROLLBACK_FAILED ROLLBACK_COMPLETE DELETE_IN_PROGRESS DELETE_FAILED UPDATE_IN_PROGRESS UPDATE_COMPLETE_CLEANUP_IN_PROGRESS UPDATE_COMPLETE UPDATE_FAILED UPDATE_ROLLBACK_IN_PROGRESS UPDATE_ROLLBACK_FAILED UPDATE_ROLLBACK_COMPLETE_CLEANUP_IN_PROGRESS UPDATE_ROLLBACK_COMPLETE REVIEW_IN_PROGRESS IMPORT_IN_PROGRESS IMPORT_COMPLETE IMPORT_ROLLBACK_IN_PROGRESS IMPORT_ROLLBACK_FAILED IMPORT_ROLLBACK_COMPLETE \
  --query 'StackSummaries[*].StackName' --output json)

STACKS=$(echo "$STACKS_JSON" | jq -r '.[]')

if [ -z "$STACKS" ]; then
  echo "No active stacks found."
  exit 0
fi

for stack in $STACKS; do
  echo "Fetching template for: $stack"
  aws cloudformation get-template \
    --stack-name "$stack" \
    --query 'TemplateBody' \
    --output yaml > "${stack}.yml"
done

echo "Done. Files created:"
ls -la *.yml
