#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <stack-name>"
  echo ""
  echo "Accepts stack name with or without .yml/.yaml extension."
  echo "Creates:"
  echo "  <stack-name>.yml or <stack-name>.yaml  - CloudFormation template skeleton"
  echo "  <stack-name>-deploy.yaml              - Deployment config file"
  echo ""
  echo "Then deploys a GitHub-sync pipeline for the stack."
  exit 1
fi

ARG="$1"
BASE_NAME="${ARG%.yml}"
BASE_NAME="${BASE_NAME%.yaml}"
BASE_NAME="${BASE_NAME%.YML}"
BASE_NAME="${BASE_NAME%.YAML}"

# Verify AWS credentials before creating any files.
if ! aws sts get-caller-identity >/dev/null 2>&1; then
  echo "Error: AWS credentials not found or invalid. Please authenticate first (e.g. aws sso login, export AWS_PROFILE, etc.)." >&2
  exit 1
fi

# Prefer .yaml if it exists, otherwise fall back to .yml, defaulting to .yml for new stacks.
if [ -f "${BASE_NAME}.yaml" ]; then
  TEMPLATE_FILE="${BASE_NAME}.yaml"
elif [ -f "${BASE_NAME}.yml" ]; then
  TEMPLATE_FILE="${BASE_NAME}.yml"
else
  TEMPLATE_FILE="${BASE_NAME}.yml"
fi

DEPLOY_FILE="${BASE_NAME}-deploy.yaml"

echo "Using template file: $TEMPLATE_FILE"
echo "Using deploy file:   $DEPLOY_FILE"

echo "Create the CloudFormation template skeleton if it does not exist"

if [ -f "$TEMPLATE_FILE" ]; then
  echo "Template already exists: $TEMPLATE_FILE"
else
  cat > "$TEMPLATE_FILE" <<EOF
---
Description: ${BASE_NAME} CloudFormation stack

###############################################################################
Parameters:
###############################################################################

###############################################################################
Resources:
###############################################################################

EOF
  echo "Created template: $TEMPLATE_FILE"
fi

cat > "$DEPLOY_FILE" <<EOF
template-file-path: ${TEMPLATE_FILE}
parameters: {}
tags: {}
EOF

echo "Created deploy config: $DEPLOY_FILE"

aws cloudformation deploy \
  --stack-name "${BASE_NAME}" \
  --template-file "${TEMPLATE_FILE}" \
  --parameter-overrides \
    pPipelineName="aws-iac-pipeline-${BASE_NAME}" \
    pGitHubOrg=gabetocci \
    pRepositoryName=aws-iac \
    pBranchName=main \
    pTemplateFile="${TEMPLATE_FILE}" \
    pTargetStackName="${BASE_NAME}" \
    pConnectionArn="arn:aws:codeconnections:us-east-1:012679571339:connection/8a9929ae-5620-4940-917a-f58c02856258" \
  --capabilities CAPABILITY_NAMED_IAM

echo "Stack created with GitHub-sync pipeline"
