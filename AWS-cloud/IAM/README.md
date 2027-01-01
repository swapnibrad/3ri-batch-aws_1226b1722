# AWS IAM (Identity and Access Management) – Hands-on Guide for Interns

> **Goal:** Understand *who can do what* in AWS. Learn IAM Users, Groups, Policies, Roles, Temporary Credentials (STS), MFA, and Least Privilege through real organizational scenarios and 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Create IAM Users, Groups & Attach Least-Privilege Policies](#lab-1--create-iam-users-groups--attach-least-privilege-policies)
   - [Lab 2 – Write a Custom JSON Policy & Test with IAM Policy Simulator](#lab-2--write-a-custom-json-policy--test-with-iam-policy-simulator)
   - [Lab 3 – Create & Assume an IAM Role for EC2 / Lambda (No Hardcoded Keys!)](#lab-3--create--assume-an-iam-role-for-ec2--lambda-no-hardcoded-keys)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of an AWS account as a **high-security office building**:

| Real World | AWS IAM |
|------------|---------|
| Building master key (lock in a safe!) | **AWS Root User** |
| Employee permanent ID badge | **IAM User** |
| Department list (Interns, DevOps, QA) | **IAM Group** |
| Security clearance document ("May enter Floor 2, Read-Only") | **IAM Policy** (JSON) |
| Visitor/Contractor temporary badge that expires in 1 hour | **IAM Role + STS Temporary Credentials** |
| ID badge + phone OTP check at the door | **MFA (Multi-Factor Authentication)** |

```
                   [ AWS IAM ]
                        |
    +-------------------+-------------------+
    |                   |                   |
[ IAM User ]      [ IAM Group ]       [ IAM Role ]
(Human / CLI)    (Team of Users)    (EC2 / Lambda / Cross-Account)
    |                   |                   |
    +-------------------+-------------------+
                        |
            Attached [ IAM Policy ] (JSON)
          "Allow s3:GetObject on company-docs/*"
                        |
                        v
               [ AWS Resources ]
```

> **Say it simply:** *IAM answers two questions for every API call in AWS: **Who are you?** (Authentication) and **Are you allowed to do this?** (Authorization).*

---

## 2. Core Concepts

- **Root User:** Created when you open the AWS account. Has unrestricted access. **Never use it for daily work** — enable MFA on it and lock it away.
- **IAM Users:** Identities for people or legacy scripts needing long-term credentials (Console password or Access Keys).
- **IAM Groups:** Collections of IAM Users. Always assign permissions to **Groups**, not directly to individual users.
- **IAM Policies:** JSON documents defining permissions (`Effect`, `Action`, `Resource`, optional `Condition`).
  - **Evaluation logic:** Explicit `Deny` **always wins** → Explicit `Allow` → Default `Deny`.
  - **AWS Managed Policies** (maintained by AWS, e.g., `AmazonS3ReadOnlyAccess`) vs **Customer Managed Policies** (written by your team for least privilege).
- **IAM Roles:** An identity *without* permanent passwords/keys. Trusted entities (an EC2 instance, a Lambda function, or another AWS account) **assume** the role and receive short-lived temporary credentials from **AWS STS (Security Token Service)**.
- **IAM Identity Center (SSO):** Modern way for employees to log into multiple AWS accounts using corporate credentials (Okta, Entra ID, Google Workspace).

### Anatomy of an IAM Policy (JSON)

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowReadOnlyInternBucket",
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:ListBucket"
      ],
      "Resource": [
        "arn:aws:s3:::org-intern-docs",
        "arn:aws:s3:::org-intern-docs/*"
      ]
    }
  ]
}
```

---

## 3. Real-World Organization Use Cases & Examples

1. **Onboarding Interns Safely (Least Privilege via Groups)**
   - *Scenario:* 10 summer interns join the engineering team. They need to view logs and read S3 artifacts in `dev`, but must never delete production databases.
   - *Solution:* Create an `Interns` IAM Group with `ReadOnlyAccess` (or scoped dev permissions) + a permission boundary blocking `iam:*` and `rds:Delete*`. When an intern leaves, remove their user from the group or delete the user.
2. **Passwordless App Access (IAM Roles for EC2 / Lambda)**
   - *Scenario:* An order-processing app on EC2 needs to upload invoices to S3 and write records to DynamoDB.
   - *Solution:* Never store `AWS_ACCESS_KEY_ID` in `.env` files or GitHub! Attach an **IAM Role** to the EC2 instance profile granting only `s3:PutObject` on the invoice bucket and `dynamodb:PutItem` on the orders table.
3. **Cross-Account Deployment (CI/CD Pipeline)**
   - *Scenario:* Your DevOps CI/CD account needs to deploy infrastructure into `Staging` and `Production` AWS accounts.
   - *Solution:* Create a deploy Role in `Production` that trusts the CI/CD account with `sts:AssumeRole` and requires an External ID / MFA or specific branch OIDC claim.
4. **Enforcing Security Hygiene with Conditions**
   - *Scenario:* Compliance requires all engineers to use MFA before touching production S3 buckets.
   - *Solution:* Add a Condition `"Bool": {"aws:MultiFactorAuthPresent": "true"}` to the policy.

---

## 4. Prerequisites

- An AWS account with IAM admin permissions (for labs).
- **AWS CLI v2** installed or **AWS CloudShell** opened in the AWS Console (top bar `>_` icon — zero setup!).
- Verify your identity:

```bash
aws sts get-caller-identity
```

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Create IAM Users, Groups & Attach Least-Privilege Policies

**Objective:** Simulate onboarding a new intern (`intern-asha`) into an `Interns-Dev` group that can only read S3 buckets.

```bash
# 1) Create an IAM Group
aws iam create-group --group-name Interns-Dev

# 2) Attach AWS-managed S3 Read-Only policy to the group
aws iam attach-group-policy \
  --group-name Interns-Dev \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess

# 3) Create an IAM User for the intern
aws iam create-user --user-name intern-asha

# 4) (Optional) Create Console login password for the intern
aws iam create-login-profile \
  --user-name intern-asha \
  --password "InternTempPass!2025" \
  --password-reset-required

# 5) Add the intern to the group
aws iam add-user-to-group \
  --group-name Interns-Dev \
  --user-name intern-asha

# 6) Verify group membership and attached policies
aws iam get-group --group-name Interns-Dev
aws iam list-attached-group-policies --group-name Interns-Dev
```

**Console path:** *IAM → User groups → Create group → Users → Create user → Add to group*.

**Explain it:** Why didn't we attach `AmazonS3ReadOnlyAccess` directly to `intern-asha`? *(Attaching policies to Groups scales cleanly—when 20 interns join or switch teams, you manage one group instead of 20 individual user policies.)*

---

### Lab 2 – Write a Custom JSON Policy & Test with IAM Policy Simulator

**Objective:** AWS managed policies like `AmazonS3ReadOnlyAccess` allow reading *all* buckets. In an organization, interns should only read **one** specific bucket (`org-intern-training-*`) and never delete objects.

```bash
# 1) Create a custom least-privilege policy file
cat > intern-s3-policy.json <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ListOnlyTrainingBucket",
      "Effect": "Allow",
      "Action": "s3:ListBucket",
      "Resource": "arn:aws:s3:::org-intern-training-demo"
    },
    {
      "Sid": "ReadOnlyObjectsInTrainingBucket",
      "Effect": "Allow",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::org-intern-training-demo/*"
    },
    {
      "Sid": "ExplicitlyDenyDeletesEverywhere",
      "Effect": "Deny",
      "Action": "s3:DeleteObject",
      "Resource": "*"
    }
  ]
}
EOF

# 2) Create the Customer Managed Policy in AWS
POLICY_ARN=$(aws iam create-policy \
  --policy-name InternTrainingS3Policy \
  --policy-document file://intern-s3-policy.json \
  --query 'Policy.Arn' --output text)

echo "Created Policy: $POLICY_ARN"

# 3) Replace the broad policy on Interns-Dev with our scoped policy
aws iam detach-group-policy \
  --group-name Interns-Dev \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess

aws iam attach-group-policy \
  --group-name Interns-Dev \
  --policy-arn "$POLICY_ARN"

# 4) Simulate permissions using the IAM Policy Simulator CLI!
aws iam simulate-principal-policy \
  --policy-source-arn "arn:aws:iam::$(aws sts get-caller-identity --query Account --output text):user/intern-asha" \
  --action-names s3:GetObject s3:DeleteObject \
  --resource-arns "arn:aws:s3:::org-intern-training-demo/guide.pdf" \
  --query "EvaluationResults[].{Action:EvalActionName, Decision:EvalDecision}" \
  --output table
```

**Expected output:**
- `s3:GetObject` → `allowed`
- `s3:DeleteObject` → `explicitDeny`

**Explain it:** If another policy gave `intern-asha` `AdministratorAccess`, would `s3:DeleteObject` succeed? *(No! In AWS IAM, an explicit `Deny` ALWAYS overrides any `Allow`.)*

---

### Lab 3 – Create & Assume an IAM Role for Lambda/EC2 (No Hardcoded Keys!)

**Objective:** Create an IAM Role that a Lambda function (or EC2) can assume to read S3 without storing any access keys, and test assuming a role via STS.

```bash
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

# 1) Create a Trust Policy (WHO is allowed to assume this role)
#    Here we allow Lambda AND your own current IAM caller (for STS testing)
CALLER_ARN=$(aws sts get-caller-identity --query Arn --output text)

cat > trust-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "lambda.amazonaws.com",
        "AWS": "$ACCOUNT_ID"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF

# 2) Create the IAM Role
aws iam create-role \
  --role-name InternAppS3ReaderRole \
  --assume-role-policy-document file://trust-policy.json

# 3) Attach our scoped S3 policy from Lab 2 to the Role
aws iam attach-role-policy \
  --role-name InternAppS3ReaderRole \
  --policy-arn "$POLICY_ARN"

# 4) Assume the role from CLI using STS to inspect temporary credentials
aws sts assume-role \
  --role-arn "arn:aws:iam::${ACCOUNT_ID}:role/InternAppS3ReaderRole" \
  --role-session-name intern-test-session \
  --duration-seconds 900 \
  --query "Credentials.{AccessKeyId:AccessKeyId, Expiration:Expiration}" \
  --output table
```

**Explain it:** What happens to those temporary STS credentials after 15 minutes (900 seconds)? *(They expire automatically, limiting risk even if captured in memory or logs.)*

---

## 6. Cleanup

Always clean up lab resources after practice:

```bash
aws iam remove-user-from-group --group-name Interns-Dev --user-name intern-asha
aws iam delete-login-profile --user-name intern-asha
aws iam delete-user --user-name intern-asha

aws iam detach-group-policy --group-name Interns-Dev --policy-arn "$POLICY_ARN"
aws iam delete-group --group-name Interns-Dev

aws iam detach-role-policy --role-name InternAppS3ReaderRole --policy-arn "$POLICY_ARN"
aws iam delete-role --role-name InternAppS3ReaderRole

aws iam delete-policy --policy-arn "$POLICY_ARN"
rm -f intern-s3-policy.json trust-policy.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** AWS IAM itself is **100% Free** (users, groups, roles, policies, STS tokens cost $0).
- **Common Mistakes:**
  1. Using the Root user for everyday work or creating Root access keys.
  2. Committing IAM Access Keys (`AKIA...`) into GitHub repositories.
  3. Granting `*` (`AdministratorAccess`) in dev and forgetting to scope down before prod.
  4. Confusing a **Trust Policy** (*who can assume the role*) with a **Permissions Policy** (*what the role can do*).

---

## 8. Quick Quiz

1. Is AWS IAM global or regional? *(Global)*
2. What is the difference between an IAM User and an IAM Role? *(User = permanent identity/credentials for a person or external app; Role = assumed dynamically for temporary STS credentials, ideal for EC2/Lambda/cross-account.)*
3. In policy evaluation, what wins: `Allow` or `Explicit Deny`? *(Explicit Deny always wins.)*
4. Which two policies make up an IAM Role? *(Trust Policy + Permissions Policy.)*
