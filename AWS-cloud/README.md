# AWS Cloud – Introduction, Core Services, and Comparison with Azure & GCP

> **Goal:** Understand what Amazon Web Services (AWS) is, how its global infrastructure and core services work, and where AWS holds distinct advantages over Microsoft Azure and Google Cloud Platform (GCP).

---

## Table of Contents

1. [Introduction to AWS Cloud](#1-introduction-to-aws-cloud)
   - 1.1 [What is AWS?](#11-what-is-aws)
   - 1.2 [Why Cloud Computing & Why AWS?](#12-why-cloud-computing--why-aws)
   - 1.3 [AWS Global Infrastructure](#13-aws-global-infrastructure)
   - 1.4 [Shared Responsibility Model](#14-shared-responsibility-model)
   - 1.5 [AWS Well-Architected Framework (6 Pillars)](#15-aws-well-architected-framework-6-pillars)
   - 1.6 [AWS Pricing Models](#16-aws-pricing-models)
2. [Services in AWS Cloud](#2-services-in-aws-cloud)
   - 2.1 [Compute](#21-compute)
   - 2.2 [Containers & Orchestration](#22-containers--orchestration)
   - 2.3 [Storage](#23-storage)
   - 2.4 [Networking & Content Delivery](#24-networking--content-delivery)
   - 2.5 [Databases](#25-databases)
   - 2.6 [Security, Identity & Compliance](#26-security-identity--compliance)
   - 2.7 [Serverless & Application Integration](#27-serverless--application-integration)
   - 2.8 [DevOps, IaC & CI/CD](#28-devops-iac--cicd)
   - 2.9 [Monitoring, Logging & Governance](#29-monitoring-logging--governance)
   - 2.10 [Analytics, Big Data & AI/ML](#210-analytics-big-data--aiml)
3. [How AWS Overcomes Azure and GCP](#3-how-aws-overcomes-azure-and-gcp)
   - 3.1 [Key Advantages of AWS Over Azure and GCP](#31-key-advantages-of-aws-over-azure-and-gcp)
   - 3.2 [AWS vs Azure vs GCP – Feature Comparison](#32-aws-vs-azure-vs-gcp--feature-comparison)
   - 3.3 [Cross-Cloud Service Mapping (AWS / Azure / GCP)](#33-cross-cloud-service-mapping-aws--azure--gcp)
   - 3.4 [When to Choose AWS vs Azure vs GCP](#34-when-to-choose-aws-vs-azure-vs-gcp)
4. [Reference Architecture on AWS](#4-reference-architecture-on-aws)
5. [Quick Glossary](#5-quick-glossary)
6. [Hands-on Service Guides for Interns](#6-hands-on-service-guides-for-interns)
7. [Manual Console Creation Add-on Guide](#7-manual-console-creation-add-on-guide)

---

## 1. Introduction to AWS Cloud

### 1.1 What is AWS?

**Amazon Web Services (AWS)** is the world's most widely adopted and comprehensive cloud computing platform, launched by Amazon in **2006** (starting with SQS, S3, and EC2). Instead of buying, owning, and maintaining physical servers and data centers, AWS lets individuals, startups, and enterprises rent compute power, storage, databases, networking, analytics, and AI services **on demand** over the internet with **pay-as-you-go** pricing.

> **Say it simply:** *Instead of building your own power plant to turn on a light, you plug into the electrical grid and pay only for the units you consume. AWS is that grid for IT infrastructure.*

---

### 1.2 Why Cloud Computing & Why AWS?

| Traditional On-Premises | AWS Cloud |
|-------------------------|-----------|
| High upfront capital expense (CapEx) for hardware | Variable operational expense (OpEx) – pay only for what you use |
| Weeks or months to procure and provision servers | Provision global infrastructure in **minutes** via Console, CLI, or IaC |
| Guess peak capacity (over-provision or crash) | **Elastic auto-scaling** up and down based on real traffic |
| Hard to expand geographically | Deploy to dozens of global Regions in a few clicks |
| You manage hardware, power, cooling, and physical security | AWS manages the underlying data centers so teams focus on building apps |

---

### 1.3 AWS Global Infrastructure

AWS organizes its physical infrastructure into three main tiers:

```
+-------------------------------------------------------------------+
|                        AWS GLOBAL NETWORK                         |
|                                                                   |
|  +---------------------------+     +---------------------------+  |
|  |   Region (e.g. us-east-1) |     |   Region (e.g. ap-south-1)|  |
|  |                           |     |                           |  |
|  |  +--------+  +--------+   |     |  +--------+  +--------+   |  |
|  |  |  AZ 1  |  |  AZ 2  |   |     |  |  AZ 1  |  |  AZ 2  |   |  |
|  |  | (DCs)  |  | (DCs)  |   |     |  | (DCs)  |  | (DCs)  |   |  |
|  |  +--------+  +--------+   |     |  +--------+  +--------+   |  |
|  |        \      /           |     |        \      /           |  |
|  |       +--------+          |     |       +--------+          |  |
|  |       |  AZ 3  |          |     |       |  AZ 3  |          |  |
|  |       +--------+          |     |       +--------+          |  |
|  +---------------------------+     +---------------------------+  |
|                                                                   |
|  [ Edge Locations & Regional Edge Caches (CloudFront / Route 53) ]|
+-------------------------------------------------------------------+
```

- **Regions:** Isolated geographic areas (e.g., `us-east-1` N. Virginia, `eu-west-1` Ireland, `ap-south-1` Mumbai). Data never leaves a region unless you explicitly replicate or move it, helping meet compliance and data-residency requirements.
- **Availability Zones (AZs):** Each Region consists of **multiple (typically 3 or more) isolated AZs**. Each AZ is one or more discrete data centers with redundant power, networking, and cooling, connected via ultra-low-latency private fiber. Deploying across multiple AZs protects apps against a single data-center failure.
- **Edge Locations (Points of Presence):** Hundreds of edge sites worldwide used by **Amazon CloudFront** (CDN) and **Amazon Route 53** (DNS) to cache content and route users with minimal latency.
- **Local Zones & Outposts:** Extend AWS infrastructure closer to end users in major metro areas (Local Zones) or inside your own on-premises data center (AWS Outposts).

---

### 1.4 Shared Responsibility Model

Security in AWS is split between AWS (**Security *of* the Cloud**) and the customer (**Security *in* the Cloud**):

| Layer | Responsibility | Examples |
|-------|----------------|----------|
| **Customer** *(Security in the Cloud)* | Data, IAM, OS & firewall configuration, encryption choices, app code | IAM policies, S3 bucket permissions, Security Groups, EC2 OS patching, client/server encryption |
| **AWS** *(Security of the Cloud)* | Physical facilities, hardware, virtualization layer, global network | Data-center guards, physical disks, hypervisor isolation, managed service infrastructure |

*(Note: For managed/serverless services like S3, RDS, or Lambda, AWS takes on more of the OS and patching responsibility.)*

---

### 1.5 AWS Well-Architected Framework (6 Pillars)

AWS guides cloud architecture using six core pillars:

1. **Operational Excellence** – Automate changes (IaC), monitor systems, and refine procedures continuously.
2. **Security** – Least privilege (IAM), defense in depth, traceability, and encryption everywhere.
3. **Reliability** – Recover automatically from failure, scale horizontally across AZs, and test recovery.
4. **Performance Efficiency** – Use managed/serverless services, match instance types to workloads, and deploy globally.
5. **Cost Optimization** – Right-size resources, use Savings Plans/Spot, and leverage lifecycle policies.
6. **Sustainability** – Maximize resource utilization and minimize energy footprint.

---

### 1.6 AWS Pricing Models

- **Pay-As-You-Go (On-Demand):** Pay per second/hour/request with zero long-term commitment.
- **Savings Plans & Reserved Instances (RIs):** Commit to 1-year or 3-year usage for up to **~72% savings** compared to On-Demand.
- **Spot Instances:** Bid on spare EC2 capacity for up to **~90% discount** (ideal for stateless, batch, CI/CD, and fault-tolerant workloads).
- **Volume Discounts & Free Tier:** Automatic tiered discounts as usage grows, plus an Always-Free / 12-Month Free Tier for learning and prototyping.

---

## 2. Services in AWS Cloud

AWS offers **200+ fully featured services**. Below are the core services grouped by category.

### 2.1 Compute

| Service | What it does | Typical Use Cases |
|---------|--------------|-------------------|
| **Amazon EC2** *(Elastic Compute Cloud)* | Resizable virtual servers with full OS control, hundreds of instance types (CPU, GPU, ARM Graviton) | Web/app servers, custom workloads, lift-and-shift |
| **AWS Lambda** | Serverless compute — run code without managing servers; billed per millisecond & invocation | Event-driven APIs, image/file processing, cron jobs |
| **AWS Elastic Beanstalk** | PaaS that auto-provisions EC2, load balancers, and scaling from your app code | Rapid web app deployment without manual infra setup |
| **AWS Lightsail** | Simplified VPS bundles with predictable monthly pricing | Small websites, blogs, dev/test environments |
| **AWS Batch** | Managed batch job scheduling across EC2 and Spot | Genomics, financial modeling, large-scale ETL |

---

### 2.2 Containers & Orchestration

| Service | What it does | Typical Use Cases |
|---------|--------------|-------------------|
| **Amazon ECS** *(Elastic Container Service)* | AWS-native, tightly integrated container orchestrator | Microservices without Kubernetes operational overhead |
| **Amazon EKS** *(Elastic Kubernetes Service)* | Managed Kubernetes control plane | Portable cloud-native Kubernetes workloads |
| **AWS Fargate** | Serverless compute engine for ECS & EKS (no EC2 nodes to patch or scale) | Running containers without managing underlying VMs |
| **Amazon ECR** *(Elastic Container Registry)* | Fully managed private Docker/OCI container image registry | Storing and scanning CI/CD container images |
| **AWS App Runner** | Build and run containerized web apps/APIs directly from source or ECR | Fast container deployment with zero cluster setup |

---

### 2.3 Storage

| Service | Type | What it does | Typical Use Cases |
|---------|------|--------------|-------------------|
| **Amazon S3** *(Simple Storage Service)* | Object Storage | Virtually unlimited, **11 nines (99.999999999%)** durability; tiers (Standard, IA, Glacier Instant/Flexible/Deep Archive) | Static websites, backups, data lakes, media assets |
| **Amazon EBS** *(Elastic Block Store)* | Block Storage | High-performance persistent SSD/HDD volumes attached to EC2 | OS boot disks, transactional databases on EC2 |
| **Amazon EFS** *(Elastic File System)* | File Storage (NFS) | Serverless, elastic shared Linux file system across multiple AZs | Shared CMS assets, container persistent volumes |
| **Amazon FSx** | Managed File Systems | Managed Lustre, NetApp ONTAP, OpenZFS, and Windows File Server | HPC, enterprise Windows shares, multi-protocol NAS |
| **AWS Storage Gateway / Snow Family** | Hybrid & Offline | Connects on-prem to S3/EFS; physical rugged devices for offline TB/PB transfers | Hybrid backups, air-gapped or slow-network migrations |

---

### 2.4 Networking & Content Delivery

| Service | What it does | Typical Use Cases |
|---------|--------------|-------------------|
| **Amazon VPC** *(Virtual Private Cloud)* | Isolated private virtual network with subnets, route tables, IGW, NAT Gateway, Security Groups & NACLs | Network isolation and multi-tier architectures |
| **Elastic Load Balancing (ALB / NLB / GWLB)** | Distributes traffic across targets (L7 HTTP/S via ALB, L4 ultra-low-latency via NLB) | High-availability web apps and microservices |
| **Amazon Route 53** | Highly available global DNS, domain registration, and health-checked traffic routing | DNS management, failover, latency-based routing |
| **Amazon CloudFront** | Global Content Delivery Network (CDN) with edge caching and AWS Shield integration | Accelerating static/dynamic web apps and video streaming |
| **AWS Direct Connect** | Dedicated private fiber link between on-premises data centers and AWS | Low-latency, high-bandwidth hybrid connectivity |
| **AWS Transit Gateway** | Central network hub connecting thousands of VPCs and on-prem networks | Enterprise hub-and-spoke network topology |
| **AWS PrivateLink** | Private connectivity between VPCs and AWS/SaaS services without exposing traffic to the internet | Secure service-to-service communication |

---

### 2.5 Databases

| Service | Engine / Type | What it does | Typical Use Cases |
|---------|---------------|--------------|-------------------|
| **Amazon RDS** | Relational (SQL) | Managed PostgreSQL, MySQL, MariaDB, Oracle, SQL Server with Multi-AZ & read replicas | Traditional transactional applications |
| **Amazon Aurora** | Cloud-Native Relational | MySQL/PostgreSQL-compatible database up to 5x/3x faster than standard engines, auto-scaling storage up to 128 TB | High-throughput enterprise relational workloads |
| **Amazon DynamoDB** | NoSQL (Key-Value / Document) | Fully serverless, single-digit millisecond latency at any scale | Gaming leaderboards, shopping carts, session stores |
| **Amazon ElastiCache** | In-Memory Cache | Managed Redis / Valkey and Memcached | Sub-millisecond caching, pub/sub, rate limiting |
| **Amazon Redshift** | Data Warehouse | Petabyte-scale columnar SQL analytics & BI warehouse | Enterprise reporting, BI dashboards |
| **Amazon DocumentDB / Neptune / Timestream** | Specialized NoSQL | MongoDB-compatible (DocumentDB), Graph (Neptune), Time-series (Timestream) | Catalogs, fraud/social graphs, IoT telemetry |
| **AWS DMS** *(Database Migration Service)* | Migration | Migrates live databases to AWS with minimal downtime (Full Load + CDC) | On-prem Oracle/SQL Server → Aurora/RDS or S3 |

---

### 2.6 Security, Identity & Compliance

| Service | What it does |
|---------|--------------|
| **AWS IAM** *(Identity & Access Management)* | Fine-grained users, groups, roles, policies, MFA, and temporary credentials (STS) |
| **AWS KMS** *(Key Management Service)* | Create and control cryptographic keys integrated across nearly all AWS services |
| **AWS Secrets Manager & SSM Parameter Store** | Securely store, encrypt, and auto-rotate database passwords, API keys, and config |
| **AWS WAF & AWS Shield** | Web Application Firewall (OWASP filtering, rate limiting) and automatic DDoS protection |
| **Amazon GuardDuty & Security Hub** | Threat detection using ML/logs and centralized security posture scoring |
| **AWS CloudTrail** | Audit log of every API call made across your AWS account |
| **AWS Certificate Manager (ACM)** | Free, auto-renewing SSL/TLS certificates for CloudFront, ALB, and API Gateway |

---

### 2.7 Serverless & Application Integration

| Service | What it does |
|---------|--------------|
| **Amazon API Gateway** | Managed REST, HTTP, and WebSocket API front door with auth, throttling, and caching |
| **Amazon SQS** *(Simple Queue Service)* | Fully managed distributed message queue (Standard & FIFO) for decoupling services |
| **Amazon SNS** *(Simple Notification Service)* | Pub/sub messaging and push/SMS/email fan-out notifications |
| **Amazon EventBridge** | Serverless event bus connecting AWS services, SaaS apps, and custom microservices |
| **AWS Step Functions** | Visual serverless workflow orchestrator for coordinating Lambdas, ECS, and batch jobs |

---

### 2.8 DevOps, IaC & CI/CD

| Service | What it does |
|---------|--------------|
| **AWS CloudFormation & AWS CDK** | Infrastructure as Code using YAML/JSON templates or familiar languages (TypeScript, Python, Java, Go) |
| **AWS CLI & CloudShell** | Command-line automation and browser-based shell to script and inspect any AWS resource |
| **AWS CodePipeline / CodeBuild / CodeDeploy** | Managed CI/CD pipelines, build runners, and blue/green or canary deployments |
| **AWS Systems Manager (SSM)** | Fleet patching, Session Manager (browser/CLI shell without SSH keys or open port 22), and automation |

---

### 2.9 Monitoring, Logging & Governance

| Service | What it does |
|---------|--------------|
| **Amazon CloudWatch** | Metrics, logs, alarms, dashboards, and synthetic canaries across AWS resources |
| **AWS X-Ray** | Distributed request tracing for microservices and serverless apps |
| **AWS Config** | Tracks resource configuration history and evaluates compliance rules |
| **AWS Organizations & Control Tower** | Multi-account governance, consolidated billing, and automated landing zones |
| **AWS Trusted Advisor & Cost Explorer** | Cost, performance, security, and fault-tolerance recommendations + spend analytics |

---

### 2.10 Analytics, Big Data & AI/ML

| Service | What it does |
|---------|--------------|
| **Amazon Athena** | Serverless interactive SQL queries directly on files in Amazon S3 |
| **AWS Glue** | Serverless ETL and central Data Catalog |
| **Amazon Kinesis / MSK** | Real-time streaming ingestion and Managed Apache Kafka |
| **Amazon Bedrock** | Managed foundation models (Claude, Llama, Titan, etc.) with private RAG & guardrails for GenAI |
| **Amazon SageMaker** | End-to-end platform to build, train, tune, and deploy custom ML models |

---

## 3. How AWS Overcomes Azure and GCP

While **AWS, Microsoft Azure, and Google Cloud Platform (GCP)** are all capable hyperscalers, AWS holds several structural, technical, and ecosystem advantages that keep it the market leader.

### 3.1 Key Advantages of AWS Over Azure and GCP

1. **Broadest and Deepest Service Portfolio (200+ Services)**
   - AWS launched years ahead of Azure (2010) and GCP (2008/2011) and has had more time to mature edge cases across compute, storage, databases, and networking.
   - Example: **Amazon S3** offers unmatched storage class granularity, event notifications, S3 Select/Object Lambda, and ecosystem compatibility (S3 API is the de-facto industry standard).
   - Example: **AWS Graviton (custom ARM64 CPUs)** delivers up to ~40% better price-performance than comparable x86 instances across EC2, RDS, Lambda, and Fargate—something Azure and GCP are still catching up to at scale.

2. **Largest Global Footprint & Availability Zone Architecture**
   - AWS enforces strict **multi-data-center Availability Zones** (physically separated facilities with independent power, cooling, and flood plains) across virtually all Regions, providing superior blast-radius isolation compared to regions in competing clouds that historically had single-zone or fewer-AZ setups.

3. **Unmatched Ecosystem, Community & Third-Party Tooling**
   - Almost every DevOps tool, open-source project, SaaS integration, and monitoring agent targets **AWS first** (Terraform providers, Kubernetes CSI/CNI plugins, Ansible modules, SaaS connectors).
   - Finding experienced AWS architects, documentation, and proven reference architectures is generally fastest in the job market.

4. **Granular IAM & Multi-Account Isolation Model**
   - AWS IAM + **AWS Organizations + Service Control Policies (SCPs)** makes it straightforward to isolate workloads into separate AWS accounts (e.g., `dev`, `staging`, `prod`, `security`) under unified billing, limiting security blast radius cleanly compared to single-tenant subscription sprawl.

5. **Maturity in Serverless, Event-Driven & Purpose-Built Databases**
   - **Lambda + API Gateway + DynamoDB + EventBridge + Step Functions** is one of the most battle-tested serverless stacks in production globally.
   - **Amazon Aurora** and **DynamoDB** offer proven, massive-scale managed capabilities (such as DynamoDB global tables and Aurora Serverless v2) that are deeply integrated with AWS IAM and VPC networking.

6. **Cost Optimization Flexibility**
   - **Compute Savings Plans** automatically apply across EC2, Fargate, and Lambda regardless of region or instance family, while **Spot Instances** offer deep, mature capacity pools for batch, CI/CD, and Kubernetes autoscaling (e.g., via **Karpenter**).

7. **Enterprise Reliability & Track Record**
   - Over 18+ years of operating internet-scale infrastructure (powering Netflix, Airbnb, Goldman Sachs, NASA, and Amazon itself), AWS generally demonstrates strong operational maturity, backward API stability (rarely breaking existing CLI/API contracts), and transparent post-event summaries.

---

### 3.2 AWS vs Azure vs GCP – Feature Comparison

| Dimension | AWS | Microsoft Azure | Google Cloud (GCP) |
|-----------|-----|-----------------|--------------------|
| **Market Share & Maturity** | **#1 (~31%)**; oldest & most mature service catalog | **#2 (~20–25%)**; strongest in Microsoft enterprises | **#3 (~11–12%)**; strong in data/AI & cloud-native |
| **Service Breadth** | **Largest (200+ services)**, deep configurability | Very broad, strong hybrid & enterprise focus | Smaller catalog, focused & streamlined |
| **Global Infrastructure** | **Largest Region/AZ count**; consistent multi-AZ model | Most announced regions globally (some single-AZ) | High-speed global private fiber; global VPC model |
| **Custom Silicon** | **Graviton (ARM), Trainium, Inferentia, Nitro** (industry-leading) | Cobalt (ARM), Maia (AI) – newer rollout | **TPUs** (mature AI accelerators), Axion (ARM) |
| **Enterprise Microsoft Stack** | Good (FSx Windows, RDS SQL Server, AD Connector) | **Best** (native Windows, M365, Entra ID, Hybrid Benefit) | Basic Windows/AD support |
| **Kubernetes & Containers** | **ECS + EKS + Fargate + Karpenter** (huge ecosystem) | AKS (good, simpler default setup) | **GKE** (widely praised as best-in-class K8s UX) |
| **Data & Analytics** | Redshift, Athena, Glue, EMR, QuickSight | Synapse, Microsoft Fabric, Databricks | **BigQuery** (gold-standard serverless DW), Dataflow |
| **Networking Model** | Regional VPCs + zonal subnets; granular routing & Transit GW | Regional VNets + regional subnets; Hub-Spoke / vWAN | **Global VPC** (simplest cross-region routing) |
| **Learning Curve / UX** | Steeper initially due to granular controls & options | Familiar to Windows/Enterprise admins; Portal can feel complex | Cleanest UI and simpler defaults for developers |
| **IAM & Security** | **Extremely granular IAM policies + multi-account SCPs** | **Entra ID (RBAC)** seamless with corporate SSO | Resource-hierarchy IAM (Org → Folder → Project) |

---

### 3.3 Cross-Cloud Service Mapping (AWS / Azure / GCP)

Use this cheat sheet to translate equivalent services across the three major clouds:

| Category | AWS | Microsoft Azure | Google Cloud (GCP) |
|----------|-----|-----------------|--------------------|
| **Virtual Machines** | Amazon EC2 | Azure Virtual Machines | Compute Engine |
| **Serverless Functions** | AWS Lambda | Azure Functions | Cloud Run Functions |
| **Managed Kubernetes** | Amazon EKS | Azure Kubernetes Service (AKS) | Google Kubernetes Engine (GKE) |
| **Serverless Containers** | AWS Fargate / App Runner | Azure Container Apps / ACI | Cloud Run |
| **Object Storage** | Amazon S3 | Azure Blob Storage | Cloud Storage |
| **Block Storage** | Amazon EBS | Azure Managed Disks | Persistent Disk |
| **File Storage (NAS)** | Amazon EFS / FSx | Azure Files / NetApp Files | Filestore |
| **Virtual Network** | Amazon VPC | Azure Virtual Network (VNet) | Virtual Private Cloud (VPC) |
| **Load Balancing (L7 / L4)** | ALB / NLB | Application Gateway / Load Balancer | Cloud Load Balancing |
| **DNS** | Amazon Route 53 | Azure DNS | Cloud DNS |
| **CDN** | Amazon CloudFront | Azure Front Door / CDN | Cloud CDN |
| **Managed SQL** | Amazon RDS / Aurora | Azure SQL / PostgreSQL / MySQL | Cloud SQL / AlloyDB / Spanner |
| **NoSQL (Key-Value/Doc)** | Amazon DynamoDB | Azure Cosmos DB | Firestore / Bigtable |
| **Data Warehouse** | Amazon Redshift | Azure Synapse / Fabric | BigQuery |
| **Identity & Access** | AWS IAM | Microsoft Entra ID + RBAC | Cloud IAM |
| **Message Queue** | Amazon SQS | Azure Queue Storage / Service Bus | Cloud Tasks / Pub/Sub |
| **Pub/Sub & Events** | Amazon SNS / EventBridge | Event Grid / Service Bus | Pub/Sub / Eventarc |
| **Infrastructure as Code** | AWS CloudFormation / CDK | ARM / Bicep | Cloud Deployment Manager / Config Connector |
| **Monitoring & Logs** | Amazon CloudWatch | Azure Monitor / Log Analytics | Cloud Monitoring / Cloud Logging |
| **Generative AI Platform** | Amazon Bedrock | Azure AI Foundry (OpenAI Service) | Vertex AI |

---

### 3.4 When to Choose AWS vs Azure vs GCP

- **Choose AWS when:**
  - You want the **broadest set of mature services**, deepest third-party ecosystem, and largest global talent pool.
  - You are building scalable SaaS, microservices, serverless, or multi-account enterprise architectures.
  - Price-performance via **Graviton**, **Spot + Karpenter**, or **Savings Plans** is a priority.
  - You need strict **multi-account isolation** and fine-grained IAM control.

- **Choose Azure when:**
  - Your organization is heavily invested in **Microsoft 365, Windows Server, SQL Server, .NET, and Entra ID (Active Directory)** and benefits from Azure Hybrid Benefit licensing.

- **Choose GCP when:**
  - Your primary focus is **BigQuery data warehousing**, **Kubernetes-first engineering (GKE)**, **Cloud Run** simplicity, or **TPU-accelerated AI/ML**.

---

## 4. Reference Architecture on AWS

A classic, production-ready **3-tier highly available web application** on AWS:

```
                         [ End Users ]
                               |
                      [ Amazon Route 53 ]  (DNS)
                               |
                      [ Amazon CloudFront ] + [ AWS WAF ]  (CDN & Security)
                               |
+----------------------------- AWS Region (VPC: 10.0.0.0/16) -----------------------------+
|                                                                                         |
|  [ Public Subnets (AZ1 & AZ2) ]                                                         |
|     +-- Application Load Balancer (ALB) + NAT Gateway                                   |
|            |                                                                            |
|  [ Private App Subnets (AZ1 & AZ2) ]                                                    |
|     +-- Auto Scaling Group: EC2 / ECS Fargate  <--->  [ Amazon S3 ] (via VPC Endpoint)  |
|            |                                                                            |
|  [ Private DB Subnets (AZ1 & AZ2) ]                                                     |
|     +-- Amazon Aurora / RDS (Primary in AZ1  <==sync==>  Standby in AZ2)                |
|                                                                                         |
|  Observability & Security: [ IAM ]  [ KMS ]  [ Secrets Manager ]  [ CloudWatch ]        |
+-----------------------------------------------------------------------------------------+
```

**Why this works:**
- **High Availability:** Deployed across 2+ Availability Zones so losing an entire data center does not take the app down.
- **Security:** App servers and databases sit in **private subnets** with no public IPs; only the ALB faces the internet (protected by CloudFront + WAF).
- **Least Privilege & Zero Hardcoded Secrets:** EC2/ECS uses **IAM Roles** to access S3 and **Secrets Manager** for DB credentials.

---

## 5. Quick Glossary

| Term | Meaning |
|------|---------|
| **Region** | A physical geographic location around the world where AWS clusters data centers |
| **Availability Zone (AZ)** | One or more discrete data centers within a Region with isolated power and networking |
| **VPC** | Virtual Private Cloud — your logically isolated virtual network inside AWS |
| **Security Group** | Stateful virtual firewall attached to an EC2/ENI/RDS resource (allow rules only) |
| **NACL** | Network ACL — stateless subnet-level firewall supporting both allow and deny rules |
| **IAM Role** | Temporary credential identity assumed by users, applications, or AWS services |
| **S3 Bucket** | Top-level container for storing objects (files) in Amazon S3 |
| **AMI** | Amazon Machine Image — template (OS + software) used to launch EC2 instances |
| **ARN** | Amazon Resource Name — unique identifier for any AWS resource (`arn:aws:service:region:account:resource`) |
| **Multi-AZ** | Deploying resources across multiple Availability Zones for high availability |

---

## 6. Hands-on Service Guides for Interns

Explore each service folder for analogies, organizational use cases, real examples, and 2–3 hands-on CLI lab practices:

| Category | Service | Guide | Labs Included |
|----------|---------|-------|---------------|
| **Compute** | **Amazon EC2** | [`EC2/README.md`](EC2/README.md) | Web Server + User Data, SSM Session Manager (No SSH!), EBS Volume & Snapshot |
| **Compute** | **AWS Lambda** | [`lambda/README.md`](lambda/README.md) | Python Lambda & Function URL, EventBridge Schedule, S3 Event Trigger |
| **Networking** | **Amazon VPC** | [`VPC/README.md`](VPC/README.md) | Custom VPC + Subnets + IGW, Route Tables & SG Chaining, Free S3 Gateway Endpoint |
| **Networking** | **Amazon Route 53** | [`Route53/README.md`](Route53/README.md) | Private Hosted Zone, Weighted Canary Routing & Health Checks |
| **Networking** | **Amazon CloudFront** | [`CloudFront/README.md`](CloudFront/README.md) | Private S3 + CloudFront OAC CDN, Cache Invalidation |
| **Storage** | **Amazon S3** | [`S3/README.md`](S3/README.md) | Private Bucket & Pre-signed URLs, Versioning & Lifecycle, Static Website Hosting |
| **Databases** | **Amazon RDS** | [`RDS/README.md`](RDS/README.md) | Free-Tier PostgreSQL Instance, Manual Snapshot & PITR Window |
| **Databases** | **Amazon DynamoDB** | [`DynamoDB/README.md`](DynamoDB/README.md) | Serverless Table & `Query`, Global Secondary Index (GSI), TTL Expiration |
| **Migration** | **AWS DMS** | [`DMS/README.md`](DMS/README.md) | DMS Subnet Group & S3 Parquet Endpoint, Table Mappings & Transformation Rules |
| **Security** | **AWS IAM** | [`IAM/README.md`](IAM/README.md) | Users/Groups, Custom JSON Policy & Simulator, IAM Roles & STS |
| **Security** | **AWS KMS** | [`KMS/README.md`](KMS/README.md) | Customer Managed Key & Rotation, Encrypt/Decrypt CLI, S3 SSE-KMS |
| **Security** | **AWS ACM** | [`ACM/README.md`](ACM/README.md) | Public Cert & DNS Validation Inspection, Self-Signed Dev Cert Import |
| **Messaging** | **Amazon SNS** | [`SNS/README.md`](SNS/README.md) | Email Alerts, SNS → SQS Fan-Out, Subscription Filter Policies |
| **Messaging** | **Amazon SQS** | [`SQS/README.md`](SQS/README.md) | Standard Queue Lifecycle, Dead-Letter Queue (DLQ), FIFO Deduplication |
| **Messaging** | **Amazon EventBridge** | [`EventBridge/README.md`](EventBridge/README.md) | Custom Bus & Numeric JSON Filter, AWS State Rule, Time-Zone Scheduler |
| **DevOps / IaC** | **AWS CloudFormation** | [`CloudFormation/README.md`](CloudFormation/README.md) | Parameterized YAML Stack, Change Sets & Drift Detection |
| **DevOps / Tooling** | **AWS CLI** | [`AWS-CLI/README.md`](AWS-CLI/README.md) | Named Profiles & Formats, JMESPath `--query` & `--filters`, `--dry-run` & `s3 sync` |
| **Observability** | **Amazon CloudWatch** | [`CloudWatch/README.md`](CloudWatch/README.md) | Custom Metrics & Alarms, Logs Insights Queries, JSON Dashboards |
| **Governance** | **AWS CloudTrail** | [`CloudTrail/README.md`](CloudTrail/README.md) | `lookup-events` Forensics, Multi-Region S3 Audit Trail with Validation |

---

## 7. Manual Console Creation Add-on Guide

Want to create these services **manually by clicking in the AWS Management Console** before automating with AWS CLI? See [`CONSOLE-MANUAL-GUIDE.md`](CONSOLE-MANUAL-GUIDE.md) for exact Console paths, step-by-step field values, and visual examples for every service above.

---

### Further Reading
- AWS Official Documentation: <https://docs.aws.amazon.com/>
- AWS Well-Architected Framework: <https://aws.amazon.com/architecture/well-architected/>
- AWS Global Infrastructure: <https://aws.amazon.com/about-aws/global-infrastructure/>
- AWS Free Tier: <https://aws.amazon.com/free/>
