# Amazon Route 53 – Hands-on Guide for Interns

> **Goal:** Understand cloud DNS in AWS. Learn Hosted Zones (Public vs Private), DNS Record Types (`A`, `CNAME`, `ALIAS`), Routing Policies (Simple, Weighted, Latency, Failover), and Health Checks through organizational examples and 2 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (2 Practices)](#5-hands-on-labs-2-practices)
   - [Lab 1 – Create a Private Hosted Zone & Resolve Internal Service Names in Your VPC](#lab-1--create-a-private-hosted-zone--resolve-internal-service-names-in-your-vpc)
   - [Lab 2 – Create a Weighted Routing Policy & Route 53 Health Check](#lab-2--create-a-weighted-routing-policy--route-53-health-check)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon Route 53 as the **global phonebook and traffic GPS of the internet**:

| Real World | Amazon Route 53 |
|------------|-----------------|
| Buying a company name (`acme.com`) | **Domain Registration** |
| Company's public phonebook vs internal office extension directory | **Public vs Private Hosted Zone** |
| `api.acme.com -> 54.12.34.56` | **`A` Record** |
| `acme.com -> my-alb-123.elb.amazonaws.com` (works at root apex!) | **`ALIAS` Record** (AWS superpower!) |
| Sending 90% of callers to v1 and 10% to v2 | **Weighted Routing** |
| Checking if the store is open before sending customers there | **Route 53 Health Checks** |

```
  User types: https://app.company.com
                    |
             [ Amazon Route 53 ]
        (100% Availability SLA!)
         /                      \
  (Healthy: 90% traffic)   (Unhealthy -> auto-skip!)
        v                        v
  [ Region: us-east-1 ]    [ Region: eu-west-1 ]
   (ALB / CloudFront)       (Disaster Recovery ALB)
```

> **Say it simply:** *Route 53 translates human domain names (`app.company.com`) into IP addresses or AWS resources, monitors if your apps are healthy, and smartly routes users to the fastest or healthiest region.* *(Why "53"? Standard DNS uses TCP/UDP port **53**!)*

---

## 2. Core Concepts

- **Hosted Zones:**
  - **Public Hosted Zone:** Answers DNS queries from the public internet (e.g., `company.com`).
  - **Private Hosted Zone:** Only resolves inside your selected **Amazon VPCs** (e.g., `db.internal.company` → `10.0.2.15`), invisible to the outside internet!
- **Key Record Types:**
  - **`A` / `AAAA`:** Maps domain to IPv4 / IPv6 address.
  - **`CNAME`:** Maps subdomain (`www.company.com`) to another hostname. **Cannot** be used on the zone apex/root (`company.com`)!
  - **`ALIAS` (Route 53 special record):** Maps **even the root domain** (`company.com`) directly to an AWS resource (ALB, CloudFront, S3 website, API Gateway). Free of per-query charges when pointing to AWS resources, and auto-updates if AWS changes the ALB's underlying IPs!
- **Routing Policies:**
  - **Simple:** Standard single record (or random multi-value).
  - **Weighted:** Split traffic by percentage (e.g., 90% old app, 10% canary release).
  - **Latency:** Routes users to the AWS Region with the lowest network latency for them.
  - **Failover (Active-Passive):** Sends 100% to Primary; automatically switches to Secondary if Health Check fails.
  - **Geolocation / Geoproximity:** Route based on user's country/continent (for localized content or compliance).
- **Health Checks:** Automated probes from global Route 53 checkers (`HTTP`/`HTTPS`/`TCP`). If an endpoint fails `N` consecutive checks, Route 53 stops returning its IP!

---

## 3. Real-World Organization Use Cases & Examples

1. **Zero-Pain Microservice Discovery (Private Hosted Zone)**
   - *Scenario:* Hardcoding private IPs like `10.0.3.42` for your Postgres/Redis servers breaks whenever an instance is replaced.
   - *Solution:* Create a Private Hosted Zone `corp.internal` linked to your VPC and point `orders-db.corp.internal` to the database endpoint.
2. **Safe Canary / Blue-Green Releases (Weighted Routing)**
   - *Scenario:* Rolling out a brand-new checkout UI to 1 million users at once is risky.
   - *Solution:* Use Route 53 Weighted records: `95%` to `v1` ALB and `5%` to `v2` ALB. Monitor CloudWatch errors, then shift to `100%`!
3. **Multi-Region Disaster Recovery (Failover Routing + Health Checks)**
   - *Scenario:* Primary app runs in `us-east-1`; warm standby runs in `us-west-2`.
   - *Solution:* Route 53 Health Check monitors `us-east-1` `/health`. If `us-east-1` goes down, Route 53 automatically fails over DNS to `us-west-2` within ~60 seconds.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- Note: **A Hosted Zone costs $0.50/month** (prorated—if deleted right after the lab, cost is < $0.01!). No real domain purchase is required for these labs because Lab 1 uses a **Private Hosted Zone**!

---

## 5. Hands-on Labs (2 Practices)

### Lab 1 – Create a Private Hosted Zone & Resolve Internal Service Names in Your VPC

**Objective:** Create a Private Hosted Zone (`intern.internal`) attached to your default VPC and add internal `A` records for `web.intern.internal` and `db.intern.internal`.

```bash
REGION=${AWS_DEFAULT_REGION:-us-east-1}

# 1) Find your default VPC ID
VPC_ID=$(aws ec2 describe-vpcs --filters "Name=isDefault,Values=true" --query "Vpcs[0].VpcId" --output text)
echo "Using VPC: $VPC_ID in $REGION"

# 2) Create a Private Hosted Zone
CALLER_REF="intern-phz-$(date +%s)"
ZONE_ID=$(aws route53 create-hosted-zone \
  --name "intern.internal" \
  --vpc "VPCRegion=$REGION,VPCId=$VPC_ID" \
  --caller-reference "$CALLER_REF" \
  --hosted-zone-config "Comment=Intern Training Private Zone,PrivateZone=true" \
  --query "HostedZone.Id" --output text | sed 's|/hostedzone/||')

echo "Created Private Hosted Zone ID: $ZONE_ID"

# 3) Add internal A records (web -> 10.0.1.10, db -> 10.0.2.20)
cat > phz-records.json <<'EOF'
{
  "Comment": "Add internal service DNS records",
  "Changes": [
    {
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "web.intern.internal",
        "Type": "A",
        "TTL": 60,
        "ResourceRecords": [{ "Value": "10.0.1.10" }]
      }
    },
    {
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "db.intern.internal",
        "Type": "A",
        "TTL": 60,
        "ResourceRecords": [{ "Value": "10.0.2.20" }]
      }
    }
  ]
}
EOF

aws route53 change-resource-record-sets \
  --hosted-zone-id "$ZONE_ID" \
  --change-batch file://phz-records.json

# 4) List all records in our zone
aws route53 list-resource-record-sets \
  --hosted-zone-id "$ZONE_ID" \
  --query "ResourceRecordSets[].{Name:Name, Type:Type, TTL:TTL, Value:ResourceRecords[0].Value}" \
  --output table
```

**Explain it:** If someone on the public internet runs `nslookup db.intern.internal`, will it resolve to `10.0.2.20`? *(No! Private Hosted Zones only answer DNS queries originating inside the associated VPCs.)*

---

### Lab 2 – Create a Weighted Routing Policy & Route 53 Health Check

**Objective:** Configure a Canary Weighted Routing Policy (`80%` to `v1`, `20%` to `v2`) for `api.intern.internal` and create a Route 53 Health Check.

```bash
# 1) Create a Route 53 Health Check (monitoring a public HTTPS endpoint like example.com)
HC_ID=$(aws route53 create-health-check \
  --caller-reference "intern-hc-$(date +%s)" \
  --health-check-config '{
    "Type": "HTTPS",
    "FullyQualifiedDomainName": "example.com",
    "Port": 443,
    "ResourcePath": "/",
    "RequestInterval": 30,
    "FailureThreshold": 3
  }' \
  --query "HealthCheck.Id" --output text)

echo "Created Health Check ID: $HC_ID"

# 2) Create Weighted A records (80% v1, 20% v2)
cat > weighted-records.json <<EOF
{
  "Comment": "Canary weighted routing 80/20",
  "Changes": [
    {
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "api.intern.internal",
        "Type": "A",
        "SetIdentifier": "api-v1-primary",
        "Weight": 80,
        "TTL": 60,
        "ResourceRecords": [{ "Value": "10.0.1.101" }]
      }
    },
    {
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "api.intern.internal",
        "Type": "A",
        "SetIdentifier": "api-v2-canary",
        "Weight": 20,
        "TTL": 60,
        "ResourceRecords": [{ "Value": "10.0.1.202" }]
      }
    }
  ]
}
EOF

aws route53 change-resource-record-sets \
  --hosted-zone-id "$ZONE_ID" \
  --change-batch file://weighted-records.json

# 3) Verify Weighted records and Health Check status
aws route53 list-resource-record-sets \
  --hosted-zone-id "$ZONE_ID" \
  --query "ResourceRecordSets[?Name=='api.intern.internal.'].{Id:SetIdentifier, Weight:Weight, IP:ResourceRecords[0].Value}" \
  --output table

aws route53 get-health-check-status --health-check-id "$HC_ID" \
  --query "HealthCheckObservations[0:3].{Region:Region, Status:StatusReport.Status}" \
  --output table
```

---

## 6. Cleanup

> **Important:** Delete all custom record sets (`A`, `CNAME`, etc.) *before* deleting the Hosted Zone, otherwise AWS rejects `delete-hosted-zone`.

```bash
# 1) Remove the records we created (keep default NS and SOA records)
sed 's/"UPSERT"/"DELETE"/g' phz-records.json > del1.json
sed 's/"UPSERT"/"DELETE"/g' weighted-records.json > del2.json

aws route53 change-resource-record-sets --hosted-zone-id "$ZONE_ID" --change-batch file://del1.json
aws route53 change-resource-record-sets --hosted-zone-id "$ZONE_ID" --change-batch file://del2.json

# 2) Delete Hosted Zone and Health Check
aws route53 delete-hosted-zone --id "$ZONE_ID"
aws route53 delete-health-check --health-check-id "$HC_ID"

rm -f phz-records.json weighted-records.json del1.json del2.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** **$0.50/month per Hosted Zone** + $0.40 per million queries (`ALIAS` queries to AWS resources are free!). Health Checks cost **$0.50/month** for AWS endpoints ($0.75/month for external endpoints).
- **Common Mistakes:**
  1. Trying to create a `CNAME` record at the root domain (`company.com`) instead of using a Route 53 **`ALIAS`** record.
  2. Setting very high DNS **TTL** (like `86400` seconds = 24 hours) before a migration or failover — clients cache old IPs all day! Lower TTL to `60` seconds before cutovers.
  3. Attaching a Private Hosted Zone to a VPC where `enableDnsHostnames` / `enableDnsSupport` is turned off.

---

## 8. Quick Quiz

1. Why is Amazon Route 53 named "53"? *(DNS operates on TCP/UDP port 53.)*
2. What is the difference between a `CNAME` record and a Route 53 `ALIAS` record? *(`ALIAS` works at the zone apex/root domain like `example.com`, points directly to AWS resources like ALB/CloudFront/S3, and incurs no query charge for AWS targets; `CNAME` only works on subdomains.)*
3. Which routing policy would you use for a 90/10 canary deployment? *(Weighted routing policy.)*
4. How do you keep internal database DNS names invisible to the public internet? *(Use a Route 53 Private Hosted Zone associated with your VPC.)*
