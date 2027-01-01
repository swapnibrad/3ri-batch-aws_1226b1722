# Amazon CloudFront – Hands-on Guide for Interns

> **Goal:** Understand AWS's global Content Delivery Network (CDN). Learn Edge Locations, Origins (S3 & ALB), Origin Access Control (OAC), Cache Behaviors, Invalidations, and HTTPS/WAF integration through real organizational scenarios and 2 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (2 Practices)](#5-hands-on-labs-2-practices)
   - [Lab 1 – Deploy a CloudFront CDN in Front of a Private S3 Bucket Using OAC (Secure Static Site!)](#lab-1--deploy-a-cloudfront-cdn-in-front-of-a-private-s3-bucket-using-oac-secure-static-site)
   - [Lab 2 – Update Website Content & Run a CloudFront Cache Invalidation](#lab-2--update-website-content--run-a-cloudfront-cache-invalidation)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon CloudFront like **local franchise coffee shops vs flying to the single headquarters roastery**:

| No CDN (Direct to `us-east-1` S3/ALB) | With Amazon CloudFront (Global CDN) |
|--------------------------------------|-------------------------------------|
| Users in Mumbai wait 300ms+ round-trip to Virginia for every logo/JS file | **Edge Location in Mumbai** serves cached files in **<15ms**! |
| Origin server gets slammed by 100,000 identical requests | **Edge Cache** absorbs 90%+ of traffic; Origin stays calm |
| Raw S3 static site only speaks HTTP (no padlock) | CloudFront adds **free HTTPS (TLS 1.3)** + **AWS Shield DDoS protection** |

```
  [ User in Tokyo ] ---> [ Tokyo Edge Location ] --(Cache HIT! 10ms)
                                 |
                           (Cache MISS)
                                 | (Signed via OAC)
                                 v
                     [ Private S3 Bucket in us-east-1 ]
                    (Block Public Access = ALL ON!)
```

> **Say it simply:** *CloudFront caches your static assets and accelerates dynamic APIs across hundreds of global **Edge Locations**, keeping users fast and your S3/ALB origins secure.*

---

## 2. Core Concepts

- **Edge Locations & Regional Edge Caches:** Hundreds of global Points of Presence (PoPs) close to end users.
- **Origins:** Where CloudFront fetches content on a cache miss:
  - **Amazon S3 Bucket** (use **Origin Access Control — OAC** so the S3 bucket stays **100% private**!)
  - **Custom Origin** (ALB, API Gateway, EC2, or even external non-AWS servers).
- **Cache Behaviors & TTL:** Rules per URL path (e.g., `/static/*` cached for 30 days; `/api/*` `CachingDisabled` forwarded straight to ALB).
- **Cache Invalidation (`/*` or `/index.html`):** Forces Edge Locations to drop stale cached files immediately after a new deployment instead of waiting for TTL expiry. *(First 1,000 invalidation paths/month are FREE!)*
- **Security Integration:** Built-in **AWS Shield Standard** (DDoS protection), **AWS WAF** (block SQLi/bots at the edge), **Geo-Restriction** (allow/block countries), and **Signed URLs/Cookies** (paid video/content protection).
- **CloudFront Functions / Lambda@Edge:** Run lightweight JS code right at the Edge Location (e.g., URL rewrites for SPA routing, adding security headers, A/B testing).

---

## 3. Real-World Organization Use Cases & Examples

1. **Hosting Production React / Next.js / Angular Apps Securely**
   - *Scenario:* S3 static website hosting only supports HTTP and requires opening public read policy. Company security forbids public S3 buckets.
   - *Solution:* Keep S3 **100% Private** (`Block Public Access = ON`), put **CloudFront + OAC + ACM Cert (`us-east-1`)** in front, and get HTTPS + custom domain + global speed!
2. **Protecting Dynamic APIs & Reducing Origin Load**
   - *Scenario:* Bots and DDoS attacks target your ALB directly, and static product images hit your app servers repeatedly.
   - *Solution:* Route `app.company.com` through **CloudFront + AWS WAF**. Cache `/assets/*` at the edge and forward `/api/*` over AWS's private backbone to the ALB.
3. **Paid Video / Course Content Protection (Signed URLs)**
   - *Scenario:* EdTech company only wants enrolled students to stream MP4 courses.
   - *Solution:* Backend generates time-limited **CloudFront Signed URLs** so Edge Locations validate access before serving video chunks.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- Note: **CloudFront Distribution creation/deletion takes ~3–6 minutes** to propagate to global Edge Locations.

---

## 5. Hands-on Labs (2 Practices)

### Lab 1 – Deploy a CloudFront CDN in Front of a Private S3 Bucket Using OAC

**Objective:** Create a **strictly private** S3 bucket (`BlockPublicAccess = ALL TRUE`), upload `index.html`, create a CloudFront **Origin Access Control (OAC)** and Distribution, and allow *only* CloudFront to read the bucket!

```bash
REGION=${AWS_DEFAULT_REGION:-us-east-1}
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
CF_BUCKET="org-cf-private-$RANDOM$RANDOM"

# 1) Create a STRICTLY PRIVATE S3 bucket and upload index.html
if [ "$REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$CF_BUCKET"
else
  aws s3api create-bucket --bucket "$CF_BUCKET" --create-bucket-configuration LocationConstraint="$REGION"
fi

cat > index.html <<'EOF'
<!DOCTYPE html>
<html>
<body style="font-family: Arial; margin: 40px;">
  <h1>Hello from CloudFront + Private S3 (OAC)!</h1>
  <p>Version 1.0 - S3 bucket remains 100% private.</p>
</body>
</html>
EOF

aws s3 cp index.html "s3://$CF_BUCKET/index.html" --content-type "text/html"

# 2) Create Origin Access Control (OAC)
OAC_ID=$(aws cloudfront create-origin-access-control \
  --origin-access-control-config "Name=intern-oac-$RANDOM,SigningProtocol=sigv4,SigningBehavior=always,OriginAccessControlOriginType=s3" \
  --query "OriginAccessControl.Id" --output text)

# 3) Create CloudFront Distribution pointing to the S3 Bucket using OAC
cat > cf-dist.json <<EOF
{
  "CallerReference": "intern-cf-$(date +%s)",
  "Comment": "Intern OAC Private S3 Lab",
  "DefaultRootObject": "index.html",
  "Enabled": true,
  "Origins": {
    "Quantity": 1,
    "Items": [{
      "Id": "S3PrivateOrigin",
      "DomainName": "${CF_BUCKET}.s3.${REGION}.amazonaws.com",
      "OriginAccessControlId": "$OAC_ID",
      "S3OriginConfig": { "OriginAccessIdentity": "" }
    }]
  },
  "DefaultCacheBehavior": {
    "TargetOriginId": "S3PrivateOrigin",
    "ViewerProtocolPolicy": "redirect-to-https",
    "AllowedMethods": { "Quantity": 2, "Items": ["GET", "HEAD"] },
    "CachePolicyId": "658327ea-f89d-4fab-a63d-7e88639e58f6"
  }
}
EOF
# (Note: 658327ea-f89d-4fab-a63d-7e88639e58f6 is AWS Managed CachingOptimized Policy!)

DIST_ID=$(aws cloudfront create-distribution --distribution-config file://cf-dist.json --query "Distribution.Id" --output text)
DIST_DOMAIN=$(aws cloudfront get-distribution --id "$DIST_ID" --query "Distribution.DomainName" --output text)
echo "Distribution ID: $DIST_ID | HTTPS URL: https://$DIST_DOMAIN"

# 4) Grant ONLY this specific CloudFront Distribution permission to read the Private S3 Bucket
cat > cf-s3-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "AllowCloudFrontServicePrincipalReadOnly",
    "Effect": "Allow",
    "Principal": { "Service": "cloudfront.amazonaws.com" },
    "Action": "s3:GetObject",
    "Resource": "arn:aws:s3:::$CF_BUCKET/*",
    "Condition": {
      "StringEquals": { "AWS:SourceArn": "arn:aws:cloudfront::${ACCOUNT_ID}:distribution/${DIST_ID}" }
    }
  }]
}
EOF

aws s3api put-bucket-policy --bucket "$CF_BUCKET" --policy file://cf-s3-policy.json

echo "Waiting for CloudFront Distribution to finish deploying (~3-5 minutes)..."
aws cloudfront wait distribution-deployed --id "$DIST_ID"

# 5) Test HTTPS via CloudFront (200 OK) vs direct S3 URL (403 Access Denied!)
curl -s "https://$DIST_DOMAIN/"
curl -s -o /dev/null -w "Direct S3 URL status (expect 403!): %{http_code}\n" "https://${CF_BUCKET}.s3.${REGION}.amazonaws.com/index.html"
```

---

### Lab 2 – Update Website Content & Run a CloudFront Cache Invalidation

**Objective:** Deploy `Version 2.0` to S3, observe that CloudFront still serves cached `Version 1.0` (`X-Cache: Hit from cloudfront`), then run an **Invalidation** to push `Version 2.0` live worldwide!

```bash
# 1) Upload Version 2.0 to S3
sed 's/Version 1.0/Version 2.0/' index.html > index_v2.html
aws s3 cp index_v2.html "s3://$CF_BUCKET/index.html" --content-type "text/html"

# 2) Curl CloudFront immediately — notice it STILL returns Version 1.0 + X-Cache: Hit!
curl -sI "https://$DIST_DOMAIN/" | grep -iE "x-cache|http/"
curl -s "https://$DIST_DOMAIN/"

# 3) Invalidate /index.html across all global Edge Locations
INV_ID=$(aws cloudfront create-invalidation \
  --distribution-id "$DIST_ID" \
  --paths "/index.html" \
  --query "Invalidation.Id" --output text)

aws cloudfront wait invalidation-completed --distribution-id "$DIST_ID" --id "$INV_ID"

# 4) Fetch again -> Version 2.0 appears immediately!
curl -s "https://$DIST_DOMAIN/"
```

---

## 6. Cleanup

> **Important:** A CloudFront Distribution **must be Disabled and Deployed** before AWS allows deleting it!

```bash
# 1) Fetch current config + ETag, set Enabled=false, and update
ETAG=$(aws cloudfront get-distribution-config --id "$DIST_ID" --query ETag --output text)
aws cloudfront get-distribution-config --id "$DIST_ID" --query DistributionConfig \
  | python3 -c "import sys,json; c=json.load(sys.stdin); c['Enabled']=False; print(json.dumps(c))" > cf-disable.json

aws cloudfront update-distribution --id "$DIST_ID" --if-match "$ETAG" --distribution-config file://cf-disable.json > /dev/null
echo "Waiting for CloudFront Distribution to disable (~3-5 minutes)..."
aws cloudfront wait distribution-deployed --id "$DIST_ID"

# 2) Delete Distribution, OAC, and S3 bucket
NEW_ETAG=$(aws cloudfront get-distribution --id "$DIST_ID" --query ETag --output text)
aws cloudfront delete-distribution --id "$DIST_ID" --if-match "$NEW_ETAG"

OAC_ETAG=$(aws cloudfront get-origin-access-control --id "$OAC_ID" --query ETag --output text)
aws cloudfront delete-origin-access-control --id "$OAC_ID" --if-match "$OAC_ETAG"

aws s3 rb "s3://$CF_BUCKET" --force
rm -f index.html index_v2.html cf-dist.json cf-s3-policy.json cf-disable.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** Always Free Tier includes **1 TB of outbound data transfer/month**, **10 million HTTP/HTTPS requests/month**, and **1,000 invalidation paths/month**! *(Data transfer from S3 → CloudFront is also **$0**!)*
- **Common Mistakes:**
  1. Making the S3 bucket public instead of keeping it private with **OAC (Origin Access Control)**.
  2. Requesting the ACM SSL certificate in `eu-west-1` or `ap-south-1` instead of **`us-east-1`** (CloudFront requires ACM certs in `us-east-1`!).
  3. Forgetting to run a cache invalidation in CI/CD after deploying `index.html`, leaving users stuck on old releases.

---

## 8. Quick Quiz

1. How do you keep an S3 bucket completely private while allowing CloudFront to serve its files? *(Use CloudFront Origin Access Control — OAC — and a bucket policy trusting `cloudfront.amazonaws.com`.)*
2. How much does data transfer from Amazon S3 *to* Amazon CloudFront cost? *($0 / Free.)*
3. What do you run after deploying a new `index.html` so users don't see stale cached content? *(A CloudFront Cache Invalidation, e.g., `/index.html` or `/*`.)*
