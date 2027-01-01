# AWS KMS (Key Management Service) – Hands-on Guide for Interns

> **Goal:** Understand how encryption keys are created, controlled, audited, and rotated in AWS. Learn Symmetric vs Asymmetric keys, Key Policies, Envelope Encryption, and how KMS integrates with S3/EBS/RDS/Secrets Manager through 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Create a Customer Managed KMS Key with Automatic Annual Rotation](#lab-1--create-a-customer-managed-kms-key-with-automatic-annual-rotation)
   - [Lab 2 – Encrypt & Decrypt Data Using AWS KMS CLI](#lab-2--encrypt--decrypt-data-using-aws-kms-cli)
   - [Lab 3 – Use Your KMS Key to Encrypt Objects in S3 (SSE-KMS) & Audit via CloudTrail](#lab-3--use-your-kms-key-to-encrypt-objects-in-s3-sse-kms--audit-via-cloudtrail)
6. [Cleanup (Schedule Key Deletion)](#6-cleanup-schedule-key-deletion)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of AWS KMS as a **bank vault manager who holds the master locks**:

| Real World | AWS KMS |
|------------|---------|
| Master vault key that **never leaves the bank vault** | **KMS Key (CMK)** |
| Small lockbox key used to lock a single suitcase (Envelope Encryption) | **Data Encryption Key (DEK)** |
| The bank's rulebook stating who is allowed to ask the vault manager to unlock | **KMS Key Policy** |
| Security camera log recording every single unlock request | **AWS CloudTrail** |

```
   [ Your App / S3 / EBS ]
            |
   Calls kms:Encrypt / Decrypt (4 KB max direct, or Envelope Encryption for GBs!)
            v
   +------------------------- AWS KMS -------------------------+
   |  1. Checks IAM Policy + KMS Key Policy                    |
   |  2. Uses Hardware Security Module (FIPS 140-3 HSM)        |
   |  3. Logs every use in CloudTrail (Who, When, From Where)  |
   +-----------------------------------------------------------+
```

> **Say it simply:** *KMS creates and protects your encryption keys in hardware security modules so the master key **never leaves AWS**—and every time anyone uses it, CloudTrail records who did it.*

---

## 2. Core Concepts

- **Three Types of KMS Keys:**
  1. **AWS Owned Keys:** Free, managed behind the scenes by AWS (e.g., default S3 `SSE-S3` or DynamoDB default encryption). You cannot view or audit them.
  2. **AWS Managed Keys** (`aws/s3`, `aws/rds`, `aws/ebs`): Free, created automatically in your account when you pick default KMS encryption for a service. You can view/audit them, but cannot edit their Key Policy.
  3. **Customer Managed Keys (CMK):** **$1/month per key**. You have full control: custom Key Policies, cross-account sharing, enable/disable, and custom rotation!
- **Symmetric vs Asymmetric:**
  - **Symmetric (AES-256):** One key encrypts and decrypts. Used by **almost all AWS services** (S3, EBS, RDS, Secrets Manager).
  - **Asymmetric (RSA / ECC):** Public/private key pair for signing code or encrypting outside AWS.
- **Envelope Encryption (How KMS encrypts a 50 GB file):**
  - KMS direct `Encrypt` API only accepts up to **4 KB**!
  - For large files (S3 objects, EBS volumes), AWS asks KMS for a **Data Key** (plaintext + encrypted copy). The service encrypts the 50 GB file locally with the plaintext Data Key, erases the plaintext key from memory, and stores the **encrypted Data Key** right next to the file.
- **Key Policy:** Unlike most AWS services, an IAM Policy *alone* does not grant access to a KMS key unless the **KMS Key Policy** explicitly delegates permission to the account's IAM!
- **Automatic Key Rotation:** One click rotates symmetric CMK cryptographic material every **365 days** (while keeping old key material invisibly so older data still decrypts!).

---

## 3. Real-World Organization Use Cases & Examples

1. **Strict Compliance & Separation of Duties (HIPAA / PCI-DSS / SOC 2)**
   - *Scenario:* S3 admins manage buckets, but security compliance says S3 admins should *not* be able to read sensitive medical PDFs inside a bucket!
   - *Solution:* Encrypt the bucket with a **Customer Managed KMS Key** (`SSE-KMS`). Grant `s3:*` to S3 admins, but grant `kms:Decrypt` *only* to the billing/medical application IAM Role. Even an S3 Admin gets `Access Denied` when trying to download the PDF!
2. **Audit Trail of Secret Access**
   - *Scenario:* Security wants proof of every service/person that decrypted database passwords or PII records.
   - *Solution:* Because every `kms:Decrypt` call is logged in **CloudTrail**, security gets a complete forensic timeline.
3. **Instant "Kill Switch" for Compromised Environments**
   - *Scenario:* An external partner or compromised account has snapshots encrypted with your CMK.
   - *Solution:* Calling `aws kms disable-key` immediately blocks any new decrypt operations across all resources using that key.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- Note: Creating a Customer Managed KMS Key costs **$1/month** (prorated hourly — just a fraction of a cent if scheduled for deletion right after the lab!).

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Create a Customer Managed KMS Key with Automatic Annual Rotation

**Objective:** Create a symmetric CMK, give it a friendly alias (`alias/intern-lab-key`), and turn on automatic 365-day key rotation.

```bash
# 1) Create a Symmetric Customer Managed Key
KEY_ID=$(aws kms create-key \
  --description "Intern training symmetric CMK" \
  --tags TagKey=Environment,TagValue=InternLab \
  --query KeyMetadata.KeyId --output text)

echo "Created KMS Key ID: $KEY_ID"

# 2) Create a human-friendly Alias
aws kms create-alias \
  --alias-name alias/intern-lab-key \
  --target-key-id "$KEY_ID"

# 3) Enable automatic annual key rotation (365 days)
aws kms enable-key-rotation --key-id "$KEY_ID"

# 4) Verify rotation status and key details
aws kms get-key-rotation-status --key-id "$KEY_ID"
aws kms describe-key --key-id alias/intern-lab-key \
  --query "KeyMetadata.{KeyId:KeyId, State:KeyState, Spec:KeySpec, Usage:KeyUsage}"
```

**Explain it:** When KMS rotates the key after 365 days, do you need to re-encrypt all your existing S3 files and RDS databases? *(No! KMS retains previous key material transparently to decrypt older data while using the new version for new encryptions.)*

---

### Lab 2 – Encrypt & Decrypt Data Using AWS KMS CLI

**Objective:** Encrypt a small secret (`db-password`) directly using KMS (up to 4 KB) and decrypt it back to plaintext.

```bash
# 1) Create a small secret file (< 4 KB)
echo -n "SuperSecretProdDBPassword!99" > db-secret.txt

# 2) Encrypt it using our KMS Alias
aws kms encrypt \
  --key-id alias/intern-lab-key \
  --plaintext fileb://db-secret.txt \
  --output text \
  --query CiphertextBlob | base64 --decode > db-secret.encrypted

echo "Encrypted binary written to db-secret.encrypted (unreadable gibberish):"
xxd db-secret.encrypted 2>/dev/null || od -x db-secret.encrypted | head -n 3

# 3) Decrypt it back using KMS
#    Notice you don't even have to pass --key-id for symmetric decrypt; KMS embeds the KeyId inside the ciphertext!
aws kms decrypt \
  --ciphertext-blob fileb://db-secret.encrypted \
  --output text \
  --query Plaintext | base64 --decode
echo ""
```

**Explain it:** Why didn't `aws kms decrypt` fail even though we didn't specify `--key-id`? *(Symmetric KMS ciphertext includes metadata pointing to the exact CMK ID used to encrypt it.)*

---

### Lab 3 – Use Your KMS Key to Encrypt Objects in S3 (SSE-KMS)

**Objective:** Create an S3 bucket and enforce default **SSE-KMS** encryption using your Customer Managed Key, then verify the object's encryption metadata.

```bash
REGION=${AWS_DEFAULT_REGION:-us-east-1}
KMS_BUCKET="org-kms-s3-lab-$RANDOM$RANDOM"

if [ "$REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$KMS_BUCKET"
else
  aws s3api create-bucket --bucket "$KMS_BUCKET" --create-bucket-configuration LocationConstraint="$REGION"
fi

# 1) Set default bucket encryption to SSE-KMS using our CMK
aws s3api put-bucket-encryption \
  --bucket "$KMS_BUCKET" \
  --server-side-encryption-configuration "{
    \"Rules\": [{
      \"ApplyServerSideEncryptionByDefault\": {
        \"SSEAlgorithm\": \"aws:kms\",
        \"KMSMasterKeyID\": \"$KEY_ID\"
      },
      \"BucketKeyEnabled\": true
    }]
  }"

# 2) Upload a file
echo "Patient ID: 1042 | Blood Type: O+" > medical-record.txt
aws s3 cp medical-record.txt "s3://$KMS_BUCKET/records/patient-1042.txt"

# 3) Inspect object metadata to confirm SSE-KMS and exact Key ID
aws s3api head-object \
  --bucket "$KMS_BUCKET" \
  --key "records/patient-1042.txt" \
  --query "{Encryption:ServerSideEncryption, KMSKeyId:SSEKMSKeyId, BucketKey:BucketKeyEnabled}" \
  --output json
```

*(Bonus tip: Notice `"BucketKeyEnabled": true`! S3 Bucket Keys reduce KMS API call costs by up to **99%** on high-traffic buckets.)*

---

## 6. Cleanup (Schedule Key Deletion)

> **Important:** You cannot delete a KMS key instantly—AWS enforces a **7 to 30 day waiting period** (`PendingDeletion`) to protect against catastrophic data loss! You stop being billed once it enters `PendingDeletion`.

```bash
# 1) Delete the S3 bucket
aws s3 rb "s3://$KMS_BUCKET" --force

# 2) Delete the alias and schedule key deletion (minimum 7 days)
aws kms delete-alias --alias-name alias/intern-lab-key
aws kms schedule-key-deletion --key-id "$KEY_ID" --pending-window-in-days 7

rm -f db-secret.txt db-secret.encrypted medical-record.txt
```

---

## 7. Cost & Common Mistakes

- **Cost:** **$1/month per Customer Managed Key** + $0.03 per 10,000 KMS API calls (20,000 free calls/month in Free Tier). AWS Managed Keys (`aws/s3`) are free.
- **Common Mistakes:**
  1. Accidentally scheduling deletion of a KMS key still encrypting production backups/RDS snapshots (if deleted after the waiting window, data becomes **permanently unrecoverable**!).
  2. Forgetting `"BucketKeyEnabled": true` on high-throughput S3 buckets, resulting in unexpected KMS API request bills.
  3. Removing all principals from a KMS Key Policy, locking out even your own IAM Admin (always keep root account access `"AWS": "arn:aws:iam::<ACCOUNT_ID>:root"` in the Key Policy!).

---

## 8. Quick Quiz

1. What is the maximum payload size you can pass directly to `kms:Encrypt`? *(4 KB.)*
2. How does KMS encrypt multi-gigabyte S3 objects or EBS disks? *(Envelope Encryption via Data Encryption Keys.)*
3. What is the minimum waiting period when scheduling a KMS key for deletion? *(7 days; max 30 days.)*
4. How do you cut KMS request costs by up to 99% on S3? *(Enable S3 Bucket Keys.)*
