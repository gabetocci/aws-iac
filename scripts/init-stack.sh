#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <stack-name>"
  echo ""
  echo "Creates:"
  echo "  <stack-name>.yml        - CloudFormation template skeleton"
  echo "  <stack-name>.deploy.yml - Deployment config file"
  echo ""
  echo "Then deploys a GitHub-sync pipeline for the stack."
  exit 1
fi

ARG="$1"
TEMPLATE_FILE="${ARG}.yml"
DEPLOY_FILE="${ARG}.deploy.yml"

# Create the CloudFormation template skeleton if it does not exist
if [ -f "$TEMPLATE_FILE" ]; then
  echo "Template already exists: $TEMPLATE_FILE"
else
  cat > "$TEMPLATE_FILE" <<EOF
---
Description: ${ARG} CloudFormation stack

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

echo "Deploying the GitHub-sync pipeline for this stack"

aws cloudformation deploy \
  --stack-name "github-pipeline-${ARG}" \
  --template-file github-pipeline.yml \
  --parameter-overrides \
    pPipelineName="aws-iac-pipeline-${ARG}" \
    pGitHubOrg=gabetocci \
    pRepositoryName=aws-iac \
    pBranchName=main \
    pTemplateFile="${ARG}" \
    pTargetStackName="${ARG}" \
    pConnectionArn="arn:aws:codeconnections:us-east-1:012679571339:connection/8a9929ae-5620-4940-917a-f58c02856258" \
  --capabilities CAPABILITY_IAM
