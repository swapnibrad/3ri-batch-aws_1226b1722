# Amazon SNS (Simple Notification Service) – Hands-on Guide for Interns

> **Goal:** Understand Pub/Sub (Publish/Subscribe) messaging in AWS. Learn how Topics, Subscriptions, Fan-Out (SNS → SQS), Message Filtering, and Alerts work through organization examples and 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Create an SNS Topic, Subscribe Your Email & Publish an Alert](#lab-1--create-an-sns-topic-subscribe-your-email--publish-an-alert)
   - [Lab 2 – SNS Fan-Out Pattern (One SNS Message → Multiple SQS Queues)](#lab-2--sns-fan-out-pattern-one-sns-message--multiple-sqs-queues)
   - [Lab 3 – SNS Subscription Filter Policies (Route Only Relevant Messages)](#lab-3--sns-subscription-filter-policies-route-only-relevant-messages)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon SNS as a **megaphone or company broadcast radio channel**:

| Real World | Amazon SNS |
|------------|------------|
| The radio station / announcement channel | **SNS Topic** |
| Speaker talking into the microphone once | **Publisher** (`sns:Publish`) |
| Listeners tuned in via email, SMS, or automated desks | **Subscribers** (Email, SQS, Lambda, HTTPS) |
| One announcement reaching 5 teams simultaneously | **Fan-Out Pattern** |
| "Only alert the Billing team if the tag says `priority=high`" | **Subscription Filter Policy** |

```
                          [ Publisher ]
                     (App / CloudWatch Alarm)
                                |
                          Publish once
                                v
                   [ SNS Topic: order-events ]
                                |
         +----------------------+----------------------+
         |                      |                      |
         v                      v                      v
  [ SQS: Inventory ]     [ SQS: Billing ]       [ Email / Lambda ]
  (Updates stock)       (Generates invoice)    (Notifies Ops team)
```

> **Say it simply:** *SNS is a **push-based Pub/Sub** service: publish a message once to a Topic, and SNS delivers copies to all subscribers immediately.*

---

## 2. Core Concepts

- **SNS Topic:** A logical access point and communication channel. Publishers send messages to a Topic ARN.
- **Supported Subscriber Protocols:**
  - **A2A (Application-to-Application):** Amazon SQS, AWS Lambda, HTTPS webhooks, Amazon Kinesis Data Firehose.
  - **A2P (Application-to-Person):** Email, Email-JSON, SMS, Mobile Push (APNs/FCM).
- **SNS vs SQS (Crucial Interview Question!):**
  - **SNS** = **Push** (Pub/Sub). Fires immediately to many subscribers; no long-term storage if a subscriber is down (unless paired with SQS or DLQ).
  - **SQS** = **Pull** (Queue). Stores messages safely up to 14 days until a single worker polls and processes them.
  - **Best Practice (Fan-Out):** Publish to **SNS**, subscribe multiple **SQS queues**. Now you get *both* broadcast fan-out AND durable queue buffering!
- **Message Filtering:** JSON filter policies attached to a subscription check `MessageAttributes` so each subscriber receives only the events it cares about.
- **Standard vs FIFO Topics:** Standard = best-effort ordering, high throughput; FIFO = strict order & deduplication (can only deliver to FIFO SQS queues).

---

## 3. Real-World Organization Use Cases & Examples

1. **Production Incident & CloudWatch Alarm Alerts**
   - *Scenario:* Production API latency spikes or a billing budget crosses 80%.
   - *Solution:* CloudWatch Alarm publishes to an `ops-alerts` SNS Topic subscribed by on-call engineers' emails, Slack/PagerDuty HTTPS webhooks, and SMS.
2. **E-Commerce Order Fan-Out Microservices**
   - *Scenario:* When a customer places an order, 3 independent services must react: Inventory, Email Receipts, and Analytics. If the checkout API calls all 3 synchronously, checkout becomes slow and fragile.
   - *Solution:* Checkout publishes one `"OrderPlaced"` event to an SNS Topic; Inventory SQS, Receipt Lambda, and Analytics SQS each process their own copy independently.
3. **Selective Routing with Filter Policies**
   - *Scenario:* A single `support-tickets` topic receives tickets for `billing`, `technical`, and `security`.
   - *Solution:* Attach a filter policy `{"department": ["security"]}` to the Security team's SQS subscription so they aren't spammed with billing tickets.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- A valid email address you can open during Lab 1 to click the AWS confirmation link.

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Create an SNS Topic, Subscribe Your Email & Publish an Alert

**Objective:** Create a topic, subscribe your email, confirm the subscription, and send an alert from the CLI.

```bash
# 1) Create an SNS Topic
TOPIC_ARN=$(aws sns create-topic --name intern-ops-alerts --query TopicArn --output text)
echo "Topic ARN: $TOPIC_ARN"

# 2) Subscribe your email (replace with your real email!)
MY_EMAIL="your-email@example.com"
aws sns subscribe \
  --topic-arn "$TOPIC_ARN" \
  --protocol email \
  --notification-endpoint "$MY_EMAIL"

echo "Check your inbox (and Spam folder) and click 'Confirm subscription'!"
read -p "Press Enter AFTER clicking Confirm subscription in your email..."

# 3) Publish a test alert
aws sns publish \
  --topic-arn "$TOPIC_ARN" \
  --subject "[TEST ALERT] Intern Lab Notification" \
  --message "CPU utilization on dev-server-01 reached 92%. Please investigate."
```

**Verify:** Check your email inbox — you should receive the alert within seconds!

**Explain it:** Why does AWS require you to click "Confirm subscription" before sending messages to an email? *(To prevent someone from using AWS SNS to spam random people's inboxes.)*

---

### Lab 2 – SNS Fan-Out Pattern (One SNS Message → Multiple SQS Queues)

**Objective:** Build the classic **SNS → SQS Fan-Out** architecture where a single `aws sns publish` delivers a copy to *two* separate SQS queues simultaneously.

```bash
# 1) Create an Order Events SNS topic and two SQS queues
ORDER_TOPIC=$(aws sns create-topic --name intern-order-events --query TopicArn --output text)
Q_INVENTORY=$(aws sqs create-queue --queue-name intern-inventory-q --query QueueUrl --output text)
Q_BILLING=$(aws sqs create-queue --queue-name intern-billing-q --query QueueUrl --output text)

Q_INV_ARN=$(aws sqs get-queue-attributes --queue-url "$Q_INVENTORY" --attribute-names QueueArn --query Attributes.QueueArn --output text)
Q_BILL_ARN=$(aws sqs get-queue-attributes --queue-url "$Q_BILLING" --attribute-names QueueArn --query Attributes.QueueArn --output text)

# 2) Allow the SNS topic to send messages into both SQS queues (Queue Policies)
for Q_PAIR in "$Q_INVENTORY|$Q_INV_ARN" "$Q_BILLING|$Q_BILL_ARN"; do
  Q_URL="${Q_PAIR%|*}"
  Q_ARN="${Q_PAIR#*|}"
  cat > sqs-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Service": "sns.amazonaws.com" },
    "Action": "sqs:SendMessage",
    "Resource": "$Q_ARN",
    "Condition": { "ArnEquals": { "aws:SourceArn": "$ORDER_TOPIC" } }
  }]
}
EOF
  python3 -c "import json,subprocess; p=json.dumps(json.load(open('sqs-policy.json'))); subprocess.run(['aws','sqs','set-queue-attributes','--queue-url','$Q_URL','--attributes',json.dumps({'Policy':p})], check=True)"
done

# 3) Subscribe both SQS queues to the SNS topic
SUB_INV=$(aws sns subscribe --topic-arn "$ORDER_TOPIC" --protocol sqs --notification-endpoint "$Q_INV_ARN" --query SubscriptionArn --output text)
SUB_BILL=$(aws sns subscribe --topic-arn "$ORDER_TOPIC" --protocol sqs --notification-endpoint "$Q_BILL_ARN" --query SubscriptionArn --output text)

# 4) Publish ONE message to SNS
aws sns publish --topic-arn "$ORDER_TOPIC" \
  --message '{"orderId":"ORD-5001","amount":149.99,"status":"CREATED"}'

# 5) Poll BOTH queues to prove both received a copy!
echo "--- Inventory Queue ---"
aws sqs receive-message --queue-url "$Q_INVENTORY" --query "Messages[0].Body"
echo "--- Billing Queue ---"
aws sqs receive-message --queue-url "$Q_BILLING" --query "Messages[0].Body"
```

---

### Lab 3 – SNS Subscription Filter Policies (Route Only Relevant Messages)

**Objective:** Add a **Filter Policy** to the Billing queue subscription so it *only* receives messages where `event_type == "payment"`, ignoring `shipped` events.

```bash
# 1) Apply filter policy to the Billing subscription
aws sns set-subscription-attributes \
  --subscription-arn "$SUB_BILL" \
  --attribute-name FilterPolicy \
  --attribute-value '{"event_type": ["payment"]}'

# 2) Purge old messages from both queues first
aws sqs purge-queue --queue-url "$Q_INVENTORY"
aws sqs purge-queue --queue-url "$Q_BILLING"
sleep 2

# 3) Publish a "shipped" event (Inventory should get it; Billing should NOT)
aws sns publish --topic-arn "$ORDER_TOPIC" \
  --message '{"orderId":"ORD-5002"}' \
  --message-attributes '{"event_type":{"DataType":"String","StringValue":"shipped"}}'

sleep 2
echo "Inventory count (expect 1):"
aws sqs get-queue-attributes --queue-url "$Q_INVENTORY" --attribute-names ApproximateNumberOfMessages --output table

echo "Billing count (expect 0 - filtered out!):"
aws sqs get-queue-attributes --queue-url "$Q_BILLING" --attribute-names ApproximateNumberOfMessages --output table
```

**Explain it:** Why do message filtering in SNS instead of inside the Billing consumer code? *(It saves compute cost, network traffic, and keeps microservices cleaner because unwanted messages never enter the Billing queue.)*

---

## 6. Cleanup

```bash
aws sns delete-topic --topic-arn "$TOPIC_ARN"
aws sns delete-topic --topic-arn "$ORDER_TOPIC"
aws sqs delete-queue --queue-url "$Q_INVENTORY"
aws sqs delete-queue --queue-url "$Q_BILLING"
rm -f sqs-policy.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** First **1 million SNS publishes/month** and 1,000 email notifications/month are in the Always Free Tier. SQS deliveries from SNS are free for the SNS delivery side (standard SQS request pricing applies).
- **Common Mistakes:**
  1. Subscribing an SQS queue to SNS without updating the **SQS Queue Access Policy** to allow `sns:SendMessage` — messages silently fail to arrive!
  2. Trying to filter on fields inside the JSON `Message` body by default instead of `MessageAttributes` (unless `FilterPolicyScope` is explicitly set to `MessageBody`).
  3. Sending sensitive secrets in SNS emails/SMS (SNS A2P channels like Email/SMS are not end-to-end encrypted).

---

## 8. Quick Quiz

1. What is the core difference between Amazon SNS and Amazon SQS? *(SNS is push-based Pub/Sub to many subscribers; SQS is pull-based message queuing for durable worker consumption.)*
2. Why combine SNS + SQS (Fan-Out)? *(Broadcast one event to multiple decoupled microservices while each service buffers work safely in its own queue.)*
3. How do you ensure a subscriber only receives a subset of messages published to a topic? *(Attach an SNS Subscription Filter Policy.)*
