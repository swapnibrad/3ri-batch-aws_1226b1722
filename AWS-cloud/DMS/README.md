# AWS DMS (Database Migration Service) – Hands-on Guide for Interns

> **Goal:** Understand how organizations migrate live databases to AWS with minimal downtime. Learn Replication Instances, Source/Target Endpoints, Homogeneous vs Heterogeneous migrations (SCT), Full Load vs CDC (Change Data Capture), and Serverless DMS through practical examples and 2 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (2 Practices)](#5-hands-on-labs-2-practices)
   - [Lab 1 – Provision DMS Subnet Group, Inspect Replication Engines & Endpoints (CLI Setup)](#lab-1--provision-dms-subnet-group-inspect-replication-engines--endpoints-cli-setup)
   - [Lab 2 – Define a DMS Table Mapping & Transformation Rule (Rename Schema / Mask Column) + Test Serverless Config](#lab-2--define-a-dms-table-mapping--transformation-rule-rename-schema--mask-column--test-serverless-config)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of AWS DMS as **moving into a new house while people are still living inside the old one**:

| Moving Houses | AWS DMS |
|---------------|---------|
| Moving truck hauling all existing furniture first | **Full Load** (copies existing table rows) |
| Courier forwarding every new letter/change in real time until move-out day | **CDC (Change Data Capture)** (streams live inserts/updates/deletes) |
| The moving crew / engine executing the transfer | **Replication Instance** (or **DMS Serverless**) |
| Old house address & new house address | **Source Endpoint** & **Target Endpoint** |
| Translating metric measurements if moving countries (Oracle → PostgreSQL) | **AWS Schema Conversion Tool (SCT)** |

```
  [ On-Prem Oracle / MySQL ] ---> [ Source Endpoint ]
                                           |
                                           v
                               [ DMS Replication Instance ]
                                (Full Load + Continuous CDC)
                                           |
                                           v
  [ Amazon Aurora / S3 Lake ] <--- [ Target Endpoint ]
```

> **Say it simply:** *AWS DMS migrates databases into AWS (same engine or different engines) while keeping the source database live and in sync using Change Data Capture (CDC), minimizing downtime to minutes.*

---

## 2. Core Concepts

- **Three Core Components of DMS:**
  1. **Replication Instance (or DMS Serverless):** Managed EC2 server running the DMS replication engine that reads from source and writes to target.
  2. **Endpoints (Source & Target):** Connection details (host, port, credentials, SSL mode) for the source and target data stores.
  3. **Replication Task:** Defines **what** tables to move, **how** to transform them (JSON Table Mappings), and **which mode** to run:
     - `full-load`: One-time bulk copy.
     - `cdc`: Ongoing changes only.
     - `full-load-and-cdc`: Copy existing data, then continuously sync live changes until cutover!
- **Homogeneous vs Heterogeneous Migrations:**
  - **Homogeneous** (e.g., On-prem PostgreSQL → RDS PostgreSQL): Schema is identical; DMS handles everything cleanly.
  - **Heterogeneous** (e.g., Oracle / SQL Server → Amazon Aurora PostgreSQL): Database dialects differ! First run **AWS Schema Conversion Tool (SCT)** (or DMS Schema Conversion) to convert tables, views, and stored procedures, then use **DMS** to move the data!
- **Note on Targets:** Target doesn't have to be another SQL DB — DMS can stream live changes from RDS directly into **Amazon S3 (Parquet/CSV)**, **Amazon Redshift**, **DynamoDB**, or **Kinesis/Kafka**!

---

## 3. Real-World Organization Use Cases & Examples

1. **Breaking Free from Expensive Commercial Licenses (Oracle → Aurora PostgreSQL)**
   - *Scenario:* Enterprise pays hundreds of thousands per year for Oracle licenses and wants to modernize to Amazon Aurora PostgreSQL with <5 minutes of downtime.
   - *Solution:* Convert PL/SQL & schemas using **AWS SCT**, then run a **DMS `full-load-and-cdc` task** for a week until cutover weekend.
2. **Real-Time Data Lake Streaming (RDS → S3 Parquet)**
   - *Scenario:* Analytics team wants live Postgres order updates in S3 for Athena queries without overloading the production database with `SELECT *` exports.
   - *Solution:* Set RDS Postgres as DMS Source and **Amazon S3** (Parquet format) as DMS Target with CDC enabled.
3. **Zero-Downtime RDS Engine Upgrade / Region Move**
   - *Scenario:* Moving a 2 TB database from `us-east-1` to `eu-west-1` or upgrading major versions without hours of maintenance windows.
   - *Solution:* Replicate via DMS `full-load-and-cdc` across regions, verify row counts with **DMS Data Validation**, and switch app DNS!

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- Note: Spinning up a real DMS Replication Instance takes 5–10 minutes and incurs hourly charges. Below, **Lab 1 & Lab 2** let you safely practice DMS Subnet Groups, S3/RDS Endpoint configs, and JSON Table Mapping/Transformation rules cleanly—and includes the exact `create-replication-instance` / `create-replication-task` workflow!

---

## 5. Hands-on Labs (2 Practices)

### Lab 1 – Configure DMS IAM Role, Subnet Group & Endpoints (CLI Practice)

**Objective:** Prepare the core DMS networking & security prerequisites (`dms-vpc-role`, Replication Subnet Group across 2+ AZs, and an S3 Target Endpoint) used in every organization's DMS pipeline.

```bash
REGION=${AWS_DEFAULT_REGION:-us-east-1}
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

# 1) Create the mandatory dms-vpc-role if it doesn't already exist in your account
cat > dms-trust.json <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Service": "dms.amazonaws.com" },
    "Action": "sts:AssumeRole"
  }]
}
EOF

aws iam get-role --role-name dms-vpc-role 2>/dev/null || {
  aws iam create-role --role-name dms-vpc-role --assume-role-policy-document file://dms-trust.json
  aws iam attach-role-policy --role-name dms-vpc-role --policy-arn arn:aws:iam::aws:policy/service-role/AmazonDMSVPCManagementRole
  sleep 10
}

# 2) Grab at least 2 Subnets from the Default VPC (DMS requires >= 2 AZs)
VPC_ID=$(aws ec2 describe-vpcs --filters "Name=isDefault,Values=true" --query "Vpcs[0].VpcId" --output text)
SUBNETS=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" \
  --query "Subnets[0:2].SubnetId" --output text)
echo "Using Subnets: $SUBNETS"

aws dms create-replication-subnet-group \
  --replication-subnet-group-identifier "intern-dms-subnet-grp" \
  --replication-subnet-group-description "Intern DMS Lab Subnet Group" \
  --subnet-ids $SUBNETS

# 3) Create an S3 Target Bucket & IAM Role for DMS-to-S3 Data Lake streaming
DMS_BUCKET="org-dms-lake-$RANDOM$RANDOM"
if [ "$REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$DMS_BUCKET"
else
  aws s3api create-bucket --bucket "$DMS_BUCKET" --create-bucket-configuration LocationConstraint="$REGION"
fi

cat > dms-s3-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": ["s3:PutObject","s3:DeleteObject","s3:ListBucket","s3:GetBucketLocation"],
    "Resource": ["arn:aws:s3:::$DMS_BUCKET","arn:aws:s3:::$DMS_BUCKET/*"]
  }]
}
EOF

aws iam create-role --role-name InternDMSS3Role --assume-role-policy-document file://dms-trust.json
aws iam put-role-policy --role-name InternDMSS3Role --policy-name DMSS3Write --policy-document file://dms-s3-policy.json
sleep 10

# 4) Create the DMS S3 Target Endpoint (configured for Parquet analytics output!)
S3_EP_ARN=$(aws dms create-endpoint \
  --endpoint-identifier "intern-s3-target" \
  --endpoint-type target \
  --engine-name s3 \
  --s3-settings "{\"BucketName\":\"$DMS_BUCKET\",\"BucketFolder\":\"cdc-orders\",\"ServiceAccessRoleArn\":\"arn:aws:iam::${ACCOUNT_ID}:role/InternDMSS3Role\",\"DataFormat\":\"parquet\"}" \
  --query "Endpoint.EndpointArn" --output text)

echo "Created DMS S3 Target Endpoint: $S3_EP_ARN"
```

---

### Lab 2 – Design DMS Table Mappings, Transformations & Inspect Serverless Config

**Objective:** Write a real-world DMS **Table Mapping JSON** (selecting specific schemas, excluding temp tables, renaming schema `public` → `analytics_raw`, and adding a timestamp column), plus inspect available DMS Serverless / Replication Instance classes.

```bash
# 1) Create a production-style DMS Table Mapping + Transformation JSON file
cat > dms-table-mappings.json <<'EOF'
{
  "rules": [
    {
      "rule-type": "selection",
      "rule-id": "1",
      "rule-name": "include-public-orders",
      "object-locator": { "schema-name": "public", "table-name": "orders%" },
      "rule-action": "include"
    },
    {
      "rule-type": "selection",
      "rule-id": "2",
      "rule-name": "exclude-temp-tables",
      "object-locator": { "schema-name": "public", "table-name": "%_temp" },
      "rule-action": "exclude"
    },
    {
      "rule-type": "transformation",
      "rule-id": "3",
      "rule-name": "rename-schema-to-analytics",
      "rule-target": "schema",
      "object-locator": { "schema-name": "public" },
      "rule-action": "rename",
      "value": "analytics_raw"
    },
    {
      "rule-type": "transformation",
      "rule-id": "4",
      "rule-name": "add-migrated-at-column",
      "rule-target": "column",
      "object-locator": { "schema-name": "public", "table-name": "orders%" },
      "rule-action": "add-column",
      "value": "dms_ingested_at",
      "expression": "$AR_H_TIMESTAMP",
      "data-type": { "type": "string", "length": 50 }
    }
  ]
}
EOF

# Validate JSON structure
python3 -m json.tool dms-table-mappings.json > /dev/null && echo "Table mappings JSON is valid!"

# 2) Inspect available DMS Replication Instance classes (e.g., dms.t3.micro for dev/test)
aws dms describe-orderable-replication-instances \
  --query "OrderableReplicationInstances[?ReplicationInstanceClass=='dms.t3.micro' || ReplicationInstanceClass=='dms.r6i.large'].{Class:ReplicationInstanceClass, Storage:IncludedAllocatedStorage, Engine:EngineVersion}" \
  --output table | head -n 20

# 3) Reference command to launch a DMS Serverless replication (do NOT run unless migrating live DBs):
echo "Example Serverless command:"
echo "aws dms create-replication-config --replication-config-identifier intern-orders-cdc --source-endpoint-arn <SRC_ARN> --target-endpoint-arn $S3_EP_ARN --compute-config '{\"MinCapacityUnits\":1,\"MaxCapacityUnits\":8,\"ReplicationSubnetGroupId\":\"intern-dms-subnet-grp\"}' --replication-type full-load-and-cdc --table-mappings file://dms-table-mappings.json"
```

**Explain it:** Why does rule 2 (`exclude-temp-tables`) work alongside rule 1 (`include-public-orders`)? *(DMS supports selection filters with `%` wildcards and explicit `exclude` rules so staging/scratch tables never waste migration bandwidth.)*

---

## 6. Cleanup

```bash
aws dms delete-endpoint --endpoint-arn "$S3_EP_ARN"
aws dms delete-replication-subnet-group --replication-subnet-group-identifier "intern-dms-subnet-grp"

aws iam delete-role-policy --role-name InternDMSS3Role --policy-name DMSS3Write
aws iam delete-role --role-name InternDMSS3Role

aws s3 rb "s3://$DMS_BUCKET" --force
rm -f dms-trust.json dms-s3-policy.json dms-table-mappings.json
```

*(Note: Keep `dms-vpc-role` or leave it alone if other AWS DMS tasks in the account use it.)*

---

## 7. Cost & Common Mistakes

- **Cost:** DMS Replication Instances bill hourly (`dms.t3.micro` is Free Tier eligible for 750 hrs for single-AZ). **DMS Serverless** scales capacity units automatically (`DCUs`) so you don't over-provision idle hardware.
- **Common Mistakes:**
  1. Expecting DMS to convert stored procedures, triggers, or complex Oracle schemas automatically — use **AWS SCT (Schema Conversion Tool)** first!
  2. Forgetting to enable **logical replication / `wal_level=logical`** (Postgres) or **binary logging** (MySQL) on the source DB before starting a **CDC** task.
  3. Migrating tables **without Primary Keys** — DMS struggles to replicate `UPDATE`/`DELETE` CDC operations reliably on tables lacking a Primary Key!

---

## 8. Quick Quiz

1. What are the three migration modes in AWS DMS? *(Full Load, CDC only, and Full Load + CDC.)*
2. Which tool should you use *before* DMS when migrating Oracle or SQL Server to Amazon Aurora PostgreSQL? *(AWS Schema Conversion Tool — SCT.)*
3. Can AWS DMS write migrated data directly to Amazon S3 instead of another relational database? *(Yes — including Parquet format for data lakes!)*
