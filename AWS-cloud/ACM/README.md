# AWS Certificate Manager (ACM) – Hands-on Guide for Interns

> **Goal:** Understand SSL/TLS certificates in AWS. Learn how ACM issues, validates (DNS vs Email), and auto-renews free public HTTPS certificates for Load Balancers, CloudFront, and API Gateway—plus private certificates—with 2 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (2 Practices)](#5-hands-on-labs-2-practices)
   - [Lab 1 – Request a Public SSL/TLS Certificate & Inspect DNS Validation Records](#lab-1--request-a-public-ssltls-certificate--inspect-dns-validation-records)
   - [Lab 2 – Generate & Import a Self-Signed Certificate into ACM (For Dev/Testing)](#lab-2--generate--import-a-self-signed-certificate-into-acm-for-devtesting)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of ACM as an **automated, free digital passport office for your websites**:

| Real World | AWS ACM |
|------------|---------|
| Proving you own your website so browsers show the padlock | **Public SSL/TLS Certificate** |
| Checking your passport office records automatically before renewal | **DNS Validation (CNAME)** |
| Passport auto-renewing before it expires—no human intervention | **Managed Auto-Renewal** |
| Installing the passport scanner at the airport gate (not in every office desk) | **TLS Termination at ALB / CloudFront / API Gateway** |

```
  User Browser ===(HTTPS / TLS 1.3)===> [ ALB or CloudFront ] ===(HTTP/HTTPS)===> [ EC2 / ECS / S3 ]
                                                  ^
                                                  | attaches free cert
                                            [ AWS ACM ]
                                   (Auto-renews via Route 53 DNS!)
```

> **Say it simply:** *ACM gives you **free**, auto-renewing HTTPS certificates for your AWS Load Balancers, CloudFront CDNs, and API Gateways—so your site never goes down from an expired SSL certificate.*

---

## 2. Core Concepts

- **Free Public Certificates:** Public TLS certificates issued by ACM for integrated AWS services (ALB, NLB, CloudFront, API Gateway, App Runner) cost **$0**.
- **Cannot Export Public Certs:** For security, you **cannot download** the private key of an ACM-issued public certificate onto an EC2 server or laptop. Instead, attach it to an **ALB, CloudFront, or API Gateway** in front of your compute!
- **Validation Methods:**
  - **DNS Validation (Recommended):** You add a CNAME record provided by ACM to your DNS (one-click if using Route 53). ACM automatically renews the cert forever as long as the CNAME stays in place.
  - **Email Validation:** Sends approval emails to domain admin addresses (requires manual clicks on renewal—avoid in production).
- **Important Region Rule:**
  - For **ALB / Regional API Gateway:** Request the certificate in the **same AWS Region** as the ALB.
  - For **Amazon CloudFront:** Certificate **MUST be requested in `us-east-1` (N. Virginia)** regardless of where your users or origin servers live!
- **ACM Private CA (Certificate Authority):** Paid service (~$400/month per CA) for issuing internal mTLS certificates for private microservices or IoT devices.

---

## 3. Real-World Organization Use Cases & Examples

1. **Zero-Downtime HTTPS for Company Web Apps (`*.company.com`)**
   - *Scenario:* Manually renewing SSL certs every 90 days on NGINX servers leads to outages when someone forgets.
   - *Solution:* Request a wildcard ACM certificate (`*.company.com`) with DNS validation in Route 53 and attach it to the Application Load Balancer. AWS handles renewal automatically before expiry.
2. **Custom HTTPS Domain for S3 Static Sites & APIs**
   - *Scenario:* Marketing wants `https://docs.company.com` instead of an ugly S3/CloudFront URL.
   - *Solution:* Issue an ACM cert in `us-east-1` for `docs.company.com` and attach it to the CloudFront distribution.
3. **Importing Third-Party / Internal Dev Certificates**
   - *Scenario:* A legacy team bought an Extended Validation (EV) cert from DigiCert, or needs a dev test cert attached to an ALB temporarily without owning a public domain yet.
   - *Solution:* Import the certificate + private key + chain into ACM (`aws acm import-certificate`). *(Note: imported certs do not auto-renew in ACM; you must re-import before expiry.)*

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- `openssl` installed (pre-installed in CloudShell / Linux / macOS) for Lab 2.

---

## 5. Hands-on Labs (2 Practices)

### Lab 1 – Request a Public SSL/TLS Certificate & Inspect DNS Validation Records

**Objective:** Request a public wildcard + root certificate (`*.intern-demo.example.com` and `intern-demo.example.com`) using DNS validation, and inspect the exact CNAME record ACM asks you to add to Route 53. *(Note: Without owning the domain, the cert remains in `PENDING_VALIDATION` until deleted—which is totally free and safe for learning!)*

```bash
DOMAIN="intern-demo-example.com"

# 1) Request a public certificate with DNS validation
CERT_ARN=$(aws acm request-certificate \
  --domain-name "$DOMAIN" \
  --subject-alternative-names "*.${DOMAIN}" \
  --validation-method DNS \
  --tags Key=Environment,Value=InternLab \
  --query CertificateArn --output text)

echo "Requested Certificate ARN: $CERT_ARN"
sleep 3

# 2) Inspect the DNS CNAME validation record ACM generated
aws acm describe-certificate \
  --certificate-arn "$CERT_ARN" \
  --query "Certificate.{Status:Status, Validation:DomainValidationOptions[].{Domain:DomainName, Type:ResourceRecord.Type, CNAME_Name:ResourceRecord.Name, CNAME_Value:ResourceRecord.Value}}" \
  --output json
```

**What to observe:**
- `Status`: `PENDING_VALIDATION`
- `CNAME_Name` & `CNAME_Value`: If `intern-demo-example.com` were hosted in your Route 53 Hosted Zone, adding that single CNAME record flips Status to `ISSUED` within 1–5 minutes!

**Explain it:** If you are attaching a certificate to **CloudFront**, which region must you run `aws acm request-certificate` in? *(`us-east-1` N. Virginia.)*

---

### Lab 2 – Generate & Import a Self-Signed Certificate into ACM (For Dev/Testing)

**Objective:** Sometimes interns need to test HTTPS on an Application Load Balancer before buying a domain. Learn how OpenSSL creates a keypair/self-signed cert and how to import it into ACM.

```bash
# 1) Generate a 2048-bit RSA private key and a 365-day self-signed certificate
openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout dev-private.key \
  -out dev-cert.pem \
  -days 365 \
  -subj "/C=US/ST=State/L=City/O=InternOrg/CN=dev.intern.local"

# 2) Import the certificate into ACM
IMPORTED_ARN=$(aws acm import-certificate \
  --certificate fileb://dev-cert.pem \
  --private-key fileb://dev-private.key \
  --tags Key=Type,Value=SelfSignedDev \
  --query CertificateArn --output text)

echo "Imported Cert ARN: $IMPORTED_ARN"

# 3) Verify it shows Status = ISSUED and Type = IMPORTED
aws acm describe-certificate \
  --certificate-arn "$IMPORTED_ARN" \
  --query "Certificate.{Domain:DomainName, Status:Status, Type:Type, NotAfter:NotAfter}" \
  --output table
```

**Explain it:** Will ACM automatically renew `$IMPORTED_ARN` after 365 days? *(No! Only Amazon-issued public certificates auto-renew. Imported certificates must be manually re-imported or monitored via CloudWatch/EventBridge.)*

---

## 6. Cleanup

```bash
aws acm delete-certificate --certificate-arn "$CERT_ARN"
aws acm delete-certificate --certificate-arn "$IMPORTED_ARN"
rm -f dev-private.key dev-cert.pem
```

---

## 7. Cost & Common Mistakes

- **Cost:** Public ACM certificates and importing third-party certificates are **$0 (Free)**! *(Only ACM Private CA has a monthly fee.)*
- **Common Mistakes:**
  1. Requesting a CloudFront certificate in `ap-south-1` or `eu-west-1` and wondering why CloudFront doesn't list it (**must be `us-east-1`**).
  2. Deleting the DNS validation CNAME record after the certificate is issued — this breaks automatic renewal a year later!
  3. Trying to download an ACM public certificate's private key to install inside Apache/NGINX on an EC2 instance (not possible; put an ALB in front of EC2 instead).

---

## 8. Quick Quiz

1. How much does a public SSL/TLS certificate in AWS ACM cost? *($0 / Free.)*
2. Why is DNS validation preferred over Email validation? *(DNS validation enables fully automatic, hands-free renewal by AWS.)*
3. Which region is required when creating an ACM certificate for Amazon CloudFront? *(`us-east-1`.)*
