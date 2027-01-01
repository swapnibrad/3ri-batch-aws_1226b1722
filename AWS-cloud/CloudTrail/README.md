# AWS CloudTrail – Hands-on Guide for Interns

> **Goal:** Understand governance, auditing, and security forensics in AWS. Learn Management vs Data Events, CloudTrail Event History, Trails to S3, and CloudTrail Insights through real organizational scenarios and 2 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (2 Practices)](#5-hands-on-labs-2-practices)
   - [Lab 1 – Investigate Recent Account Activity Using `lookup-events` (Event History)](#lab-1--investigate-recent-account-activity-using-lookup-events-event-history)
   - [Lab 2 – Create an Audited CloudTrail Trail Delivering Encrypted Logs to S3](#lab-2--create-an-audited-cloudtrail-trail-delivering-encrypted-logs-to-s3)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of AWS CloudTrail as the **24/7 security camera & keycard access log for your AWS account**:

| Real World | AWS CloudTrail |
|------------|----------------|
| Badge reader recording *who* unlocked *which door* at *what time* | **CloudTrail Event** (`Who`, `When`, `Source IP`, `API Action`) |
| 90-day local DVR loop included free | **CloudTrail Event History** (Last 90 days of Management Events) |
| Archiving footage to an immutable off-site vault for 7 years | **CloudTrail Trail → S3 Bucket** (with Log File Validation!) |
| Recording every single photocopy made inside the room | **Data Events** (S3 `GetObject` / Lambda `Invoke`) |

```
  [ Console Click / AWS CLI / Terraform / SDK ]
                        |
                        v
            [ AWS API Call Logged ]
            - User: intern-asha
            - Action: DeleteBucket / RunInstances
            - SourceIP: 203.0.113.10
                        |
       +----------------+----------------+
       v                                 v
[ Event History (90d Free) ]    [ CloudTrail Trail -> S3 + CloudWatch Logs ]
```

> **Say it simply:** *CloudTrail records **who did what, when, and from where** across your AWS account—essential for security forensics and compliance audits.*

---

## 2. Core Concepts

- **Event Types:**
  - **Management Events (Control Plane):** Creating/deleting VPCs, EC2 instances, IAM users, S3 buckets. **Free for 90 days** in Event History, and **one copy of Management Events is FREE** in a Trail!
  - **Data Events (Data Plane):** High-volume object/function access (`s3:GetObject`, `s3:PutObject`, `lambda:InvokeFunction`, `dynamodb:PutItem`). **Off by default** (paid per 100k events).
  - **Insights Events:** Automatically detects unusual API spikes (e.g., sudden burst of `TerminateInstances` or `AccessDenied` errors).
- **CloudTrail vs CloudWatch (Crucial Interview Question!):**
  - **CloudTrail** = *Who called which AWS API?* (Security auditing & compliance).
  - **CloudWatch** = *How is my app/server performing?* (Metrics like CPU/latency & application logs).
- **Log File Integrity Validation:** CloudTrail signs every delivered S3 log file with SHA-256 hashes so auditors can mathematically prove nobody tampered with the logs!
- **Organization Trail:** Enabled at the AWS Organizations management account to automatically audit **every** member account in the company.

---

## 3. Real-World Organization Use Cases & Examples

1. **Incident Forensics ("Who deleted the staging database?")**
   - *Scenario:* At 10:00 AM, the staging RDS database is gone. Nobody admits clicking delete.
   - *Solution:* Run `aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=DeleteDBInstance` to see the exact IAM user/role, timestamp, and IP address!
2. **Real-Time Root User Login Alerts**
   - *Scenario:* Security policy forbids daily Root User usage.
   - *Solution:* Stream CloudTrail Management Events to a CloudWatch Log Group → Metric Filter for `userIdentity.type = "Root"` → CloudWatch Alarm → SNS email to Security within 2 minutes!
3. **Compliance Retention (SOC 2 / ISO 27001 / PCI-DSS)**
   - *Scenario:* Auditors require 1–7 years of immutable API logs across all AWS Regions.
   - *Solution:* Create a **Multi-Region Trail** with **Log File Validation** delivering to a locked, versioned S3 bucket.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.

---

## 5. Hands-on Labs (2 Practices)

### Lab 1 – Investigate Recent Account Activity Using `lookup-events` (Event History)

**Objective:** Query CloudTrail's built-in 90-day Event History to audit recent IAM/S3/EC2 actions made by your user—with zero setup required!

```bash
# 1) View the 10 most recent Management Events in your account
aws cloudtrail lookup-events \
  --max-results 10 \
  --query "Events[].{Time:EventTime, User:Username, Service:EventSource, Action:EventName}" \
  --output table

# 2) Filter specifically for IAM or S3 control-plane actions (e.g., CreateBucket / CreateUser)
aws cloudtrail lookup-events \
  --lookup-attributes AttributeKey=EventSource,AttributeValue=iam.amazonaws.com \
  --max-results 5 \
  --query "Events[].{Time:EventTime, User:Username, Action:EventName}" \
  --output table

# 3) Inspect the full JSON of the latest event (shows Source IP, User Agent, Region, Request Params!)
aws cloudtrail lookup-events --max-results 1 \
  --query "Events[0].CloudTrailEvent" --output text | python3 -m json.tool | head -n 35
```

**Explain it:** How long does CloudTrail keep Management Events in Event History by default without creating a Trail? *(90 days.)*

---

### Lab 2 – Create an Audited CloudTrail Trail Delivering Validated Logs to S3

**Objective:** Create a dedicated S3 bucket with the required CloudTrail bucket policy, create a multi-region Trail with **Log File Validation**, and verify logs arrive in S3.

```bash
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION=${AWS_DEFAULT_REGION:-us-east-1}
CT_BUCKET="org-cloudtrail-logs-$RANDOM$RANDOM"
TRAIL_NAME="intern-audit-trail"

# 1) Create S3 bucket for CloudTrail logs
if [ "$REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$CT_BUCKET"
else
  aws s3api create-bucket --bucket "$CT_BUCKET" --create-bucket-configuration LocationConstraint="$REGION"
fi

# 2) Attach mandatory S3 Bucket Policy granting cloudtrail.amazonaws.com write permission
cat > ct-bucket-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AWSCloudTrailAclCheck",
      "Effect": "Allow",
      "Principal": { "Service": "cloudtrail.amazonaws.com" },
      "Action": "s3:GetBucketAcl",
      "Resource": "arn:aws:s3:::$CT_BUCKET"
    },
    {
      "Sid": "AWSCloudTrailWrite",
      "Effect": "Allow",
      "Principal": { "Service": "cloudtrail.amazonaws.com" },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::$CT_BUCKET/AWSLogs/$ACCOUNT_ID/*",
      "Condition": { "StringEquals": { "s3:x-amz-acl": "bucket-owner-full-control" } }
    }
  ]
}
EOF

aws s3api put-bucket-policy --bucket "$CT_BUCKET" --policy file://ct-bucket-policy.json

# 3) Create the Multi-Region Trail with Log File Validation and start logging
aws cloudtrail create-trail \
  --name "$TRAIL_NAME" \
  --s3-bucket-name "$CT_BUCKET" \
  --is-multi-region-trail \
  --enable-log-file-validation

aws cloudtrail start-logging --name "$TRAIL_NAME"

# 4) Verify Trail status
aws cloudtrail get-trail-status --name "$TRAIL_NAME" \
  --query "{Logging:IsLogging, LatestDeliveryError:LatestDeliveryError}"
```

*(Note: CloudTrail delivers batches to S3 roughly every 5–15 minutes. After waiting, `aws s3 ls s3://$CT_BUCKET/AWSLogs/$ACCOUNT_ID/CloudTrail/ --recursive` will show `.json.gz` logs and `CloudTrail-Digest` signature files!)*

---

## 6. Cleanup

```bash
aws cloudtrail stop-logging --name "$TRAIL_NAME"
aws cloudtrail delete-trail --name "$TRAIL_NAME"
aws s3 rb "s3://$CT_BUCKET" --force
rm -f ct-bucket-policy.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** Event History (90 days) is **Free**. **One Trail** logging Management Events in a region is **Free** (you pay only pennies for S3 storage). Additional copies of trails, **Data Events**, and **CloudTrail Insights** are billed.
- **Common Mistakes:**
  1. Creating **two** multi-region management Trails in the same account — the 1st trail is free, the 2nd costs $2.00 per 100,000 events!
  2. Leaving a single-region Trail instead of `--is-multi-region-trail` — attackers often spin up crypto-mining instances in unused regions like `sa-east-1` or `ap-southeast-2`!
  3. Letting developers delete or modify the CloudTrail S3 bucket (use a dedicated **Security/Log Archive AWS Account** + S3 Object Lock in production!).

---

## 8. Quick Quiz

1. What is the difference between CloudTrail and CloudWatch? *(CloudTrail audits AWS API calls — who did what; CloudWatch monitors metrics, performance, and application logs.)*
2. How does CloudTrail prove nobody tampered with stored S3 logs? *(Log File Integrity Validation creates signed SHA-256 digest files.)*
3. Why should Trails always be **Multi-Region**? *(So activity in every AWS Region—including global services like IAM—is captured, even in regions your team doesn't actively use.)*
