# AWS CLI (Command Line Interface) – Hands-on Guide for Interns

> **Goal:** Work fast and script reliably with AWS CLI v2! Learn Profiles (`--profile`), JMESPath `--query` filtering, `--output` formats, Dry-Run safety checks, Paginators, and AWS CloudShell through 3 practical labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Configure Named Profiles, Identity Checks & Output Formats](#lab-1--configure-named-profiles-identity-checks--output-formats)
   - [Lab 2 – Master `--query` (JMESPath) & `--filter` for Clean Inventory Reports](#lab-2--master---query-jmespath--filter-for-clean-inventory-reports)
   - [Lab 3 – Use `--dry-run`, Environment Overrides & `aws s3 sync` Automation](#lab-3--use---dry-run-environment-overrides--aws-s3-sync-automation)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of AWS CLI vs the AWS Web Console like **driving a stick-shift rally car vs clicking through a 10-screen wizard**:

| AWS Web Console | AWS CLI v2 |
|-----------------|------------|
| Click 15 buttons to tag 50 buckets | **1 loop command** finishes in 3 seconds |
| Easy to forget exact steps next week | **Repeatable shell scripts** stored in Git |
| Hard to export clean tables to teammates | **`--query` + `--output table/json/text`** |
| Risk of clicking "Launch" by mistake | **`--dry-run`** tests permissions without executing! |

> **Say it simply:** *AWS CLI lets you control every AWS service directly from your terminal—making repetitive ops tasks scriptable, auditable, and 10x faster.*

---

## 2. Core Concepts

- **Command Structure:** `aws <service> <operation> [--parameters]`
  - Example: `aws ec2 describe-instances --region us-east-1`
- **Configuration Files (`~/.aws/`):**
  - `~/.aws/config`: Region, output format, SSO settings, named profiles (`[profile prod]`).
  - `~/.aws/credentials`: Access keys (prefer **IAM Identity Center / `aws sso login`** over static long-lived keys!).
- **Credential Precedence (Highest → Lowest):**
  1. CLI command flags (`--region`, `--profile`)
  2. Environment variables (`AWS_ACCESS_KEY_ID`, `AWS_PROFILE`, `AWS_DEFAULT_REGION`)
  3. `~/.aws/credentials` & `~/.aws/config`
  4. EC2/ECS Instance Metadata Role (when running on AWS compute!)
- **Output Formats (`--output`):**
  - `json` (default, great with `jq`), `table` (human-readable reports), `text` (tab-separated, ideal for bash loops!), `yaml`.
- **Server-Side `--filter` vs Client-Side `--query`:**
  - `--filter` tells AWS servers to return only matching items (faster over network).
  - `--query` uses **JMESPath** locally to pick/rename only the exact columns you want.
- **AWS CloudShell:** Browser-based bash shell inside the AWS Console with AWS CLI v2, Python, Git, and 1 GB persistent `$HOME` pre-installed!

---

## 3. Real-World Organization Use Cases & Examples

1. **Daily Dev/Prod Context Switching (`--profile` / `AWS_PROFILE`)**
   - *Scenario:* Engineers manage both `dev` and `prod` AWS accounts and need to ensure commands never hit `prod` by accident.
   - *Solution:* Configure `aws sso login --profile dev` and `prod` (never store raw prod keys on laptops!) and check `aws sts get-caller-identity` before running destructive commands.
2. **FinOps Audits & Resource Inventory**
   - *Scenario:* Manager asks for a CSV/table of all running EC2 instances, their `Name` tags, private IPs, and launch times across regions.
   - *Solution:* One `aws ec2 describe-instances --query ... --output table` one-liner produces it instantly.
3. **Zero-Downtime Static Asset Sync (`aws s3 sync`)**
   - *Scenario:* CI/CD runner needs to upload only modified build files to S3 and purge deleted ones.
   - *Solution:* `aws s3 sync ./dist s3://my-bucket --delete`.

---

## 4. Prerequisites

- AWS CLI v2 (`aws --version`) or AWS CloudShell.

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Configure Named Profiles, Identity Checks & Output Formats

**Objective:** Inspect your current AWS identity, configure a named non-default CLI profile, and compare `json`, `table`, `yaml`, and `text` outputs.

```bash
# 1) Check AWS CLI version (ensure v2) and active caller identity
aws --version
aws sts get-caller-identity

# 2) Configure a sample named profile region/output (without overwriting default!)
aws configure set region eu-west-1 --profile intern-eu
aws configure set output table --profile intern-eu

# 3) Inspect ~/.aws/config to see how named profiles are stored
cat ~/.aws/config

# 4) Compare output formats on EC2 Availability Zones
aws ec2 describe-availability-zones --output json  | head -n 15
aws ec2 describe-availability-zones --output table
aws ec2 describe-availability-zones --query "AvailabilityZones[].ZoneName" --output text
```

**Explain it:** Why is `--output text` preferred when piping AWS CLI output into `for x in $(aws ...)` bash loops? *(Because `text` strips JSON brackets/quotes and outputs plain whitespace-separated values!)*

---

### Lab 2 – Master `--query` (JMESPath) & `--filter` for Clean Inventory Reports

**Objective:** Query AWS Regions, VPCs, and Subnets cleanly using JMESPath projections, renaming columns and filtering results.

```bash
# 1) List all enabled AWS Regions sorted alphabetically
aws ec2 describe-regions \
  --query "sort_by(Regions, &RegionName)[].{Region:RegionName, Endpoint:Endpoint}" \
  --output table

# 2) Filter ONLY Default VPCs server-side (--filters), then project fields client-side (--query)
aws ec2 describe-vpcs \
  --filters "Name=isDefault,Values=true" \
  --query "Vpcs[].{VPC_ID:VpcId, CIDR:CidrBlock, State:State}" \
  --output table

# 3) List Subnets sorted by Available IPs with custom column headers
aws ec2 describe-subnets \
  --query "sort_by(Subnets, &AvailableIpAddressCount)[].{Subnet:SubnetId, AZ:AvailabilityZone, CIDR:CidrBlock, FreeIPs:AvailableIpAddressCount}" \
  --output table
```

---

### Lab 3 – Use `--dry-run`, Help Discovery & `aws s3 sync` Automation

**Objective:** Test permissions safely with `--dry-run` before launching anything, look up built-in CLI examples with `help`, and synchronize a local folder to S3 incrementally.

```bash
# 1) Built-in offline documentation (works even without internet!)
aws s3 sync help | head -n 30

# 2) Test if your IAM user has permission to run EC2 instances WITHOUT actually creating one!
AMI_ID=$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text)
aws ec2 run-instances --image-id "$AMI_ID" --instance-type t3.micro --dry-run
# Expected: "An error occurred (DryRunOperation) when calling the RunInstances operation: Request would have succeeded, but DryRun flag is set."

# 3) Incremental sync with S3
REGION=${AWS_DEFAULT_REGION:-us-east-1}
SYNC_BUCKET="org-cli-sync-$RANDOM$RANDOM"
if [ "$REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$SYNC_BUCKET"
else
  aws s3api create-bucket --bucket "$SYNC_BUCKET" --create-bucket-configuration LocationConstraint="$REGION"
fi

mkdir -p ./cli-demo && echo "file A v1" > cli-demo/a.txt && echo "file B" > cli-demo/b.txt
aws s3 sync ./cli-demo "s3://$SYNC_BUCKET/assets/"

# Modify only a.txt and run sync again -> notice only a.txt uploads!
echo "file A v2" > cli-demo/a.txt
aws s3 sync ./cli-demo "s3://$SYNC_BUCKET/assets/"
```

---

## 6. Cleanup

```bash
aws s3 rb "s3://$SYNC_BUCKET" --force
rm -rf ./cli-demo
```

---

## 7. Cost & Common Mistakes

- **Cost:** AWS CLI and AWS CloudShell are **100% Free**!
- **Common Mistakes:**
  1. Running commands against the wrong region or account — always run `aws sts get-caller-identity` and check `$AWS_REGION` first!
  2. Storing long-term static IAM Access Keys in `~/.aws/credentials` on developer laptops instead of using `aws sso login` (IAM Identity Center).
  3. Using `aws s3 sync ... --delete` without testing `--dryrun` first (can accidentally wipe remote bucket files!).

---

## 8. Quick Quiz

1. Which command reveals which AWS Account and IAM User/Role your CLI is currently using? *(`aws sts get-caller-identity`.)*
2. What is the difference between `--filters` and `--query`? *(`--filters` runs server-side on AWS to reduce returned data; `--query` uses JMESPath client-side to format/select fields.)*
3. How can you verify if you have IAM permissions to launch an EC2 instance without actually launching it? *(Pass the `--dry-run` flag.)*
