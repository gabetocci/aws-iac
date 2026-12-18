aws cloudformation deploy \
     --template-file github-pipeline.yml \
     --stack-name github-pipeline \
     --parameter-overrides \
       pGitHubOrg=gabetocci \
       pRepositoryName=aws-iac \
       pBranchName=main \
       pTargetStackName="$0" \
     --capabilities CAPABILITY_NAMED_IAM