# Amazon VPC (Virtual Private Cloud) – Hands-on Guide for Interns

> **Goal:** Master cloud networking in AWS! Learn CIDR planning, Public vs Private Subnets, Internet Gateways, NAT Gateways, Route Tables, Security Groups vs NACLs, and VPC Endpoints through 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Build a Custom VPC with Public & Private Subnets + Internet Gateway](#lab-1--build-a-custom-vpc-with-public--private-subnets--internet-gateway)
   - [Lab 2 – Configure Route Tables & Compare Security Groups vs NACLs](#lab-2--configure-route-tables--compare-security-groups-vs-nacls)
   - [Lab 3 – Create a Free S3 Gateway VPC Endpoint (Private S3 Traffic Without Internet!)](#lab-3--create-a-free-s3-gateway-vpc-endpoint-private-s3-traffic-without-internet)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon VPC as **your organization's private gated office campus**:

| Real World | Amazon VPC |
|------------|------------|
| The entire fenced campus land (`10.0.0.0/16`) | **VPC (Virtual Private Cloud)** |
| Individual buildings inside the campus | **Subnets** (Public vs Private) |
| The main highway gate connecting campus to the city | **Internet Gateway (IGW)** |
| One-way mailroom so private staff can fetch packages outside without letting strangers in | **NAT Gateway** |
| Road signs at each building intersection | **Route Tables** |
| Security guard at the campus perimeter gate | **Network ACL (NACL)** (Stateless) |
| Keycard lock on each individual office door | **Security Group** (Stateful) |
| Private underground tunnel straight to the S3 warehouse | **VPC Gateway Endpoint** |

```
                          INTERNET
                              |
                    [ Internet Gateway (IGW) ]
                              |
+------------------------ VPC: 10.20.0.0/16 ------------------------+
|                                                                   |
|  +-- Public Subnet (10.20.1.0/24) ---+                            |
|  |  Route: 0.0.0.0/0 -> IGW          |                            |
|  |  [ ALB ]   [ NAT Gateway ]        |                            |
|  +-----------------|-----------------+                            |
|                    |                                              |
|  +-- Private Subnet (10.20.2.0/24) --+                            |
|  |  Route: 0.0.0.0/0 -> NAT GW       |                            |
|  |  Route: S3 Prefix -> S3 Endpoint  |====> [ Amazon S3 ]         |
|  |  [ App EC2 ]   [ RDS Database ]   |   (Private AWS Backbone)   |
|  +-----------------------------------+                            |
+-------------------------------------------------------------------+
```

> **Say it simply:** *A VPC is your isolated private network inside AWS. **Public Subnets** have a route to an Internet Gateway; **Private Subnets** do not.*

---

## 2. Core Concepts

- **VPC & CIDR:** A VPC spans **one AWS Region** and all its Availability Zones. Choose a non-overlapping RFC 1918 CIDR block (e.g., `10.0.0.0/16` = 65,536 IPs).
- **Subnets:** Unlike Azure VNets (where subnets span zones), an **AWS Subnet lives inside ONE Availability Zone**. AWS reserves **5 IP addresses** in every subnet (`.0` network, `.1` VPC router, `.2` DNS, `.3` future use, `.255` broadcast).
- **Public vs Private Subnet:** A subnet is "public" *only* if its Route Table has a route `0.0.0.0/0 -> Internet Gateway (igw-...)`.
- **NAT Gateway:** Lives inside a **Public Subnet** with an Elastic IP, allowing **Private Subnet** servers to make outbound internet calls (e.g., `apt update` or third-party APIs) while blocking unsolicited inbound internet connections.
- **Security Group vs Network ACL (NACL):**

| Feature | Security Group (SG) | Network ACL (NACL) |
|---------|---------------------|---------------------|
| **Scope** | Instance / ENI level | Subnet level |
| **Rules** | **Allow only** | **Allow & Explicit Deny** (numbered priority) |
| **State** | **Stateful** (return traffic auto-allowed) | **Stateless** (must allow inbound AND outbound ephemeral ports `1024-65535`) |

- **VPC Endpoints:**
  - **Gateway Endpoint (FREE!):** For **S3 and DynamoDB** — adds a route in your Route Table so private subnets reach S3/DynamoDB over the AWS backbone without a NAT Gateway!
  - **Interface Endpoint (PrivateLink):** Places an ENI with a private IP in your subnet for ~100+ AWS services (Secrets Manager, ECR, SSM, etc.).

---

## 3. Real-World Organization Use Cases & Examples

1. **Production 3-Tier Isolation (Public ALB → Private App → Private DB)**
   - *Scenario:* Security auditors forbid putting backend API servers or RDS databases on public IP addresses.
   - *Solution:* Put only the Load Balancer in Public Subnets; place EC2/ECS tasks in Private App Subnets and RDS in Private DB Subnets with Security Groups allowing traffic *only* from the preceding tier's Security Group ID!
2. **Cutting NAT Gateway Bills with S3 Gateway Endpoints**
   - *Scenario:* Analytics servers in private subnets download 50 TB/month from S3 through a NAT Gateway, costing $0.045/GB ($2,250/month) in NAT data processing fees!
   - *Solution:* Add a **free S3 Gateway Endpoint** to the private Route Table — S3 traffic bypasses the NAT Gateway completely ($0 data processing fee!).
3. **Multi-Account Hub-and-Spoke Networking (AWS Transit Gateway)**
   - *Scenario:* Organization has 30 VPCs across Dev, Prod, and Shared Services that need to communicate with on-premises offices via Direct Connect.
   - *Solution:* Connect all VPCs to a central **AWS Transit Gateway** instead of maintaining `N*(N-1)/2` VPC peering mesh connections.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Build a Custom VPC with Public & Private Subnets + Internet Gateway

**Objective:** Build a clean `10.20.0.0/16` VPC from scratch with 1 Public Subnet (`10.20.1.0/24`), 1 Private Subnet (`10.20.2.0/24`), and an Internet Gateway.

```bash
REGION=${AWS_DEFAULT_REGION:-us-east-1}
AZ1=$(aws ec2 describe-availability-zones --query "AvailabilityZones[0].ZoneName" --output text)

# 1) Create VPC with DNS hostnames enabled
VPC_ID=$(aws ec2 create-vpc --cidr-block 10.20.0.0/16 \
  --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=intern-custom-vpc}]" \
  --query Vpc.VpcId --output text)
aws ec2 modify-vpc-attribute --vpc-id "$VPC_ID" --enable-dns-hostnames '{"Value":true}'

# 2) Create Public and Private Subnets in AZ1
PUB_SUB=$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block 10.20.1.0/24 --availability-zone "$AZ1" \
  --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=intern-public-subnet}]" \
  --query Subnet.SubnetId --output text)

PRIV_SUB=$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block 10.20.2.0/24 --availability-zone "$AZ1" \
  --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=intern-private-subnet}]" \
  --query Subnet.SubnetId --output text)

# 3) Create and attach Internet Gateway (IGW)
IGW_ID=$(aws ec2 create-internet-gateway \
  --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=intern-igw}]" \
  --query InternetGateway.InternetGatewayId --output text)
aws ec2 attach-internet-gateway --vpc-id "$VPC_ID" --internet-gateway-id "$IGW_ID"

echo "VPC=$VPC_ID | Public=$PUB_SUB | Private=$PRIV_SUB | IGW=$IGW_ID"
```

---

### Lab 2 – Configure Route Tables & Inspect Security Groups vs NACLs

**Objective:** Wire up the Public Route Table (`0.0.0.0/0 -> IGW`) and Private Route Table (local-only), then test Security Group referencing (allowing DB tier access by **Security Group ID** instead of IP!).

```bash
# 1) Public Route Table -> routes 0.0.0.0/0 to Internet Gateway
PUB_RT=$(aws ec2 create-route-table --vpc-id "$VPC_ID" \
  --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=intern-public-rt}]" \
  --query RouteTable.RouteTableId --output text)
aws ec2 create-route --route-table-id "$PUB_RT" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID"
aws ec2 associate-route-table --route-table-id "$PUB_RT" --subnet-id "$PUB_SUB"

# 2) Private Route Table -> NO route to IGW (isolated!)
PRIV_RT=$(aws ec2 create-route-table --vpc-id "$VPC_ID" \
  --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=intern-private-rt}]" \
  --query RouteTable.RouteTableId --output text)
aws ec2 associate-route-table --route-table-id "$PRIV_RT" --subnet-id "$PRIV_SUB"

# 3) Security Group Chaining: App SG -> DB SG (Best Practice!)
APP_SG=$(aws ec2 create-security-group --group-name intern-app-sg --description "App tier" --vpc-id "$VPC_ID" --query GroupId --output text)
DB_SG=$(aws ec2 create-security-group --group-name intern-db-sg --description "DB tier" --vpc-id "$VPC_ID" --query GroupId --output text)

# Allow Postgres (5432) into DB_SG ONLY from instances wearing APP_SG!
aws ec2 authorize-security-group-ingress \
  --group-id "$DB_SG" --protocol tcp --port 5432 --source-group "$APP_SG"

aws ec2 describe-security-groups --group-ids "$DB_SG" \
  --query "SecurityGroups[0].IpPermissions" --output json
```

**Explain it:** Why is referencing `--source-group "$APP_SG"` better than hardcoding `10.20.2.0/24` or individual IPs? *(When Auto Scaling adds new app instances with new private IPs, `DB_SG` automatically trusts them because they belong to `APP_SG`!)*

---

### Lab 3 – Create a Free S3 Gateway VPC Endpoint (Private S3 Traffic)

**Objective:** Add an S3 Gateway Endpoint to `intern-private-rt` so instances in the private subnet can reach Amazon S3 privately at **$0 cost** without a NAT Gateway!

```bash
# 1) Create S3 Gateway Endpoint attached to the Private Route Table
VPCE_ID=$(aws ec2 create-vpc-endpoint \
  --vpc-id "$VPC_ID" \
  --service-name "com.amazonaws.${REGION}.s3" \
  --route-table-ids "$PRIV_RT" \
  --tag-specifications "ResourceType=vpc-endpoint,Tags=[{Key=Name,Value=intern-s3-endpoint}]" \
  --query VpcEndpoint.VpcEndpointId --output text)

echo "Created S3 Gateway Endpoint: $VPCE_ID"

# 2) Inspect the Private Route Table — AWS automatically injected a Prefix List route (pl-...)!
aws ec2 describe-route-tables --route-table-ids "$PRIV_RT" \
  --query "RouteTables[0].Routes[].{Dest:DestinationCidrBlock, Prefix:DestinationPrefixListId, Target:GatewayId}" \
  --output table
```

**Explain it:** Notice the route `pl-... -> vpce-...` in `intern-private-rt`. Does traffic from `10.20.2.0/24` to S3 leave AWS over the public internet? *(No — it stays completely inside the private AWS network backbone!)*

---

## 6. Cleanup

Delete resources in reverse dependency order:

```bash
aws ec2 delete-vpc-endpoints --vpc-endpoint-ids "$VPCE_ID"
sleep 5

# Disassociate custom route tables before deleting them
for RT in "$PUB_RT" "$PRIV_RT"; do
  ASSOC_ID=$(aws ec2 describe-route-tables --route-table-ids "$RT" \
    --query "RouteTables[0].Associations[?Main==\`false\`].RouteTableAssociationId" --output text)
  [ -n "$ASSOC_ID" ] && aws ec2 disassociate-route-table --association-id "$ASSOC_ID"
  aws ec2 delete-route-table --route-table-id "$RT"
done

aws ec2 delete-security-group --group-id "$DB_SG"
aws ec2 delete-security-group --group-id "$APP_SG"

aws ec2 detach-internet-gateway --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID"
aws ec2 delete-internet-gateway --internet-gateway-id "$IGW_ID"

aws ec2 delete-subnet --subnet-id "$PUB_SUB"
aws ec2 delete-subnet --subnet-id "$PRIV_SUB"
aws ec2 delete-vpc --vpc-id "$VPC_ID"
```

---

## 7. Cost & Common Mistakes

- **Cost:** VPCs, Subnets, Route Tables, Internet Gateways, Security Groups, NACLs, and **Gateway Endpoints (S3/DynamoDB)** are **100% Free**! *(NAT Gateways cost ~$32/month + per-GB data processing; Interface Endpoints cost ~$7.20/month per AZ.)*
- **Common Mistakes:**
  1. Creating a NAT Gateway for a lab and forgetting to delete it (~$1/day idle cost).
  2. Thinking a subnet is "Public" just because you named it `public-subnet` — without a `0.0.0.0/0 -> IGW` route, it has zero internet access.
  3. Overlapping VPC CIDR blocks (`10.0.0.0/16` in Dev and `10.0.0.0/16` in Prod) — VPC Peering and Transit Gateway routing fail if CIDRs overlap!

---

## 8. Quick Quiz

1. How many IP addresses does AWS reserve in every subnet? *(5 IPs.)*
2. What is the difference between a Security Group and a Network ACL? *(SG is instance-level, stateful, allow-only; NACL is subnet-level, stateless, supports allow and deny rules.)*
3. Which two AWS services support **free** Gateway VPC Endpoints? *(Amazon S3 and Amazon DynamoDB.)*
