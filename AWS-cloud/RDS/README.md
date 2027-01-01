# Amazon RDS (Relational Database Service) – Hands-on Guide for Interns

> **Goal:** Understand managed SQL databases in AWS. Learn Multi-AZ High Availability, Read Replicas, Parameter & Subnet Groups, Automated Backups, and Amazon Aurora through organizational scenarios and 2 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (2 Practices)](#5-hands-on-labs-2-practices)
   - [Lab 1 – Launch a Free-Tier PostgreSQL RDS Instance & Test Connectivity](#lab-1--launch-a-free-tier-postgresql-rds-instance--test-connectivity)
   - [Lab 2 – Create a Manual Snapshot & Inspect Automated Backup / Multi-AZ Settings](#lab-2--create-a-manual-snapshot--inspect-automated-backup--multi-az-settings)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon RDS vs installing PostgreSQL on EC2 like **dining at a full-service restaurant vs running a commercial kitchen**:

| SQL on Self-Managed EC2 | Amazon RDS (Managed SQL) |
|-------------------------|--------------------------|
| You install OS, patch Postgres, configure replication & nightly backups | **AWS automates patching, backups, failover & monitoring** |
| If the data center fails, you manually rebuild at 3 AM | **Multi-AZ** automatically fails over to a synchronous standby in ~60s |
| Reporting queries slow down checkout users | **Read Replicas** offload `SELECT` queries seamlessly |

```
  [ App Tier (EC2 / Lambda) ]
       |                |
  (Writes + Reads)  (Heavy BI Reads)
       v                v
  [ RDS Primary ] ==(async)==> [ Read Replica ]
       ||
   (sync replication)
       ||
       v
  [ Multi-AZ Standby ] (Different Availability Zone - automatic failover!)
```

> **Say it simply:** *RDS runs managed PostgreSQL, MySQL, MariaDB, Oracle, and SQL Server—handling OS patching, backups, and Multi-AZ failover so your team focuses on SQL queries and schemas.*

---

## 2. Core Concepts

- **Supported Engines:** PostgreSQL, MySQL, MariaDB, Oracle, Microsoft SQL Server, and **Amazon Aurora** (AWS's cloud-native MySQL/PostgreSQL engine with up to 5x/3x higher throughput and 6-way storage replication across 3 AZs).
- **Multi-AZ vs Read Replicas (Classic Interview Question!):**

| Feature | Multi-AZ Deployment | Read Replica |
|---------|---------------------|--------------|
| **Purpose** | **Disaster Recovery / High Availability** | **Read Scalability** |
| **Replication** | **Synchronous** (zero data loss) | **Asynchronous** (slight lag) |
| **Endpoint** | Standby is **NOT readable**; DNS auto-flips on failure | Has its own **read-only endpoint** |
| **Cross-Region?** | Same Region (different AZs) | Same Region **or Cross-Region** |

- **DB Subnet Group:** Tells RDS which subnets (spanning at least **2 Availability Zones**) it is allowed to launch into (always use **Private Subnets** in production!).
- **Backups:**
  - **Automated Backups:** Daily snapshots + transaction logs to S3 enabling **Point-in-Time Recovery (PITR)** down to any second within retention (1–35 days). Deleted when the DB is deleted.
  - **Manual Snapshots:** User-triggered backups that **survive** even after you delete the RDS instance.
- **IAM Database Authentication:** Apps can authenticate to RDS MySQL/Postgres using short-lived IAM tokens instead of hardcoded database passwords!

---

## 3. Real-World Organization Use Cases & Examples

1. **E-Commerce & FinTech Transactional Systems (Multi-AZ)**
   - *Scenario:* Order payments require strict ACID compliance and cannot go down if a single data center loses power.
   - *Solution:* Run **RDS PostgreSQL Multi-AZ** in Private Subnets + Secrets Manager for automatic 30-day password rotation.
2. **Offloading Heavy Analytics Dashboards (Read Replicas)**
   - *Scenario:* The BI team's `GROUP BY` reporting queries lock tables and slow down customer APIs.
   - *Solution:* Spin up an asynchronous **RDS Read Replica** and point the BI tool exclusively to the replica endpoint.
3. **Serverless / Variable Workloads (Aurora Serverless v2)**
   - *Scenario:* Dev/QA databases sit idle at night, or SaaS apps experience unpredictable morning traffic spikes.
   - *Solution:* **Aurora Serverless v2** scales database capacity (ACUs) up and down instantaneously in fine increments.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- Note: **RDS provisioning takes ~5–10 minutes.** Keep `db.t3.micro` / `db.t4g.micro` (eligible for Free Tier: 750 hrs/month for 12 months) and **remember to run Cleanup** right after the lab!

---

## 5. Hands-on Labs (2 Practices)

### Lab 1 – Launch a Free-Tier PostgreSQL RDS Instance & Inspect Endpoint

**Objective:** Create a locked-down Security Group for Postgres (`5432`) and launch a `db.t3.micro` PostgreSQL instance in your default VPC.

```bash
# 1) Create a Security Group for RDS (no public internet open!)
VPC_ID=$(aws ec2 describe-vpcs --filters "Name=isDefault,Values=true" --query "Vpcs[0].VpcId" --output text)
RDS_SG=$(aws ec2 create-security-group \
  --group-name "intern-rds-sg-$RANDOM" \
  --description "Intern Postgres Lab SG" \
  --vpc-id "$VPC_ID" \
  --query GroupId --output text)

# 2) Launch a Free-Tier PostgreSQL RDS instance (takes ~5-8 mins)
DB_ID="intern-pg-lab"
aws rds create-db-instance \
  --db-instance-identifier "$DB_ID" \
  --db-instance-class db.t3.micro \
  --engine postgres \
  --allocated-storage 20 \
  --master-username pgadmin \
  --master-user-password "InternLabPass!2025" \
  --vpc-security-group-ids "$RDS_SG" \
  --backup-retention-period 1 \
  --no-publicly-accessible \
  --storage-encrypted

echo "Creating RDS instance $DB_ID... waiting until available (5-8 minutes)..."
aws rds wait db-instance-available --db-instance-identifier "$DB_ID"

# 3) Inspect Endpoint, Port, Encryption & Availability Zone
aws rds describe-db-instances --db-instance-identifier "$DB_ID" \
  --query "DBInstances[0].{Endpoint:Endpoint.Address, Port:Endpoint.Port, AZ:AvailabilityZone, Encrypted:StorageEncrypted, MultiAZ:MultiAZ}" \
  --output json
```

**Explain it:** Why did we pass `--no-publicly-accessible`? *(Production and staging databases should never get a public IP address—only private EC2/Lambda/ECS workloads inside the VPC should reach port `5432`.)*

---

### Lab 2 – Create a Manual Snapshot & Check Point-in-Time Restore Window

**Objective:** Take a manual RDS snapshot (which persists independently of the DB instance) and inspect your latest restorable PITR timestamp.

```bash
# 1) Create a Manual Snapshot
SNAP_ID="intern-pg-snap-$(date +%s)"
aws rds create-db-snapshot \
  --db-instance-identifier "$DB_ID" \
  --db-snapshot-identifier "$SNAP_ID"

echo "Waiting for snapshot $SNAP_ID to complete..."
aws rds wait db-snapshot-completed --db-snapshot-identifier "$SNAP_ID"

# 2) Check Latest Restorable Time (Point-in-Time Recovery) and Snapshot status
aws rds describe-db-instances --db-instance-identifier "$DB_ID" \
  --query "DBInstances[0].{Status:DBInstanceStatus, BackupDays:BackupRetentionPeriod, LatestPITR:LatestRestorableTime}"

aws rds describe-db-snapshots --db-snapshot-identifier "$SNAP_ID" \
  --query "DBSnapshots[0].{Snapshot:DBSnapshotIdentifier, Status:Status, Encrypted:Encrypted, SizeGB:AllocatedStorage}"
```

*(Bonus tip: If you ever need to test a schema migration safely, you can restore `$SNAP_ID` into a brand-new clone DB in minutes without touching production!)*

---

## 6. Cleanup

> **Important:** Delete both the RDS instance (`--skip-final-snapshot` for lab speed) AND the manual snapshot!

```bash
aws rds delete-db-instance \
  --db-instance-identifier "$DB_ID" \
  --skip-final-snapshot \
  --delete-automated-backups

aws rds wait db-instance-deleted --db-instance-identifier "$DB_ID"
aws rds delete-db-snapshot --db-snapshot-identifier "$SNAP_ID"
aws ec2 delete-security-group --group-id "$RDS_SG"
```

---

## 7. Cost & Common Mistakes

- **Cost:** Free Tier covers 750 hrs/month of a **Single-AZ `db.t3.micro` / `db.t4g.micro`** + 20 GB GP2 storage. **Multi-AZ doubles the hourly cost** (because AWS runs a standby instance in another AZ).
- **Common Mistakes:**
  1. Checking **"Publicly Accessible = Yes"** and opening `0.0.0.0/0` on port `5432` / `3306`.
  2. Creating an RDS instance *without* `--storage-encrypted` (you cannot toggle encryption on an existing unencrypted RDS instance later without taking a snapshot, copying it encrypted, and restoring!).
  3. Letting Lambda functions open thousands of raw Postgres connections directly — use **RDS Proxy** to pool connections for serverless apps!

---

## 8. Quick Quiz

1. Can you run `SELECT` queries against a Multi-AZ standby instance? *(No — Multi-AZ standby is strictly for failover; use a Read Replica for read traffic.)*
2. What happens to **Automated Backups** vs **Manual Snapshots** when you delete an RDS instance? *(Automated backups are deleted unless retained; Manual Snapshots remain until explicitly deleted.)*
3. How do serverless Lambda functions avoid exhausting RDS database connection limits? *(Use Amazon RDS Proxy.)*
