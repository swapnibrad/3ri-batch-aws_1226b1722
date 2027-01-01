# Amazon DynamoDB – Hands-on Guide for Interns

> **Goal:** Understand AWS's flagship serverless NoSQL database. Learn Tables, Items, Partition Keys, Sort Keys, GSIs, Streams, TTL, and On-Demand vs Provisioned capacity through real organizational use cases and 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Create a Serverless Table, Insert Items & Run Fast Queries (PK + SK)](#lab-1--create-a-serverless-table-insert-items--run-fast-queries-pk--sk)
   - [Lab 2 – Add a Global Secondary Index (GSI) to Query by a Different Attribute](#lab-2--add-a-global-secondary-index-gsi-to-query-by-a-different-attribute)
   - [Lab 3 – Enable Time To Live (TTL) for Automatic Session/Log Expiration](#lab-3--enable-time-to-live-ttl-for-automatic-sessionlog-expiration)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon DynamoDB like a **super-fast, self-organizing filing cabinet** vs a rigid SQL spreadsheet:

| Relational DB (SQL / RDS) | Amazon DynamoDB (NoSQL) |
|---------------------------|-------------------------|
| Fixed columns for every row; `JOIN` across tables | **Schemaless items** (JSON documents); **no JOINs** |
| Runs on a server you size (`db.t3.medium`) | **Fully Serverless** — scales from 0 to millions of req/s |
| Latency degrades as tables hit billions of rows without tuning | Consistent **single-digit millisecond latency** at any scale |
| Lookup by Primary Key | **Partition Key (PK)** + optional **Sort Key (SK)** |

```
  Table: "EmployeeOrders"
  +--------------------+--------------------+---------------------------------------+
  | Partition Key (PK) | Sort Key (SK)      | Attributes (Flexible JSON)            |
  +--------------------+--------------------+---------------------------------------+
  | EMP#101            | ORDER#2025-01-10   | {"item": "Laptop", "status": "PAID"}  |
  | EMP#101            | ORDER#2025-02-02   | {"item": "Mouse",  "dept": "IT"}      |
  | EMP#205            | ORDER#2025-01-15   | {"item": "Desk",   "status": "NEW"}   |
  +--------------------+--------------------+---------------------------------------+
```

> **Say it simply:** *DynamoDB is a serverless NoSQL key-value & document database that delivers **single-digit millisecond speed** at virtually infinite scale—zero servers to manage.*

---

## 2. Core Concepts

- **Tables, Items, Attributes:**
  - **Table:** Collection of data (like `Users` or `Orders`).
  - **Item:** A single record (row), max **400 KB** per item.
  - **Attributes:** Key-value fields inside an item (different items in the same table can have different attributes!).
- **Primary Key Types:**
  1. **Simple Primary Key (Partition Key only):** Unique ID (e.g., `user_id`). DynamoDB hashes the PK to decide which storage partition holds the item.
  2. **Composite Primary Key (Partition Key + Sort Key):** PK groups related items together (`customer_id`), and SK sorts them inside that partition (`order_date`). Allows range queries like `begins_with` or `BETWEEN`!
- **`Query` vs `Scan` (Golden Rule!):**
  - **`Query`:** Looks up items directly using the Partition Key (ultra-fast, cheap, O(1) partition lookup). **Always prefer `Query`.**
  - **`Scan`:** Reads **every single item in the entire table** and filters afterward (slow and expensive at scale — avoid in production!).
- **Secondary Indexes (GSI & LSI):**
  - **GSI (Global Secondary Index):** Lets you query the table by an *alternate* Partition/Sort key (e.g., lookup user by `email` instead of `user_id`). Can be added anytime!
- **Capacity Modes:**
  - **On-Demand:** Pay per read/write request—scales instantaneously from zero (great for unpredictable traffic and dev/labs).
  - **Provisioned (RCU/WCU):** Pre-set Read/Write Capacity Units (cheaper for steady, predictable high traffic, supports Auto Scaling).
- **TTL (Time To Live):** Free background feature that automatically deletes expired items (e.g., OTPs, temporary sessions) based on a Unix epoch timestamp attribute.
- **DynamoDB Streams:** Emits a real-time change feed (insert/update/delete) that can trigger **AWS Lambda**.

---

## 3. Real-World Organization Use Cases & Examples

1. **User Sessions, Shopping Carts & Feature Flags**
   - *Scenario:* Millions of logged-in users need instant (<10 ms) session reads and cart updates during a Black Friday traffic spike.
   - *Solution:* DynamoDB in **On-Demand** mode handles massive concurrency spikes without database connection-pool exhaustion or manual sharding.
2. **Serverless Microservices Backend (API Gateway + Lambda + DynamoDB)**
   - *Scenario:* Building a URL shortener, notification tracker, or order API that costs near $0 when traffic is low.
   - *Solution:* Lambda talks to DynamoDB over HTTP APIs (`boto3`)—no VPC or RDS connection proxy required!
3. **Auto-Expiring OTPs & Audit Caches (TTL)**
   - *Scenario:* Storing 5-minute login OTP codes or 30-day API idempotency keys.
   - *Solution:* Set a `expires_at` epoch attribute and enable **DynamoDB TTL**—AWS deletes expired rows for **free** without consuming write capacity.
4. **Event-Driven Downstream Sync (DynamoDB Streams + Lambda)**
   - *Scenario:* Whenever an order status flips to `SHIPPED` in DynamoDB, automatically send an SNS email and update analytics.
   - *Solution:* Enable **DynamoDB Streams** and connect a Lambda trigger.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Create a Serverless Table, Insert Items & Run Fast Queries (PK + SK)

**Objective:** Create a `InternTasks` table using a Composite Primary Key (`Assignee` as PK, `TaskId` as SK), insert items, and compare `Query` vs `Scan`.

```bash
TABLE="InternTasks"

# 1) Create table with On-Demand billing (PAY_PER_REQUEST)
aws dynamodb create-table \
  --table-name "$TABLE" \
  --attribute-definitions \
      AttributeName=Assignee,AttributeType=S \
      AttributeName=TaskId,AttributeType=S \
  --key-schema \
      AttributeName=Assignee,KeyType=HASH \
      AttributeName=TaskId,KeyType=RANGE \
  --billing-mode PAY_PER_REQUEST

aws dynamodb wait table-exists --table-name "$TABLE"
echo "Table $TABLE is ACTIVE!"

# 2) Insert 3 items (notice different optional attributes!)
aws dynamodb put-item --table-name "$TABLE" --item '{
  "Assignee": {"S": "asha"},
  "TaskId":   {"S": "TASK#001"},
  "Title":    {"S": "Setup IAM Groups"},
  "Status":   {"S": "DONE"},
  "Priority": {"N": "1"}
}'

aws dynamodb put-item --table-name "$TABLE" --item '{
  "Assignee": {"S": "asha"},
  "TaskId":   {"S": "TASK#002"},
  "Title":    {"S": "Configure S3 Lifecycle"},
  "Status":   {"S": "IN_PROGRESS"},
  "Notes":    {"S": "Use Glacier after 30 days"}
}'

aws dynamodb put-item --table-name "$TABLE" --item '{
  "Assignee": {"S": "ravi"},
  "TaskId":   {"S": "TASK#003"},
  "Title":    {"S": "Deploy Hello Lambda"},
  "Status":   {"S": "OPEN"}
}'

# 3) Fast QUERY: Fetch all tasks assigned to "asha"
aws dynamodb query \
  --table-name "$TABLE" \
  --key-condition-expression "Assignee = :a" \
  --expression-attribute-values '{":a": {"S": "asha"}}' \
  --output table

# 4) Update an item's Status
aws dynamodb update-item \
  --table-name "$TABLE" \
  --key '{"Assignee": {"S": "asha"}, "TaskId": {"S": "TASK#002"}}' \
  --update-expression "SET #st = :done" \
  --expression-attribute-names '{"#st": "Status"}' \
  --expression-attribute-values '{":done": {"S": "DONE"}}'
```

**Explain it:** Why did we put `#st` in `--expression-attribute-names`? *(`Status` is a DynamoDB reserved keyword, so aliasing it as `#st` avoids syntax errors.)*

---

### Lab 2 – Add a Global Secondary Index (GSI) to Query by Status

**Objective:** Right now we can only `Query` by `Assignee`. What if a manager asks: *"Show me all `OPEN` tasks across the whole company without scanning the entire table?"* We add a **GSI** on `Status`!

```bash
# 1) Add a GSI named StatusIndex (PK = Status, SK = TaskId)
aws dynamodb update-table \
  --table-name "$TABLE" \
  --attribute-definitions AttributeName=Status,AttributeType=S AttributeName=TaskId,AttributeType=S \
  --global-secondary-index-updates '[
    {
      "Create": {
        "IndexName": "StatusIndex",
        "KeySchema": [
          {"AttributeName": "Status", "KeyType": "HASH"},
          {"AttributeName": "TaskId", "KeyType": "RANGE"}
        ],
        "Projection": {"ProjectionType": "ALL"}
      }
    }
  ]'

echo "Waiting for GSI StatusIndex to become ACTIVE..."
while [ "$(aws dynamodb describe-table --table-name "$TABLE" --query "Table.GlobalSecondaryIndexes[0].IndexStatus" --output text)" != "ACTIVE" ]; do
  sleep 5
done

# 2) Query all DONE tasks via the GSI (fast, no Scan!)
aws dynamodb query \
  --table-name "$TABLE" \
  --index-name StatusIndex \
  --key-condition-expression "#st = :s" \
  --expression-attribute-names '{"#st": "Status"}' \
  --expression-attribute-values '{":s": {"S": "DONE"}}' \
  --output table
```

---

### Lab 3 – Enable Time To Live (TTL) for Automatic Item Expiration

**Objective:** Enable TTL on attribute `ExpiresAt` and insert a temporary OTP/session item that expires automatically.

```bash
# 1) Enable TTL on the ExpiresAt attribute
aws dynamodb update-time-to-live \
  --table-name "$TABLE" \
  --time-to-live-specification "Enabled=true, AttributeName=ExpiresAt"

# 2) Calculate Unix epoch 5 minutes from now
EXPIRE_EPOCH=$(($(date +%s) + 300))

# 3) Insert a temporary session item with ExpiresAt
aws dynamodb put-item --table-name "$TABLE" --item "{
  \"Assignee\": {\"S\": \"temp-session\"},
  \"TaskId\":   {\"S\": \"OTP#9981\"},
  \"Code\":     {\"S\": \"482910\"},
  \"ExpiresAt\": {\"N\": \"$EXPIRE_EPOCH\"}
}"

aws dynamodb describe-time-to-live --table-name "$TABLE"
```

*(Note: DynamoDB background sweeps typically delete expired TTL items within 48 hours at zero write cost; your app should also check `ExpiresAt > now` when strict real-time expiration is required.)*

---

## 6. Cleanup

```bash
aws dynamodb delete-table --table-name "$TABLE"
aws dynamodb wait table-not-exists --table-name "$TABLE"
```

---

## 7. Cost & Common Mistakes

- **Cost:** Always Free Tier includes **25 GB of storage** + **25 WCUs + 25 RCUs** (Provisioned mode). On-Demand charges per million read/write requests — pennies for labs.
- **Common Mistakes:**
  1. Using `Scan` in production code instead of designing proper **Partition Keys** and **GSIs** for `Query`.
  2. Choosing a low-cardinality Partition Key (e.g., `Country="USA"` or `Status="ACTIVE"`), creating a **hot partition** that bottlenecks throughput!
  3. Exceeding the **400 KB max item size** (store large files/blobs in **S3** and save only the S3 URL in DynamoDB!).

---

## 8. Quick Quiz

1. What is the maximum size of a single DynamoDB item? *(400 KB.)*
2. Why should you always prefer `Query` over `Scan`? *(`Query` reads only the targeted partition by key; `Scan` reads every item in the entire table, costing more time and money.)*
3. How do you automatically expire old session/OTP records in DynamoDB for free? *(Enable TTL on a Unix epoch timestamp attribute.)*
4. Can you add a Global Secondary Index (GSI) after a table is already created? *(Yes!)*
