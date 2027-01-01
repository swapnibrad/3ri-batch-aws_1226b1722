# AWS CloudFormation – Hands-on Guide for Interns

> **Goal:** Master Infrastructure as Code (IaC) on AWS. Learn YAML/JSON Templates, Stacks, Parameters, Outputs, Drift Detection, and Change Sets through real organizational use cases and 2 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (2 Practices)](#5-hands-on-labs-2-practices)
   - [Lab 1 – Deploy a Parameterized S3 + SQS Stack from a YAML Template](#lab-1--deploy-a-parameterized-s3--sqs-stack-from-a-yaml-template)
   - [Lab 2 – Preview Updates with a Change Set & Detect Manual Drift](#lab-2--preview-updates-with-a-change-set--detect-manual-drift)
6. [Cleanup (One-Command Stack Delete)](#6-cleanup-one-command-stack-delete)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of AWS CloudFormation like **an architect's blueprint vs building a house by hand**:

| Clicking in AWS Console ("ClickOps") | AWS CloudFormation (IaC) |
|--------------------------------------|--------------------------|
| Manually building Dev, then trying to remember all 40 clicks for Prod | **One YAML template** deploys identical Dev, Staging & Prod |
| Hard to know who changed a firewall rule last month | Blueprint lives in **Git** with PR code reviews |
| Forgetting to delete 3 hidden resources during cleanup | **Delete the Stack** → CloudFormation deletes every resource cleanly |

```
  [ template.yaml (Git) ]
            |
     create / update-stack
            v
  [ CloudFormation Stack ] ===> Provisions in exact dependency order:
                                  1. IAM Role
                                  2. S3 Bucket
                                  3. Lambda / SQS
```

> **Say it simply:** *CloudFormation lets you write your AWS infrastructure as YAML/JSON code, then automatically creates, updates, and safely tears down the entire environment as a single **Stack**.*

---

## 2. Core Concepts

- **Template Sections:**
  - `AWSTemplateFormatVersion`: `'2010-09-09'`
  - `Parameters`: Input variables (`EnvName`, `RetentionDays`) so one template works for Dev & Prod.
  - `Resources` *(Required)*: The AWS resources to create (`AWS::S3::Bucket`, `AWS::SQS::Queue`, etc.).
  - `Outputs`: Values returned after deployment (e.g., Bucket Name, Queue URL), optionally exported across stacks.
- **Intrinsic Functions:** `!Ref` (get resource ID or parameter), `!GetAtt` (get attribute like ARN), `!Sub` (string interpolation like `${Env}-bucket`).
- **Change Sets:** Preview *exactly* what CloudFormation will **Add, Modify, or Replace (destroy & recreate!)** before applying an update!
- **Drift Detection:** Checks whether someone secretly edited a resource manually in the Console outside CloudFormation.
- **AWS CDK (Cloud Development Kit):** Lets developers write Python/TypeScript/Java classes that compile down into CloudFormation templates!

---

## 3. Real-World Organization Use Cases & Examples

1. **Repeatable Dev / Staging / Production Environments**
   - *Scenario:* Spinning up an isolated test environment for every new microservice feature branch.
   - *Solution:* Parameterize `EnvironmentName` in CloudFormation and deploy identical VPC + S3 + SQS + Lambda stacks in minutes, then delete the entire stack when PR merges.
2. **Safe Production Updates via Change Sets**
   - *Scenario:* Updating an RDS or S3 property in prod could accidentally force resource replacement (data loss!).
   - *Solution:* CI/CD creates a **Change Set** first (`Replacement: True/False`) and pauses for tech-lead approval before executing.
3. **Multi-Account Governance (StackSets)**
   - *Scenario:* Security needs the exact same GuardDuty/CloudTrail IAM baseline deployed across 50 AWS accounts.
   - *Solution:* Deploy one template globally using **CloudFormation StackSets**.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.

---

## 5. Hands-on Labs (2 Practices)

### Lab 1 – Deploy a Parameterized S3 + SQS Stack from a YAML Template

**Objective:** Author a CloudFormation YAML template using `Parameters`, `Resources`, `!Sub`, `!GetAtt`, and `Outputs`, validate it, and deploy a Stack.

```bash
# 1) Create template.yaml
cat > intern-stack.yaml <<'EOF'
AWSTemplateFormatVersion: '2010-09-09'
Description: Intern Lab - Parameterized S3 Bucket and SQS Queue

Parameters:
  EnvName:
    Type: String
    Default: dev
    AllowedValues: [dev, staging, prod]
    Description: Target environment name

Resources:
  AppDataBucket:
    Type: AWS::S3::Bucket
    Properties:
      BucketName: !Sub "intern-cfn-${EnvName}-${AWS::AccountId}-${AWS::Region}"
      VersioningConfiguration:
        Status: Enabled
      PublicAccessBlockConfiguration:
        BlockPublicAcls: true
        BlockPublicPolicy: true
        IgnorePublicAcls: true
        RestrictPublicBuckets: true

  AppJobsQueue:
    Type: AWS::SQS::Queue
    Properties:
      QueueName: !Sub "intern-cfn-${EnvName}-jobs"
      MessageRetentionPeriod: 345600 # 4 days

Outputs:
  BucketName:
    Description: Created S3 Bucket
    Value: !Ref AppDataBucket
  QueueUrl:
    Description: Created SQS Queue URL
    Value: !Ref AppJobsQueue
  QueueArn:
    Description: Created SQS Queue ARN
    Value: !GetAtt AppJobsQueue.Arn
EOF

# 2) Validate syntax before deploying
aws cloudformation validate-template --template-body file://intern-stack.yaml

# 3) Deploy the Stack
STACK="intern-cfn-demo"
aws cloudformation deploy \
  --template-file intern-stack.yaml \
  --stack-name "$STACK" \
  --parameter-overrides EnvName=dev

# 4) View Stack Outputs
aws cloudformation describe-stacks --stack-name "$STACK" \
  --query "Stacks[0].Outputs" --output table
```

---

### Lab 2 – Preview Updates with a Change Set & Detect Manual Drift

**Objective:** Update `MessageRetentionPeriod` via a **Change Set** preview, then manually tamper with the SQS Queue in CLI ("ClickOps") and catch the unauthorized change using **Drift Detection**!

```bash
# 1) Modify template retention period from 345600 (4 days) to 604800 (7 days)
sed 's/345600/604800/' intern-stack.yaml > intern-stack-v2.yaml

# 2) Create a Change Set (preview ONLY — does not touch live resources yet!)
aws cloudformation create-change-set \
  --stack-name "$STACK" \
  --change-set-name "increase-retention" \
  --template-body file://intern-stack-v2.yaml \
  --parameters ParameterKey=EnvName,ParameterValue=dev

aws cloudformation wait change-set-create-complete \
  --stack-name "$STACK" --change-set-name "increase-retention"

aws cloudformation describe-change-set \
  --stack-name "$STACK" --change-set-name "increase-retention" \
  --query "Changes[].ResourceChange.{Resource:LogicalResourceId, Action:Action, Replacement:Replacement}" \
  --output table

# 3) Execute the Change Set (safe: Replacement=False!)
aws cloudformation execute-change-set \
  --stack-name "$STACK" --change-set-name "increase-retention"

aws cloudformation wait stack-update-complete --stack-name "$STACK"

# 4) Simulate manual "ClickOps" tampering on the SQS queue
Q_URL=$(aws cloudformation describe-stacks --stack-name "$STACK" \
  --query "Stacks[0].Outputs[?OutputKey=='QueueUrl'].OutputValue" --output text)
aws sqs set-queue-attributes --queue-url "$Q_URL" --attributes MessageRetentionPeriod=120

# 5) Run Drift Detection to catch the unauthorized change!
DRIFT_ID=$(aws cloudformation detect-stack-drift --stack-name "$STACK" --query StackDriftDetectionId --output text)
sleep 8
aws cloudformation describe-stack-resource-drifts --stack-name "$STACK" \
  --query "StackResourceDrifts[].{Resource:LogicalResourceId, Status:StackResourceDriftStatus, Diff:PropertyDifferences}" \
  --output json
```

**Explain it:** Why did `AppJobsQueue` show `MODIFIED` in Drift Detection? *(Because its live `MessageRetentionPeriod` is now `120`, while the CloudFormation template says `604800`!)*

---

## 6. Cleanup (One-Command Stack Delete)

```bash
aws cloudformation delete-stack --stack-name "$STACK"
aws cloudformation wait stack-delete-complete --stack-name "$STACK"
rm -f intern-stack.yaml intern-stack-v2.yaml
```

*(Note: Because the S3 bucket in Lab 1 stayed empty, `delete-stack` cleans up both the S3 bucket and SQS queue automatically!)*

---

## 7. Cost & Common Mistakes

- **Cost:** AWS CloudFormation itself is **100% Free**! You only pay for the underlying AWS resources it creates.
- **Common Mistakes:**
  1. Editing CloudFormation-managed resources manually in the AWS Console (creates **Drift** and breaks future stack updates).
  2. Deleting a stack that owns a **non-empty S3 bucket** (fails unless emptied first, or protected with `DeletionPolicy: Retain`).
  3. Hardcoding region-specific AMI IDs inside templates instead of using SSM Parameter types or `Mappings`.

---

## 8. Quick Quiz

1. How much does AWS CloudFormation charge per stack? *($0 / Free — you pay only for the AWS resources created.)*
2. How can you verify whether an update will destroy and recreate a database before applying it? *(Create and inspect a CloudFormation **Change Set** for `Replacement: True`.)*
3. How do you find out if someone manually modified a stack resource in the Console? *(Run **Drift Detection**.)*
