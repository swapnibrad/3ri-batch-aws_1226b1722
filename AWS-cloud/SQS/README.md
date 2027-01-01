# Amazon SQS (Simple Queue Service) – Hands-on Guide for Interns

> **Goal:** Understand asynchronous message queuing in AWS. Learn Standard vs FIFO queues, Visibility Timeout, Long Polling, and Dead-Letter Queues (DLQs) through real organization use cases and 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Create a Standard Queue, Send Messages, Receive & Delete](#lab-1--create-a-standard-queue-send-messages-receive--delete)
   - [Lab 2 – Configure a Dead-Letter Queue (DLQ) for Failed Messages](#lab-2--configure-a-dead-letter-queue-dlq-for-failed-messages)
   - [Lab 3 – Create a FIFO Queue for Strict Ordering & Exact-Once Processing](#lab-3--create-a-fifo-queue-for-strict-ordering--exact-once-processing)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon SQS as a **restaurant order ticket rail**:

| Real World | Amazon SQS |
|------------|------------|
| Cashier putting order tickets on the rail | **Producer (`sqs:SendMessage`)** |
| The ticket rail holding orders safely during dinner rush | **SQS Queue** (retains up to 14 days!) |
| Chef grabbing a ticket to cook (hidden from other chefs for 30s) | **Consumer + Visibility Timeout** |
| Chef tearing up the ticket after plating the dish | **Delete Message (`sqs:DeleteMessage`)** |
| Problem tray for orders that failed 3 times | **Dead-Letter Queue (DLQ)** |

```
  [ Web API (Producer) ] ---> SendMessage ---> [ SQS Queue ] ---> Poll ---> [ Worker / Lambda ]
                                                     |                           |
                                             (Fails 3 times)             (Deletes on success)
                                                     v
                                           [ Dead-Letter Queue ]
```

> **Say it simply:** *SQS is a fully managed **pull-based message queue** that decouples microservices so traffic spikes never crash downstream workers.*

---

## 2. Core Concepts

- **Standard vs FIFO Queues:**
  - **Standard Queue:** Nearly unlimited throughput, **at-least-once delivery**, best-effort ordering (occasional duplicate or out-of-order message possible — write idempotent consumers!).
  - **FIFO Queue** (name **must** end in `.fifo`): Strict **First-In-First-Out** ordering and **exactly-once processing** (deduplication window: 5 mins), up to 3,000+ msg/sec with batching.
- **Message Size & Retention:** Max **256 KB** per message (for larger payloads, upload to S3 and put the S3 URL in SQS!). Retention: 1 minute to **14 days** (default 4 days).
- **Visibility Timeout (Default: 30s):** When a worker receives a message, it becomes invisible to other workers so two servers don't process the same order simultaneously. If the worker crashes before calling `DeleteMessage`, the timeout expires and the message becomes visible again for retry!
- **Dead-Letter Queue (DLQ):** After `maxReceiveCount` failed attempts (e.g., 3 retries), SQS automatically moves the "poison" message to a DLQ so it doesn't block or crash workers forever.
- **Long Polling (`WaitTimeSeconds = 10–20`):** Worker waits up to 20s for a message to arrive instead of returning empty immediately — cuts API costs and latency!

---

## 3. Real-World Organization Use Cases & Examples

1. **Traffic Spike Buffering (Black Friday Checkout)**
   - *Scenario:* 10,000 users click "Checkout" in 10 seconds, but your payment/PDF invoice database can only handle 200 writes/second.
   - *Solution:* Checkout API drops orders into SQS in <10 ms and returns "Order Received!" Workers pull from SQS at a steady 200/sec without crashing the DB.
2. **Preventing Infinite Crash Loops with DLQs**
   - *Scenario:* A malformed JSON message causes your Lambda worker to throw an exception and retry endlessly.
   - *Solution:* Set `maxReceiveCount = 3` with a **Dead-Letter Queue** + CloudWatch Alarm on DLQ message count > 0 so engineers inspect bad payloads calmly.
3. **Banking Ledger / Strict Sequence (FIFO Queues)**
   - *Scenario:* Deposit `+$100` followed by Withdraw `-$50` must execute in exact order and never duplicate on network retry.
   - *Solution:* Use an **SQS FIFO Queue** with `MessageGroupId` = Account ID and `MessageDeduplicationId`.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Create a Standard Queue, Send Messages, Receive & Delete

**Objective:** Practice the complete SQS lifecycle (`send-message` → `receive-message` with Long Polling → `delete-message`).

```bash
# 1) Create a Standard SQS Queue with 20s Long Polling enabled
Q_URL=$(aws sqs create-queue \
  --queue-name intern-jobs-queue \
  --attributes ReceiveMessageWaitTimeSeconds=20,VisibilityTimeout=30 \
  --query QueueUrl --output text)
echo "Queue URL: $Q_URL"

# 2) Producer sends two messages
aws sqs send-message --queue-url "$Q_URL" --message-body '{"jobId":101,"task":"generate-pdf"}'
aws sqs send-message --queue-url "$Q_URL" --message-body '{"jobId":102,"task":"send-receipt"}'

# 3) Consumer receives 1 message (grabs Body and ReceiptHandle)
MSG=$(aws sqs receive-message --queue-url "$Q_URL" --max-number-of-messages 1 --output json)
echo "$MSG"

RECEIPT=$(echo "$MSG" | python3 -c "import sys,json; print(json.load(sys.stdin)['Messages'][0]['ReceiptHandle'])")

# 4) Consumer finishes work and DELETES the message so no one else reprocesses it
aws sqs delete-message --queue-url "$Q_URL" --receipt-handle "$RECEIPT"

# 5) Check remaining messages (~1 left)
aws sqs get-queue-attributes --queue-url "$Q_URL" \
  --attribute-names ApproximateNumberOfMessages --output table
```

---

### Lab 2 – Configure a Dead-Letter Queue (DLQ) for Failed Messages

**Objective:** Attach a DLQ with `maxReceiveCount=2`. Simulate a failing worker that receives a bad message twice without deleting it—and watch SQS move it to the DLQ on the 3rd check!

```bash
# 1) Create the Dead-Letter Queue
DLQ_URL=$(aws sqs create-queue --queue-name intern-jobs-dlq --query QueueUrl --output text)
DLQ_ARN=$(aws sqs get-queue-attributes --queue-url "$DLQ_URL" --attribute-names QueueArn --query Attributes.QueueArn --output text)

# 2) Create a main queue with short 2s VisibilityTimeout + RedrivePolicy (maxReceiveCount=2)
MAIN_URL=$(aws sqs create-queue --queue-name intern-main-with-dlq \
  --attributes "{
    \"VisibilityTimeout\": \"2\",
    \"RedrivePolicy\": \"{\\\"deadLetterTargetArn\\\":\\\"$DLQ_ARN\\\",\\\"maxReceiveCount\\\":\\\"2\\\"}\"
  }" --query QueueUrl --output text)

# 3) Send a "poison" message
aws sqs send-message --queue-url "$MAIN_URL" --message-body '{"poison":true,"badData":123}'

# 4) Receive twice WITHOUT deleting (simulating worker crashes), waiting 3s between tries
echo "Attempt 1 (worker fails)..."
aws sqs receive-message --queue-url "$MAIN_URL" --query "Messages[0].Body"
sleep 3

echo "Attempt 2 (worker fails again)..."
aws sqs receive-message --queue-url "$MAIN_URL" --query "Messages[0].Body"
sleep 3

echo "Attempt 3 on Main Queue (should be empty because it moved to DLQ!):"
aws sqs receive-message --queue-url "$MAIN_URL"

echo "Checking DLQ (poison message landed safely here!):"
aws sqs receive-message --queue-url "$DLQ_URL" --query "Messages[0].Body"
```

---

### Lab 3 – Create a FIFO Queue for Strict Ordering & Deduplication

**Objective:** Create a `.fifo` queue with content-based deduplication and prove duplicate sends within 5 minutes are automatically ignored.

```bash
# 1) Create FIFO queue (name MUST end with .fifo)
FIFO_URL=$(aws sqs create-queue \
  --queue-name intern-ledger.fifo \
  --attributes FifoQueue=true,ContentBasedDeduplication=true \
  --query QueueUrl --output text)

# 2) Send identical message TWICE with the same MessageGroupId
aws sqs send-message --queue-url "$FIFO_URL" \
  --message-group-id "acct-99" \
  --message-body '{"tx":"deposit","amount":500}'

aws sqs send-message --queue-url "$FIFO_URL" \
  --message-group-id "acct-99" \
  --message-body '{"tx":"deposit","amount":500}'

# 3) Send a second distinct message in order
aws sqs send-message --queue-url "$FIFO_URL" \
  --message-group-id "acct-99" \
  --message-body '{"tx":"withdraw","amount":100}'

# 4) Receive messages — notice only 2 messages exist (duplicate was dropped!) in exact FIFO order!
aws sqs receive-message --queue-url "$FIFO_URL" --max-number-of-messages 10 \
  --query "Messages[].Body" --output table
```

---

## 6. Cleanup

```bash
aws sqs delete-queue --queue-url "$Q_URL"
aws sqs delete-queue --queue-url "$MAIN_URL"
aws sqs delete-queue --queue-url "$DLQ_URL"
aws sqs delete-queue --queue-url "$FIFO_URL"
```

---

## 7. Cost & Common Mistakes

- **Cost:** Always Free Tier includes **1 million SQS requests/month**! After that, ~$0.40 per million Standard requests ($0.50 for FIFO).
- **Common Mistakes:**
  1. Using Short Polling (`WaitTimeSeconds=0`) in a tight `while True:` loop — burns millions of empty `ReceiveMessage` API calls and wastes money! Always use **Long Polling** (`20` seconds).
  2. Setting `VisibilityTimeout` shorter than your Lambda timeout (a second worker grabs the message while the first is still working!).
  3. Sending > 256 KB payloads directly into SQS (store large data in **S3** and send the S3 key in SQS).

---

## 8. Quick Quiz

1. What happens if a worker reads an SQS message and crashes before calling `DeleteMessage`? *(After the Visibility Timeout expires, the message reappears in the queue for retry — or moves to a DLQ after `maxReceiveCount`.)*
2. What suffix is mandatory for FIFO queue names? *(`.fifo`.)*
3. How do you reduce unnecessary empty SQS polling API calls? *(Enable Long Polling by setting `ReceiveMessageWaitTimeSeconds` up to 20 seconds.)*
