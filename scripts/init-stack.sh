#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
  echo "Usage: $0 <stack-name> [pipeline-template]"
  echo ""
  echo "Accepts target stack name with or without .yml/.yaml extension."
  echo "Creates:"
  echo "  <stack-name>-deploy.yaml  - Deployment config file for tooling"
  echo ""
  echo "Then deploys the CodePipeline stack that watches GitHub and deploys"
  echo "the target CloudFormation stack. The target stack itself is created/"
  echo "updated by the pipeline, not by this script."
  echo ""
  echo "Environment variables:"
  echo "  CONNECTION_ARN  - AWS CodeConnections GitHub connection ARN"
  echo "                    (defaults to the ARN in github-pipeline.yml)"
  exit 1
fi

ARG="$1"
BASE_NAME="${ARG%.yml}"
BASE_NAME="${BASE_NAME%.yaml}"
BASE_NAME="${BASE_NAME%.YML}"
BASE_NAME="${BASE_NAME%.YAML}"

PIPELINE_TEMPLATE="${2:-github-pipeline.yml}"
PIPELINE_STACK_NAME="${BASE_NAME}-pipeline"
PIPELINE_NAME="${BASE_NAME}"

# Optional override for the CodeConnections ARN. If not set, the script tries
# to read the default from the pipeline template so that changes to the
# template's default value are still applied by CloudFormation.
CONNECTION_ARN="${CONNECTION_ARN:-}"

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

echo "Using target template file: $TEMPLATE_FILE"
echo "Using pipeline template:    $PIPELINE_TEMPLATE"
echo "Using deploy file:          $DEPLOY_FILE"
echo "Pipeline stack name:        $PIPELINE_STACK_NAME"
echo "Pipeline name:              $PIPELINE_NAME"
echo "Target stack name:          $BASE_NAME"

if [ ! -f "$PIPELINE_TEMPLATE" ]; then
  echo "Error: Pipeline template not found: $PIPELINE_TEMPLATE" >&2
  exit 1
fi

# Create the target CloudFormation template skeleton if it does not exist.
if [ -f "$TEMPLATE_FILE" ]; then
  echo "Target template already exists: $TEMPLATE_FILE"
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
  echo "Created target template: $TEMPLATE_FILE"
fi

# Create the deploy config file used by AWS tooling.
cat > "$DEPLOY_FILE" <<EOF
template-file-path: ${TEMPLATE_FILE}
parameters: {}
tags: {}
EOF

echo "Created deploy config: $DEPLOY_FILE"

# Deploy the CodePipeline stack that will manage the target stack from Git.
if [ -z "$CONNECTION_ARN" ]; then
  # Extract the template's default pConnectionArn so CloudFormation sees a
  # parameter change when the default is updated. Try grep first, then a
  # simple YAML parse if PyYAML is available.
  CONNECTION_ARN=$(awk '/^  pConnectionArn:/{found=1} found && /Default:/{print $2; exit}' "$PIPELINE_TEMPLATE" 2>/dev/null || true)

  if [ -z "$CONNECTION_ARN" ] && command -v python3 >/dev/null 2>&1; then
    CONNECTION_ARN=$(python3 -c "
import sys
try:
    import yaml
except ImportError:
    sys.exit(0)
with open('${PIPELINE_TEMPLATE}') as f:
    data = yaml.safe_load(f)
print(data.get('Parameters', {}).get('pConnectionArn', {}).get('Default', ''))
" 2>/dev/null || true)
  fi

  if [ -z "$CONNECTION_ARN" ] || [ "$CONNECTION_ARN" = "arn:aws:codeconnections:REGION:ACCOUNT:connection/REPLACE-ME" ]; then
    echo "Error: Could not determine a valid CodeConnections ARN." >&2
    echo "Either set CONNECTION_ARN or update the Default value of pConnectionArn in ${PIPELINE_TEMPLATE}." >&2
    exit 1
  fi
fi

CONNECTION_PARAM="pConnectionArn=${CONNECTION_ARN}"

aws cloudformation deploy \
  --stack-name "${PIPELINE_STACK_NAME}" \
  --template-file "${PIPELINE_TEMPLATE}" \
  --parameter-overrides \
    pPipelineName="${PIPELINE_NAME}" \
    pGitHubOrg=gabetocci \
    pRepositoryName=aws-iac \
    pBranchName=main \
    pTargetStackName="${BASE_NAME}" \
    ${CONNECTION_PARAM} \
  --capabilities CAPABILITY_NAMED_IAM

echo "Pipeline stack '${PIPELINE_STACK_NAME}' created/updated."
echo "The target stack '${BASE_NAME}' will be deployed by the pipeline on its first run."
echo ""
echo "Note: In the CloudFormation console, the target stack may show"
echo "'Git sync is not configured' because it is managed by CodePipeline,"
echo "not by CloudFormation's managed Git sync feature."
