# AWS Console Manual Creation Guide – Step-by-Step Add-on for Interns

> **Goal:** While the individual service folders teach automation via **AWS CLI**, interns first need to click through and **visually understand** how services are created **manually in the AWS Management Console**. This add-on guide provides exact **Console click-paths, field values, and real examples** for every service in `AWS-cloud/` that can be created manually.

---

## Table of Contents

1. [Before You Click: Golden Console Rules for Interns](#1-before-you-click-golden-console-rules-for-interns)
2. [Compute Services](#2-compute-services)
   - [Amazon EC2](#amazon-ec2)
   - [AWS Lambda](#aws-lambda)
3. [Networking & Content Delivery](#3-networking--content-delivery)
   - [Amazon VPC](#amazon-vpc)
   - [Amazon Route 53](#amazon-route-53)
   - [Amazon CloudFront](#amazon-cloudfront)
4. [Storage & Databases](#4-storage--databases)
   - [Amazon S3](#amazon-s3)
   - [Amazon RDS](#amazon-rds)
   - [Amazon DynamoDB](#amazon-dynamodb)
   - [AWS DMS](#aws-dms)
5. [Security, Identity & Certificates](#5-security-identity--certificates)
   - [AWS IAM](#aws-iam)
   - [AWS KMS](#aws-kms)
   - [AWS ACM](#aws-acm)
6. [Messaging & Event-Driven Services](#6-messaging--event-driven-services)
   - [Amazon SNS](#amazon-sns)
   - [Amazon SQS](#amazon-sqs)
   - [Amazon EventBridge](#amazon-eventbridge)
7. [DevOps, Observability & Governance](#7-devops-observability--governance)
   - [AWS CloudFormation](#aws-cloudformation)
   - [Amazon CloudWatch](#amazon-cloudwatch)
   - [AWS CloudTrail](#aws-cloudtrail)
   - [AWS CLI & CloudShell (Console Access)](#aws-cli--cloudshell-console-access)

---

## 1. Before You Click: Golden Console Rules for Interns

1. **Always check your Region** (top-right corner of the AWS Console, e.g., `N. Virginia us-east-1` or `Mumbai ap-south-1`) before creating any regional service. *(IAM, S3 bucket names, Route 53, and CloudFront are global views.)*
2. **Tag everything you create:** Add `Owner = <your-name>` and `Environment = InternLab` so the team knows who owns test resources.
3. **Never delete Default VPCs** unless instructed.
4. **Always clean up** paid resources (`EC2`, `RDS`, `NAT Gateway`, `KMS CMK`, `DMS`, `CloudFront`) immediately after testing.

---

## 2. Compute Services

### Amazon EC2
> **Console Path:** Search `EC2` → **Instances** → **Launch instances**

**Step-by-step example (Launch an NGINX Web Server):**
1. **Name and tags:** `Name` = `intern-manual-web-01`.
2. **Application and OS Images (AMI):** Choose **Amazon Linux 2023 AMI** (Free tier eligible, `64-bit x86`).
3. **Instance type:** Select `t3.micro` (or `t2.micro`, Free tier eligible).
4. **Key pair (login):**
   - Choose **Proceed without a key pair** if connecting via **SSM Session Manager** or **EC2 Instance Connect**, *or* click **Create new key pair** (`intern-key.pem`, RSA) if SSH is needed.
5. **Network settings (click Edit):**
   - **VPC:** Default VPC | **Auto-assign public IP:** `Enable`
   - **Firewall (security groups):** Create security group `intern-web-sg`
   - Add Inbound Rule: Type = `HTTP`, Port = `80`, Source = `Anywhere (0.0.0.0/0)`
   - *(Never open SSH `22` to `0.0.0.0/0` — use `My IP` or EC2 Instance Connect!)*
6. **Configure storage:** Leave `8 GiB gp3` root volume.
7. **Advanced details → User data:** Paste:
   ```bash
   #!/bin/bash
   dnf install -y nginx && systemctl enable --now nginx
   echo "<h1>Manual EC2 Lab - Working!</h1>" > /usr/share/nginx/html/index.html
   ```
8. Click **Launch instance** → wait for **Status check: 2/2 checks passed** → copy **Public IPv4 address** → open `http://<PUBLIC_IP>` in your browser.

---

### AWS Lambda
> **Console Path:** Search `Lambda` → **Functions** → **Create function**

**Step-by-step example (Create an HTTP-accessible Python Greeting API):**
1. Choose **Author from scratch**.
2. **Function name:** `intern-manual-hello` | **Runtime:** `Python 3.12` | **Architecture:** `x86_64` (or `arm64`).
3. **Permissions:** Leave **Create a new role with basic Lambda permissions** (auto-creates CloudWatch Logs role).
4. **Advanced settings:** Check **Enable function URL** → Auth type = `NONE` (for quick public test).
5. Click **Create function**.
6. In the **Code** tab (`lambda_function.py`), paste:
   ```python
   import json
   def lambda_handler(event, context):
       name = (event.get("queryStringParameters") or {}).get("name", "Intern")
       return {
           "statusCode": 200,
           "headers": {"Content-Type": "application/json"},
           "body": json.dumps({"message": f"Hello from AWS Lambda, {name}!"})
       }
   ```
7. Click **Deploy** → click **Test** (create test event `{}`) → then click the generated **Function URL** (`https://....lambda-url.../`) and append `?name=Asha`.

---

## 3. Networking & Content Delivery

### Amazon VPC
> **Console Path:** Search `VPC` → **Your VPCs** → **Create VPC**

**Step-by-step example (Create a 2-AZ Public + Private VPC in 1 Wizard):**
1. Choose **VPC and more** (AWS's visual topology builder!).
2. **Name tag auto-generation:** `intern-manual`
3. **IPv4 CIDR block:** `10.50.0.0/16`
4. **Number of Availability Zones (AZs):** `2`
5. **Number of public subnets:** `2` | **Number of private subnets:** `2`
6. **NAT gateways ($):** Choose **None** (for free lab learning) or **In 1 AZ** (only if private subnets need internet — remember ~$32/mo!).
7. **VPC endpoints:** Keep **S3 Gateway** selected (**Free!**).
8. Preview the live architecture diagram on the right → click **Create VPC**.

---

### Amazon Route 53
> **Console Path:** Search `Route 53` → **Hosted zones** → **Create hosted zone**

**Step-by-step example (Internal VPC Private DNS Zone):**
1. **Domain name:** `corp.internal`
2. **Type:** Select **Private hosted zone**.
3. **VPCs to associate with the hosted zone:** Select your Region + Default/Custom VPC → click **Create hosted zone**.
4. Inside `corp.internal`, click **Create record**:
   - **Record name:** `orders-db` (creates `orders-db.corp.internal`)
   - **Record type:** `A`
   - **Value:** `10.50.2.25` | **TTL:** `60` seconds
   - **Routing policy:** `Simple routing` (or try `Weighted` with 80/20!)
5. Click **Create records**.

---

### Amazon CloudFront
> **Console Path:** Search `CloudFront` → **Distributions** → **Create distribution**

**Step-by-step example (Serve a Private S3 Bucket Over HTTPS):**
1. **Origin domain:** Select your existing S3 bucket from the dropdown (e.g., `org-intern-site-...s3.us-east-1.amazonaws.com`).
2. **Origin access:** Choose **Origin access control settings (recommended)** → click **Create new OAC** → Create.
   *(Remember: after creating the distribution, CloudFront shows a yellow banner **"Copy policy"** — click it and paste into your S3 Bucket Policy!)*
3. **Default cache behavior → Viewer protocol policy:** Select **Redirect HTTP to HTTPS**.
4. **Web Application Firewall (WAF):** Choose **Do not enable security protections** (for free lab; enable in prod!).
5. **Settings → Default root object:** Type `index.html`.
6. Click **Create distribution** → paste the OAC policy into S3 → wait ~4 mins for status **Enabled** → visit `https://<d12345>.cloudfront.net`.

---

## 4. Storage & Databases

### Amazon S3
> **Console Path:** Search `S3` → **Buckets** → **Create bucket**

**Step-by-step example (Secure Versioned Bucket with Encryption):**
1. **Bucket name:** `intern-manual-assets-<yourname>-2025` (globally unique, lowercase + hyphens only).
2. **Object Ownership:** Leave **ACLs disabled (recommended)**.
3. **Block Public Access:** Keep **Block all public access** checked!
4. **Bucket Versioning:** Select **Enable**.
5. **Default encryption:** Keep **SSE-S3** (or select **SSE-KMS** + pick a CMK + enable **Bucket Key**).
6. Click **Create bucket** → open the bucket → **Upload** a sample PDF/TXT → select the file → **Actions → Share with a presigned URL** (set `5 minutes`) to share securely!

---

### Amazon RDS
> **Console Path:** Search `RDS` → **Databases** → **Create database**

**Step-by-step example (Free-Tier Managed PostgreSQL):**
1. **Creation method:** `Standard create` | **Engine:** `PostgreSQL`
2. **Templates:** Choose **Free tier** *(automatically locks Single-AZ and eligible sizes to protect your bill!)*.
3. **Settings:**
   - **DB instance identifier:** `intern-manual-pg`
   - **Master username:** `pgadmin` | **Credentials management:** `Self managed` (enter strong password)
4. **Instance configuration:** `db.t3.micro` or `db.t4g.micro`.
5. **Connectivity:**
   - **VPC:** Default VPC | **Public access:** `No`
   - **VPC security group:** Create new `intern-rds-sg`
6. **Additional configuration:** Expand → Initial database name = `appdb` | **Enable encryption** = checked | Automated backups = `1 day`.
7. Click **Create database** → wait ~6 mins → copy **Endpoint** (`intern-manual-pg.xxxx.rds.amazonaws.com`, port `5432`).

---

### Amazon DynamoDB
> **Console Path:** Search `DynamoDB` → **Tables** → **Create table**

**Step-by-step example (Serverless Orders Table):**
1. **Table name:** `InternOrders`
2. **Partition key:** `CustomerId` (`String`)
3. **Sort key:** `OrderId` (`String`)
4. **Table settings:** Choose **Customize settings** → Capacity mode = **On-demand** (pay per request, zero idle cost).
5. Click **Create table**.
6. Once **Active**, click the table → **Explore table items** → **Create item**:
   - `CustomerId` = `CUST#101`, `OrderId` = `ORD#2025-01`, add String attribute `Status` = `PAID`, Number `Amount` = `499`.
7. Click **Scan or query items** → switch to **Query** → enter `CustomerId = CUST#101` → **Run**!

---

### AWS DMS
> **Console Path:** Search `Database Migration Service`

**Step-by-step manual setup flow (3 screens in order):**
1. **Subnet groups → Create subnet group:**
   - Name: `intern-dms-subnets` | VPC: Select VPC | Subnets: Pick **2 subnets in different AZs**.
2. **Replication instances → Create replication instance** *(or **Serverless replications**)*:
   - Name: `intern-dms-rep` | Instance class: `dms.t3.micro` (Dev/Test) | Multi-AZ: `No` (for lab) | Publicly accessible: `No`.
3. **Endpoints → Create endpoint:**
   - Create **Source endpoint** (e.g., `RDS DB instance` → pick PostgreSQL/MySQL, enter credentials, click **Run test**!).
   - Create **Target endpoint** (e.g., `Amazon S3` or `Aurora`, click **Run test**!).
4. **Database migration tasks → Create task:**
   - Pick Replication instance + Source + Target → Migration type = **Migrate existing data and replicate ongoing changes (Full Load + CDC)** → **Table mappings**: Add selection rule `Schema = public`, `Table = %` → **Create task**.

---

## 5. Security, Identity & Certificates

### AWS IAM
> **Console Path:** Search `IAM`

**Step-by-step examples (Group + User + Role):**
1. **Create Least-Privilege Group:** **User groups** → **Create group** → Name: `Interns-ReadOnly` → attach `AmazonS3ReadOnlyAccess` → **Create**.
2. **Create Intern User:** **Users** → **Create user** → `intern-neha` → check **Provide user access to the AWS Management Console** (`I want to create an IAM user`) → **Users must create a new password at next sign-in** → Next → Add user to `Interns-ReadOnly` → **Create user** (download `.csv` credentials).
3. **Create an EC2 Role (No Keys!):** **Roles** → **Create role** → Trusted entity: **AWS service** → Use case: **EC2** → Next → Attach `AmazonS3ReadOnlyAccess` + `AmazonSSMManagedInstanceCore` → Role name: `InternEC2AppRole` → **Create role**.

---

### AWS KMS
> **Console Path:** Search `Key Management Service (KMS)` → **Customer managed keys** → **Create key**

**Step-by-step example (Create Rotating CMK for S3/RDS):**
1. **Key type:** `Symmetric` | **Key usage:** `Encrypt and decrypt` → Next.
2. **Alias:** `intern-app-cmk` | Description: `Key for intern S3 and RDS labs` → Next.
3. **Key administrators:** Select your IAM Admin user/role → Next.
4. **Key usage permissions:** Select the IAM Role used by your Lambda/EC2 app → Next.
5. Review Key Policy JSON → click **Finish**.
6. Open `intern-app-cmk` → **Key rotation** tab → check **Automatically rotate this KMS key every year (365 days)** → Save!
   *(Cost note: $1/mo per CMK — click **Key actions → Schedule key deletion (7 days)** when finished with labs!)*

---

### AWS ACM
> **Console Path:** Search `Certificate Manager (ACM)` → **Request a certificate** *(Switch to `us-east-1` if for CloudFront!)*

**Step-by-step example (Free Auto-Renewing HTTPS Cert):**
1. Select **Request a public certificate** → Next.
2. **Fully qualified domain name:** `app.example-org.com` → click **Add another name to this certificate** → `*.example-org.com`.
3. **Validation method:** Select **DNS validation - recommended**.
4. **Key algorithm:** `RSA 2048` → click **Request**.
5. Open the pending certificate → click **Create records in Route 53** (if your domain is hosted in Route 53, it adds the CNAME automatically and turns **Issued** in ~2 minutes!).

---

## 6. Messaging & Event-Driven Services

### Amazon SNS
> **Console Path:** Search `Simple Notification Service (SNS)` → **Topics** → **Create topic**

**Step-by-step example (Email Alert Topic):**
1. **Type:** `Standard` | **Name:** `intern-ops-alerts` → **Create topic**.
2. Inside the topic, click **Create subscription**:
   - **Protocol:** `Email`
   - **Endpoint:** `<your-email@example.com>` → **Create subscription**.
3. Open your email inbox and click **Confirm subscription**.
4. Back in the SNS Console, click **Publish message** → Subject: `Test Alert` → Message body: `Server disk reached 85%` → **Publish message** → check your inbox!

---

### Amazon SQS
> **Console Path:** Search `Simple Queue Service (SQS)` → **Create queue**

**Step-by-step example (Order Queue + DLQ):**
1. First create the DLQ: Type = `Standard`, Name = `intern-orders-dlq` → **Create queue**.
2. Create Main Queue: Type = `Standard`, Name = `intern-orders-queue`:
   - **Visibility timeout:** `30 seconds` | **Receive message wait time (Long Polling):** `20 seconds`
   - **Dead-letter queue:** `Enabled` → select `intern-orders-dlq` → **Maximum receives:** `3` → **Create queue**.
3. Open `intern-orders-queue` → **Send and receive messages**:
   - Send `{"orderId": 101, "item": "Laptop"}` → click **Poll for messages** → inspect message → **Delete**!

---

### Amazon EventBridge
> **Console Path:** Search `EventBridge`

**Step-by-step example (Alert Whenever an EC2 Instance Stops):**
1. Left menu: **Buses → Rules** → Event bus: `default` → **Create rule**.
2. **Name:** `intern-ec2-stop-alert` | **Rule type:** `Rule with an event pattern` → Next.
3. **Event source:** `AWS events or EventBridge partner events`.
4. **Event pattern:**
   - AWS service: `EC2` | Event type: `EC2 Instance State-change Notification`
   - Specific state(s): `stopped`, `terminated` → Next.
5. **Select target:** AWS service → `SNS topic` → select `intern-ops-alerts` → Next → **Create rule**.
6. *(To schedule a weekday cron job instead, go to **Scheduler → Schedules → Create schedule**, pick `Cron-based schedule`, select `Asia/Kolkata` timezone, and point to Lambda or SQS!)*

---

## 7. DevOps, Observability & Governance

### AWS CloudFormation
> **Console Path:** Search `CloudFormation` → **Stacks** → **Create stack → With new resources (standard)**

**Step-by-step example (Deploy YAML Blueprint Visually):**
1. **Prepare template:** `Template is ready` | **Template source:** `Upload a template file` → upload `AWS-cloud/CloudFormation/intern-stack.yaml` (or create one from **Infrastructure Composer**).
2. **Specify stack details:** Stack name = `intern-manual-stack`, `EnvName` = `dev` → Next.
3. **Configure stack options:** Add tag `Owner=intern` → Next → **Submit**.
4. Watch the **Events** tab live (`CREATE_IN_PROGRESS` → `CREATE_COMPLETE`) → inspect **Resources** and **Outputs** tabs!
5. When done, click **Delete** at the top right to remove all stack resources cleanly.

---

### Amazon CloudWatch
> **Console Path:** Search `CloudWatch`

**Step-by-step examples (Billing Alarm + Logs Insights):**
1. **Create a $5 Billing Alarm (Must be in `us-east-1`!):**
   - Switch region to **N. Virginia (`us-east-1`)** → **Alarms → Billing → Create alarm**.
   - Metric: `EstimatedCharges` (Currency `USD`), Statistic `Maximum`, Period `6 hours`.
   - Threshold: `Greater > 5` → Next → Select SNS topic `intern-ops-alerts` → Name: `InternBillingGuardrail` → **Create alarm**.
2. **Search Logs with Logs Insights:**
   - **Logs → Log groups** → select `/aws/lambda/intern-manual-hello` (change **Retention** from *Never expire* to `7 days`!).
   - Click **Logs Insights** → select the log group → run:
     ```sql
     fields @timestamp, @message
     | sort @timestamp desc
     | limit 20
     ```

---

### AWS CloudTrail
> **Console Path:** Search `CloudTrail`

**Step-by-step examples (Forensics + Audit Trail):**
1. **Free 90-day Forensics:** Click **Event history** → filter **Lookup attributes = Event name** → type `CreateBucket` or `ConsoleLogin` → click any event to view **User name, Source IP address, Event time, and Request parameters**!
2. **Create a Permanent Multi-Region Trail:** **Trails → Create trail**:
   - Trail name: `intern-org-trail`
   - Storage location: **Create new S3 bucket** (auto-attaches the required CloudTrail bucket policy!)
   - **Log file SSE-KMS encryption:** Uncheck for free lab (or pick KMS key) | **Log file validation:** Keep **Enabled**
   - **Event type:** Keep **Management events** (`Read` + `Write`) *(1st management trail is FREE!)* → Next → **Create trail**.

---

### AWS CLI & CloudShell (Console Access)
> **Console Path:** Click the **`>_` CloudShell** icon in the top navigation bar of any AWS Console page!

**Why interns love CloudShell:**
- Zero local installation required — AWS CLI v2, Python 3, `jq`, `git`, and `zip` are pre-installed and automatically logged into your current Console user/role!
- Quick test commands to run inside CloudShell:
  ```bash
  aws --version
  aws sts get-caller-identity
  aws s3 ls
  ```
- *(Reminder: CloudShell is per-region with 1 GB persistent `/home` storage and automatically stops idle sessions after ~20 minutes without charging you.)*
