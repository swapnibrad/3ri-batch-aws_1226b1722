# Amazon EC2 (Elastic Compute Cloud) – Hands-on Guide for Interns

> **Goal:** Understand virtual servers in AWS. Learn AMIs, Instance Types, Key Pairs, Security Groups, User Data bootstrapping, Elastic IPs, and EBS volumes through organizational use cases and 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Launch an EC2 Web Server with User Data & Security Group](#lab-1--launch-an-ec2-web-server-with-user-data--security-group)
   - [Lab 2 – Connect Without SSH Keys Using AWS Systems Manager (Session Manager)](#lab-2--connect-without-ssh-keys-using-aws-systems-manager-session-manager)
   - [Lab 3 – Create & Attach an Additional EBS Volume (Storage Expansion) + Snapshot](#lab-3--create--attach-an-additional-ebs-volume-storage-expansion--snapshot)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon EC2 as **renting customizable laptops/servers in an AWS data center**:

| Real World | Amazon EC2 |
|------------|------------|
| Choosing Windows/Linux OS template | **AMI (Amazon Machine Image)** |
| Picking CPU, RAM, and GPU specs (`t3.micro`, `c6g.large`) | **Instance Type** |
| Hard drive attached to the server | **EBS Volume** |
| Virtual firewall guarding open ports (`22`, `80`, `443`) | **Security Group** |
| Startup setup script run automatically on first boot | **User Data** |
| Fixed permanent phone number that survives reboots | **Elastic IP (EIP)** |

```
   Internet ===(Port 80/443)===> [ Security Group ] ===> [ EC2 Instance (t3.micro) ]
                                                                |           |
                                                         [ Root EBS ]  [ Extra EBS ]
                                                          (OS 8 GB)    (App Data)
```

> **Say it simply:** *EC2 gives you resizable virtual servers in minutes—you choose the OS, CPU/RAM, firewall rules, and pay only while the instance is running.*

---

## 2. Core Concepts

- **AMI (Amazon Machine Image):** Template containing the OS, packages, and app configuration (e.g., Amazon Linux 2023, Ubuntu 24.04). You can also bake your own **Golden AMI** with pre-installed tools.
- **Instance Families:**
  - **T-family (`t3`, `t4g`):** Burstable general-purpose (great for dev, labs, low-traffic APIs).
  - **M-family (`m6i`, `m7g`):** Balanced CPU/memory (production web apps).
  - **C-family (`c6i`, `c7g`):** Compute-optimized (video encoding, gaming, heavy APIs).
  - **R-family (`r6i`):** Memory-optimized (in-memory caches, large DBs).
  - **G / P-family:** GPU instances (AI/ML training, graphics).
  - *(Pro tip: `g` suffix like `t4g`, `m7g` = **AWS Graviton ARM64**, up to ~40% better price-performance!)*
- **Security Groups:** Stateful virtual firewalls attached to instances. **Allow rules only** (everything else is denied by default). If inbound port `80` is allowed, outbound response traffic is automatically allowed.
- **Purchasing Options:** On-Demand (flexible), Savings Plans / Reserved (1–3 yr commitment, ~72% off), Spot Instances (spare capacity, up to 90% off, 2-min interruption notice).
- **Instance Metadata Service (IMDSv2):** Local endpoint `http://169.254.169.254/latest/meta-data/` inside EC2 returning instance IP, AZ, and temporary IAM Role credentials.

---

## 3. Real-World Organization Use Cases & Examples

1. **Hosting Legacy / Monolith Apps & Custom Runtimes**
   - *Scenario:* An internal Java/Spring or Python monolith requires full Linux OS control, custom system libraries, or persistent local sockets.
   - *Solution:* Run behind an Application Load Balancer inside an **Auto Scaling Group** across 2+ AZs.
2. **CI/CD Build Runners & Batch Processing (Spot Instances)**
   - *Scenario:* Nightly Docker image builds or data crunching jobs need 16 vCPUs for 2 hours.
   - *Solution:* Launch **EC2 Spot Instances** at ~70–90% discount and terminate automatically when finished.
3. **Zero-SSH Bastionless Admin Access (SSM Session Manager)**
   - *Scenario:* Opening port `22` to the internet and managing `.pem` SSH keys for 50 interns is a huge security risk.
   - *Solution:* Attach `AmazonSSMManagedInstanceCore` IAM Role to EC2 and connect straight from AWS Console/CLI without opening port 22 or assigning a Public IP!

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- Default VPC & default subnet present in your region (standard on new AWS accounts).

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Launch an EC2 Web Server with User Data & Security Group

**Objective:** Launch an Amazon Linux 2023 `t3.micro` (or `t2.micro`) instance that automatically installs NGINX on boot via **User Data**, protected by a Security Group allowing HTTP (`80`).

```bash
REGION=${AWS_DEFAULT_REGION:-us-east-1}

# 1) Find latest Amazon Linux 2023 AMI ID automatically via SSM Parameter Store
AMI_ID=$(aws ssm get-parameter \
  --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query Parameter.Value --output text)
echo "Using AMI: $AMI_ID"

# 2) Create a Security Group allowing HTTP (80) from anywhere
VPC_ID=$(aws ec2 describe-vpcs --filters "Name=isDefault,Values=true" --query "Vpcs[0].VpcId" --output text)
SG_ID=$(aws ec2 create-security-group \
  --group-name "intern-web-sg-$RANDOM" \
  --description "Allow HTTP for Intern EC2 Lab" \
  --vpc-id "$VPC_ID" \
  --query GroupId --output text)

aws ec2 authorize-security-group-ingress \
  --group-id "$SG_ID" --protocol tcp --port 80 --cidr 0.0.0.0/0

# 3) Write User Data script (runs as root on first boot)
cat > user-data.sh <<'EOF'
#!/bin/bash
dnf install -y nginx
systemctl enable --now nginx
TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
AZ=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" -s http://169.254.169.254/latest/meta-data/placement/availability-zone)
echo "<h1>Hello from EC2!</h1><p>Running in Availability Zone: $AZ</p>" > /usr/share/nginx/html/index.html
EOF

# 4) Launch EC2 instance (use t3.micro or t2.micro depending on Free Tier in your region)
INSTANCE_ID=$(aws ec2 run-instances \
  --image-id "$AMI_ID" \
  --instance-type t3.micro \
  --security-group-ids "$SG_ID" \
  --user-data file://user-data.sh \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=intern-web-demo}]" \
  --query "Instances[0].InstanceId" --output text)

echo "Launched Instance: $INSTANCE_ID. Waiting until running..."
aws ec2 wait instance-running --instance-ids "$INSTANCE_ID"

PUBLIC_IP=$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" \
  --query "Reservations[0].Instances[0].PublicIpAddress" --output text)
echo "Web Server URL: http://$PUBLIC_IP"

sleep 45
curl -s "http://$PUBLIC_IP"
```

**Explain it:** Why did `user-data.sh` fetch a `TOKEN` first before querying `169.254.169.254`? *(Amazon Linux 2023 enforces **IMDSv2**, which requires a session token to protect against SSRF vulnerabilities.)*

---

### Lab 2 – Connect Without SSH Keys Using AWS Systems Manager (Session Manager)

**Objective:** Attach an IAM Instance Profile (`AmazonSSMManagedInstanceCore`) to our EC2 instance so admins can open a terminal without opening port `22` or creating `.pem` keys!

```bash
# 1) Create IAM Role & Instance Profile for SSM
cat > ec2-trust.json <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Service": "ec2.amazonaws.com" },
    "Action": "sts:AssumeRole"
  }]
}
EOF

aws iam create-role --role-name InternEC2SSMRole --assume-role-policy-document file://ec2-trust.json
aws iam attach-role-policy --role-name InternEC2SSMRole \
  --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore

aws iam create-instance-profile --instance-profile-name InternEC2SSMProfile
aws iam add-role-to-instance-profile --instance-profile-name InternEC2SSMProfile --role-name InternEC2SSMRole
sleep 10

# 2) Associate Instance Profile to our running EC2 instance
aws ec2 associate-iam-instance-profile \
  --instance-id "$INSTANCE_ID" \
  --iam-instance-profile Name=InternEC2SSMProfile

echo "Wait ~60s for SSM Agent to register, then verify Online status:"
sleep 60
aws ssm describe-instance-information \
  --filters "Key=InstanceIds,Values=$INSTANCE_ID" \
  --query "InstanceInformationList[].{ID:InstanceId, Ping:PingStatus, OS:PlatformName}" \
  --output table

# 3) Run a remote shell command via SSM (zero SSH keys, port 22 stays CLOSED!)
CMD_ID=$(aws ssm send-command \
  --instance-ids "$INSTANCE_ID" \
  --document-name "AWS-RunShellScript" \
  --parameters 'commands=["uptime","df -h /"]' \
  --query "Command.CommandId" --output text)

sleep 5
aws ssm get-command-invocation --command-id "$CMD_ID" --instance-id "$INSTANCE_ID" \
  --query "StandardOutputContent" --output text
```

---

### Lab 3 – Create & Attach an Additional EBS Volume + Take a Snapshot

**Objective:** Simulate expanding server storage by creating a `2 GiB` GP3 EBS volume in the **same Availability Zone** as your EC2 instance, attaching it, and taking an EBS Snapshot.

```bash
# 1) Check the instance's Availability Zone (EBS volumes MUST be in the same AZ!)
AZ=$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" \
  --query "Reservations[0].Instances[0].Placement.AvailabilityZone" --output text)
echo "Instance AZ: $AZ"

# 2) Create a 2 GiB gp3 EBS volume
VOL_ID=$(aws ec2 create-volume \
  --availability-zone "$AZ" \
  --size 2 \
  --volume-type gp3 \
  --tag-specifications "ResourceType=volume,Tags=[{Key=Name,Value=intern-extra-disk}]" \
  --query VolumeId --output text)

aws ec2 wait volume-available --volume-ids "$VOL_ID"

# 3) Attach the volume to our EC2 instance as /dev/sdf
aws ec2 attach-volume --volume-id "$VOL_ID" --instance-id "$INSTANCE_ID" --device /dev/sdf
aws ec2 wait volume-in-use --volume-ids "$VOL_ID"
echo "Attached $VOL_ID to $INSTANCE_ID!"

# 4) Take an incremental backup Snapshot (stored in S3 automatically by AWS)
SNAP_ID=$(aws ec2 create-snapshot \
  --volume-id "$VOL_ID" \
  --description "Intern lab backup snapshot" \
  --query SnapshotId --output text)

aws ec2 wait snapshot-completed --snapshot-ids "$SNAP_ID"
echo "Snapshot completed: $SNAP_ID"
```

---

## 6. Cleanup

> **Do not skip this!** Running EC2 instances and unattached EBS volumes/snapshots incur hourly/monthly charges.

```bash
aws ec2 detach-volume --volume-id "$VOL_ID" --force
aws ec2 wait volume-available --volume-ids "$VOL_ID"
aws ec2 delete-volume --volume-id "$VOL_ID"
aws ec2 delete-snapshot --snapshot-id "$SNAP_ID"

aws ec2 terminate-instances --instance-ids "$INSTANCE_ID"
aws ec2 wait instance-terminated --instance-ids "$INSTANCE_ID"

aws ec2 delete-security-group --group-id "$SG_ID"

aws iam remove-role-from-instance-profile --instance-profile-name InternEC2SSMProfile --role-name InternEC2SSMRole
aws iam delete-instance-profile --instance-profile-name InternEC2SSMProfile
aws iam detach-role-policy --role-name InternEC2SSMRole --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore
aws iam delete-role --role-name InternEC2SSMRole

rm -f user-data.sh ec2-trust.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** Free Tier includes **750 hours/month of `t2.micro` or `t3.micro`** (in eligible regions) + **30 GB EBS** for 12 months. Stopping an instance stops compute billing, **but EBS volumes still cost money until deleted!**
- **Common Mistakes:**
  1. Opening SSH port `22` to `0.0.0.0/0` (bots brute-force within minutes — use **SSM Session Manager** instead!).
  2. Creating an EBS volume in `us-east-1b` when the EC2 instance is in `us-east-1a` (EBS is AZ-scoped!).
  3. Allocating an Elastic IP and leaving it unattached (AWS charges hourly for **unused/unassociated** Elastic IPs and public IPv4 addresses!).

---

## 8. Quick Quiz

1. Is an EBS volume regional or tied to a single Availability Zone? *(Tied to a single Availability Zone.)*
2. Are EC2 Security Groups stateful or stateless? *(Stateful — return traffic is automatically allowed.)*
3. How can you access an EC2 terminal securely without opening port 22 or managing SSH `.pem` keys? *(Use AWS Systems Manager Session Manager with an IAM Instance Profile.)*
