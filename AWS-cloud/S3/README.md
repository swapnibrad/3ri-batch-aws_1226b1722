# Amazon S3 (Simple Storage Service) – Hands-on Guide for Interns

> **Goal:** Understand object storage in AWS—Buckets, Objects, Storage Classes, Versioning, Lifecycle Policies, Static Website Hosting, Pre-signed URLs, and Security—through organizational use cases and 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Create a Secure Bucket, Upload Objects & Generate a Pre-signed URL](#lab-1--create-a-secure-bucket-upload-objects--generate-a-pre-signed-url)
   - [Lab 2 – Enable Versioning & Lifecycle Policy (Cost Optimization)](#lab-2--enable-versioning--lifecycle-policy-cost-optimization)
   - [Lab 3 – Host a Static Website on Amazon S3](#lab-3--host-a-static-website-on-amazon-s3)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon S3 as a **giant, infinitely scalable digital warehouse**:

| Real World | Amazon S3 |
|------------|-----------|
| A labeled storage room with a globally unique name | **S3 Bucket** |
| An individual file/box inside the room | **Object** (Data + Key + Metadata) |
| Front shelf (instant access) vs Deep Vault (cheap archive) | **Storage Classes** (`Standard`, `IA`, `Glacier`) |
| Automatic "Undo / History" stack when a file is replaced | **S3 Versioning** |
| Nightly janitor who moves 30-day-old boxes to the vault | **Lifecycle Rules** |
| A 1-hour visitor pass to download a single private file | **Pre-signed URL** |
| Locked front door by default | **Block Public Access** |

```
   https://<bucket-name>.s3.<region>.amazonaws.com/<key>

   +---------------------- S3 Bucket (my-org-assets) ----------------------+
   |  Key: invoices/2025/inv-01.pdf  (Storage Class: Standard)             |
   |  Key: backups/db-jan.tar.gz     (Lifecycle -> Glacier after 30 days)  |
   |  Key: website/index.html        (Static Website Hosting / CloudFront) |
   +-----------------------------------------------------------------------+
```

> **Say it simply:** *S3 stores any amount of unstructured files (images, PDFs, backups, logs, videos) with **99.999999999% (11 nines) durability**.*

---

## 2. Core Concepts

- **Buckets & Keys:** Bucket names are **globally unique** across all AWS accounts (lowercase letters, numbers, hyphens, 3–63 chars). S3 is flat object storage; `/` in `reports/2025/q1.pdf` is just part of the object's **key name**, though the Console displays it like folders.
- **Durability vs Availability:** S3 Standard provides **11 nines durability** (automatically replicated across >= 3 Availability Zones in a Region) and **99.99% availability**.
- **Storage Classes:**
  - `S3 Standard`: Frequently accessed data (ms latency).
  - `S3 Intelligent-Tiering`: Automatically moves data between access tiers based on usage patterns.
  - `S3 Standard-IA` / `One Zone-IA`: Infrequently accessed backups (lower storage cost, retrieval fee).
  - `S3 Glacier Instant / Flexible / Deep Archive`: Long-term compliance & archival (pennies per GB, minutes to hours retrieval for Flexible/Deep).
- **Security by Default:**
  - **Block Public Access** is ON by default.
  - **Server-Side Encryption (SSE-S3)** is enabled automatically on every new object (or use **SSE-KMS** for audit/key control).
  - **Pre-signed URLs:** Give temporary time-limited read/write access to a private object without making the bucket public.

---

## 3. Real-World Organization Use Cases & Examples

1. **User Uploads & Media Assets (Pre-signed URLs)**
   - *Scenario:* Users in your web app upload profile pictures and download private PDF invoices. Sending files *through* your backend API server wastes server memory and bandwidth.
   - *Solution:* Backend generates a 60-second **Pre-signed URL**; the browser uploads/downloads **directly** to/from S3 securely.
2. **Centralized Log & Backup Archiving (Lifecycle Policies)**
   - *Scenario:* Application logs and database snapshots cost thousands of dollars if left in S3 Standard forever, yet auditors require 7-year retention.
   - *Solution:* Lifecycle rule automatically transitions logs to `Standard-IA` after 30 days, `Glacier Deep Archive` after 90 days, and deletes after 2,555 days.
3. **Frontend / Documentation Hosting (Static Website + CloudFront)**
   - *Scenario:* Hosting your company's React/Vue SPA or internal engineering docs without paying for web servers.
   - *Solution:* Upload built `HTML/CSS/JS` to S3 and front it with **Amazon CloudFront** for global HTTPS caching.
4. **Enterprise Data Lake**
   - *Scenario:* Storing raw CSV, JSON, and Parquet telemetry from apps so data analysts can run SQL queries directly using **Amazon Athena** without loading into a database.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- Check your default region: `aws configure get region` (or set `REGION=us-east-1`).

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Create a Secure Bucket, Upload Objects & Generate a Pre-signed URL

**Objective:** Create a globally unique private S3 bucket, upload a file, verify public access is blocked, and share it safely using a 2-minute Pre-signed URL.

```bash
REGION=${AWS_DEFAULT_REGION:-us-east-1}
BUCKET="org-intern-s3-lab-$RANDOM$RANDOM"
echo "Bucket name: $BUCKET"

# 1) Create the bucket
if [ "$REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$BUCKET"
else
  aws s3api create-bucket --bucket "$BUCKET" --create-bucket-configuration LocationConstraint="$REGION"
fi

# 2) Verify Block Public Access is enabled by default
aws s3api get-public-access-block --bucket "$BUCKET"

# 3) Create and upload a sample confidential file
echo "Confidential Intern Salary & Offer Guidelines - 2025" > offer-guide.txt
aws s3 cp offer-guide.txt "s3://$BUCKET/hr/offer-guide.txt"

# 4) Try fetching the raw S3 URL anonymously (Expected: HTTP 403 Access Denied)
curl -s -o /dev/null -w "Direct URL HTTP status: %{http_code}\n" \
  "https://$BUCKET.s3.$REGION.amazonaws.com/hr/offer-guide.txt"

# 5) Generate a Pre-signed URL valid for 120 seconds
PRESIGNED_URL=$(aws s3 presign "s3://$BUCKET/hr/offer-guide.txt" --expires-in 120)
echo "Pre-signed URL: $PRESIGNED_URL"

# 6) Download using the Pre-signed URL (Expected: prints file contents!)
curl -s "$PRESIGNED_URL"
```

**Explain it:** Why did step 4 return `403`, while step 6 worked without AWS credentials? *(The bucket is private, so anonymous HTTP fails. The Pre-signed URL embeds a cryptographic signature generated from your AWS credentials plus an expiration timestamp.)*

---

### Lab 2 – Enable Versioning & Lifecycle Policy (Cost Optimization)

**Objective:** Protect against accidental overwrites/deletes with S3 Versioning and automate cost savings using a Lifecycle Rule.

```bash
# 1) Enable Versioning on the bucket
aws s3api put-bucket-versioning \
  --bucket "$BUCKET" \
  --versioning-configuration Status=Enabled

# 2) Upload v1 and overwrite with v2
echo "Config v1 - working" > app-config.json
aws s3 cp app-config.json "s3://$BUCKET/config/app-config.json"

echo "Config v2 - BROKEN!" > app-config.json
aws s3 cp app-config.json "s3://$BUCKET/config/app-config.json"

# 3) Delete the object (creates a Delete Marker instead of erasing data!)
aws s3 rm "s3://$BUCKET/config/app-config.json"

# 4) List all versions and delete markers
aws s3api list-object-versions --bucket "$BUCKET" --prefix "config/app-config.json" \
  --query "{Versions:Versions[].{V:VersionId,Latest:IsLatest,Size:Size}, DeleteMarkers:DeleteMarkers[].{V:VersionId,Latest:IsLatest}}"

# 5) Recover the deleted file by removing the Delete Marker (grab its VersionId)
DM_VER=$(aws s3api list-object-versions --bucket "$BUCKET" --prefix "config/app-config.json" \
  --query "DeleteMarkers[0].VersionId" --output text)

aws s3api delete-object --bucket "$BUCKET" --key "config/app-config.json" --version-id "$DM_VER"

# Verify it is back!
aws s3 ls "s3://$BUCKET/config/"

# 6) Apply a Lifecycle Policy to move logs to Glacier after 30 days & expire old versions after 90 days
cat > s3-lifecycle.json <<'EOF'
{
  "Rules": [
    {
      "ID": "ArchiveLogsAndCleanOldVersions",
      "Status": "Enabled",
      "Filter": { "Prefix": "logs/" },
      "Transitions": [
        { "Days": 30, "StorageClass": "STANDARD_IA" },
        { "Days": 90, "StorageClass": "GLACIER" }
      ],
      "NoncurrentVersionExpiration": { "NoncurrentDays": 90 }
    }
  ]
}
EOF

aws s3api put-bucket-lifecycle-configuration \
  --bucket "$BUCKET" \
  --lifecycle-configuration file://s3-lifecycle.json

aws s3api get-bucket-lifecycle-configuration --bucket "$BUCKET"
```

**Explain it:** When Versioning is enabled and you run `aws s3 rm`, is your file actually gone? *(No — S3 inserts a "Delete Marker" as the latest version while keeping previous versions intact.)*

---

### Lab 3 – Host a Static Website on Amazon S3

**Objective:** Deploy a simple HTML site in a separate static-website bucket and access it in a browser. *(Note: In production, keep the bucket private and serve it via CloudFront OAC. Here we configure direct S3 website hosting to see how S3's web endpoint works.)*

```bash
SITE_BUCKET="org-intern-site-$RANDOM$RANDOM"

if [ "$REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$SITE_BUCKET"
else
  aws s3api create-bucket --bucket "$SITE_BUCKET" --create-bucket-configuration LocationConstraint="$REGION"
fi

# 1) Create index.html and error.html
cat > index.html <<'EOF'
<!DOCTYPE html>
<html>
<head><title>Intern S3 Static Site</title></head>
<body style="font-family: Arial; margin: 40px;">
  <h1>Hello from Amazon S3!</h1>
  <p>Zero servers managed. Hosted directly from an S3 bucket.</p>
</body>
</html>
EOF

echo "<h1>404 - Page Not Found</h1>" > error.html

aws s3 cp index.html "s3://$SITE_BUCKET/index.html"
aws s3 cp error.html "s3://$SITE_BUCKET/error.html"

# 2) Enable static website hosting
aws s3 website "s3://$SITE_BUCKET/" --index-document index.html --error-document error.html

# 3) Allow public read ONLY on this website bucket (disable block-public-policy first)
aws s3api put-public-access-block --bucket "$SITE_BUCKET" \
  --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=false,RestrictPublicBuckets=false"

cat > site-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadGetObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::$SITE_BUCKET/*"
    }
  ]
}
EOF

aws s3api put-bucket-policy --bucket "$SITE_BUCKET" --policy file://site-policy.json

# 4) Test the S3 website endpoint
SITE_URL="http://$SITE_BUCKET.s3-website-$REGION.amazonaws.com"
echo "Website URL: $SITE_URL"
curl -s "$SITE_URL"
```

---

## 6. Cleanup

Remember: versioned buckets require deleting all object versions before deleting the bucket (`aws s3 rb --force` handles objects, or delete versions explicitly):

```bash
# Empty and delete static site bucket
aws s3 rb "s3://$SITE_BUCKET" --force

# Delete all versions and delete markers from versioned bucket, then delete bucket
aws s3api list-object-versions --bucket "$BUCKET" --output json \
  --query '{Objects: [Versions[], DeleteMarkers[]][].{Key:Key,VersionId:VersionId}}' > delete.json

# Only run delete-objects if Objects is non-empty, or use Python/Console "Empty bucket":
python3 - <<EOF
import boto3
s3 = boto3.resource('s3')
s3.Bucket('$BUCKET').object_versions.delete()
s3.Bucket('$BUCKET').delete()
print("Deleted versioned bucket:", '$BUCKET')
EOF

rm -f offer-guide.txt app-config.json s3-lifecycle.json index.html error.html site-policy.json delete.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** Pay per GB stored + requests (`PUT`/`GET`) + outbound internet data transfer. Free Tier includes 5 GB S3 Standard for 12 months.
- **Common Mistakes:**
  1. Turning off "Block Public Access" on buckets containing sensitive user data or backups.
  2. Using S3 static website endpoint directly in production (it only supports **HTTP**, not HTTPS — always put **CloudFront** in front for HTTPS + custom domains).
  3. Leaving S3 Versioning on without a Lifecycle rule to expire old versions (`NoncurrentVersionExpiration`), causing hidden storage costs to grow indefinitely.

---

## 8. Quick Quiz

1. What is the maximum size of a single object in S3? *(5 TB; use Multipart Upload for files > 100 MB.)*
2. How many nines of durability does S3 Standard provide? *(99.999999999% — 11 nines.)*
3. How do you give a user 5-minute access to download a private S3 file without creating an IAM user for them? *(Generate an S3 Pre-signed URL.)*
4. How do you get HTTPS on an S3-hosted static website? *(Put Amazon CloudFront in front of the S3 bucket.)*
