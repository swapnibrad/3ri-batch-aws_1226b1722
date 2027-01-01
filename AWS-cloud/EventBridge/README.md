# Amazon EventBridge – Hands-on Guide for Interns

> **Goal:** Understand serverless event-driven architecture in AWS! Learn Event Buses (Default, Custom, Partner), Event Rules & Patterns, Schedules (Cron/Rate), and Event Targets through real organizational scenarios and 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Build a Custom Event Bus & Content-Filtered Rule Routing to SQS](#lab-1--build-a-custom-event-bus--content-filtered-rule-routing-to-sqs)
   - [Lab 2 – React Automatically to AWS State Changes (Security Guardrail Event Rule)](#lab-2--react-automatically-to-aws-state-changes-security-guardrail-event-rule)
   - [Lab 3 – Create a One-Time or Recurring Cron Job with EventBridge Scheduler](#lab-3--create-a-one-time-or-recurring-cron-job-with-eventbridge-scheduler)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon EventBridge as **the central smart postal sorting hub for your entire AWS account and apps**:

| Real World | Amazon EventBridge |
|------------|--------------------|
| Central post office receiving letters from AWS, SaaS, & your apps | **Event Bus** |
| Smart sorting rules: *"If JSON says `amount > 1000`, route to Fraud Dept"* | **EventBridge Rule & Event Pattern** |
| The departments receiving sorted envelopes | **Targets** (Lambda, SQS, SNS, Step Functions, API Destinations) |
| An alarm clock ringing every weekday at 9:00 AM | **EventBridge Scheduler** |

```
  [ Sources ]                        [ EventBridge Bus ]            [ Targets ]
  - AWS Services (EC2, S3, KMS) ---> (Matches JSON Rules)  ------> Lambda / Step Functions
  - Custom Microservices (`PutEvents`)                     ------> SQS / SNS
  - SaaS Apps (Auth0, Datadog, Stripe)                     ------> External HTTP Webhook
  - EventBridge Scheduler (Cron)                           ------> CloudWatch Logs
```

> **Say it simply:** *EventBridge is a serverless **event router** that matches JSON events from AWS services, SaaS partners, or your own apps against smart rules and routes them to targets.*

---

## 2. Core Concepts

- **Event Buses:**
  - **Default Event Bus:** Receives events automatically from **all AWS services** (e.g., `EC2 Instance State-change Notification`, `KMS CMK Rotation`, `S3 Object Created`).
  - **Custom Event Bus:** Created for your own application domain events (e.g., `orders-bus`).
  - **Partner Event Bus:** Receives events directly from SaaS providers (Stripe, Datadog, Zendesk, Shopify) without managing webhook servers!
- **Event Patterns (Deep JSON Filtering!):** Unlike SNS (which filters mainly on flat attributes), EventBridge rules can inspect **any nested field** in the JSON event body—using exact match, prefix, numeric range (`>= 1000`), `anything-but`, or `exists`!
- **EventBridge Scheduler:** Standalone modern scheduler supporting **millions** of one-time or recurring cron/rate schedules with **time-zone awareness** (e.g., `America/New_York` with daylight saving!), flexible time windows, and automatic retries + DLQs.
- **Schema Registry & Archive/Replay:** EventBridge can record events into an **Archive** so you can **Replay** last week's production events into a fixed bug-free microservice!

---

## 3. Real-World Organization Use Cases & Examples

1. **Decoupled Microservices Event Bus (No Spaghetti Code)**
   - *Scenario:* The Orders service shouldn't need to hardcode calls to Loyalty, Shipping, Fraud, and Emails.
   - *Solution:* Orders publishes `OrderCreated` to a Custom Event Bus. Fraud listens for `{"detail": {"totalAmount": [{"numeric": [">", 500]}]}}`; Loyalty listens for `OrderCompleted`.
2. **Real-Time Security & FinOps Guardrails (Default Bus)**
   - *Scenario:* Whenever an EC2 instance enters `running` state with an unapproved expensive instance type (`p4d.24xlarge`), alert Security immediately.
   - *Solution:* EventBridge Rule on the Default Bus watches `source: ["aws.ec2"]`, `detail-type: ["EC2 Instance State-change Notification"]` and triggers an SNS alert or auto-stops it via Lambda!
3. **Time-Zone-Aware Scheduled Reminders & Nightly Shutoffs**
   - *Scenario:* Send an automated reminder 1 hour before a customer's appointment in their local timezone, or shut down dev RDS/EC2 every weekday at 7:00 PM IST.
   - *Solution:* **EventBridge Scheduler** schedules one-time or cron tasks with exact `ScheduleExpressionTimezone` and built-in retry/DLQ support.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Build a Custom Event Bus & Content-Filtered Rule Routing to SQS

**Objective:** Create a custom Event Bus (`intern-app-bus`), create a rule matching **high-value orders (`amount >= 500`)**, send two test events (`120` and `950`), and prove only the `950` event reaches the Fraud SQS Queue!

```bash
# 1) Create a Custom Event Bus & an SQS Target Queue
aws events create-event-bus --name intern-app-bus

FRAUD_Q_URL=$(aws sqs create-queue --queue-name intern-fraud-review-q --query QueueUrl --output text)
FRAUD_Q_ARN=$(aws sqs get-queue-attributes --queue-url "$FRAUD_Q_URL" --attribute-names QueueArn --query Attributes.QueueArn --output text)

# 2) Allow EventBridge to send messages to the SQS queue
cat > eb-sqs-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Service": "events.amazonaws.com" },
    "Action": "sqs:SendMessage",
    "Resource": "$FRAUD_Q_ARN"
  }]
}
EOF
python3 -c "import json,subprocess; p=json.dumps(json.load(open('eb-sqs-policy.json'))); subprocess.run(['aws','sqs','set-queue-attributes','--queue-url','$FRAUD_Q_URL','--attributes',json.dumps({'Policy':p})], check=True)"

# 3) Create an EventBridge Rule filtering nested numeric amount >= 500
aws events put-rule \
  --name "HighValueOrderRule" \
  --event-bus-name "intern-app-bus" \
  --event-pattern '{
    "source": ["org.orders"],
    "detail-type": ["OrderPlaced"],
    "detail": {
      "amount": [{ "numeric": [">=", 500] }]
    }
  }'

aws events put-targets \
  --rule "HighValueOrderRule" \
  --event-bus-name "intern-app-bus" \
  --targets "Id=FraudSQS,Arn=$FRAUD_Q_ARN"

# 4) Publish TWO events: $120 (ignored!) and $950 (matched!)
aws events put-events --entries '[
  {"EventBusName":"intern-app-bus","Source":"org.orders","DetailType":"OrderPlaced","Detail":"{\"orderId\":\"ORD-1\",\"amount\":120}"},
  {"EventBusName":"intern-app-bus","Source":"org.orders","DetailType":"OrderPlaced","Detail":"{\"orderId\":\"ORD-2\",\"amount\":950}"}
]'

sleep 3
# 5) Check SQS — only ORD-2 ($950) arrived!
aws sqs receive-message --queue-url "$FRAUD_Q_URL" --max-number-of-messages 5 --query "Messages[].Body"
```

---

### Lab 2 – React Automatically to AWS Service State Changes (Default Bus)

**Objective:** Create a Rule on the **Default Event Bus** that listens for **CloudFormation Stack or EC2 State Changes** and writes matching events to CloudWatch Logs for instant auditing.

```bash
# 1) Create a CloudWatch Log Group as the audit target
EB_LOG_GRP="/aws/events/intern-aws-state-audit"
aws logs create-log-group --log-group-name "$EB_LOG_GRP"
aws logs put-retention-policy --log-group-name "$EB_LOG_GRP" --retention-in-days 7

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION=${AWS_DEFAULT_REGION:-us-east-1}

# 2) Create a Rule watching EC2 Instance State Changes (running/terminated)
aws events put-rule \
  --name "InternEC2StateAuditRule" \
  --event-pattern '{
    "source": ["aws.ec2"],
    "detail-type": ["EC2 Instance State-change Notification"],
    "detail": { "state": ["running", "terminated"] }
  }'

# 3) Attach CloudWatch Logs as the target (and validate pattern with test-event-pattern!)
aws events put-targets \
  --rule "InternEC2StateAuditRule" \
  --targets "Id=CWLogTarget,Arn=arn:aws:logs:${REGION}:${ACCOUNT_ID}:log-group:${EB_LOG_GRP}"

# 4) Verify our JSON pattern matches a sample EC2 event using test-event-pattern!
aws events test-event-pattern \
  --event-pattern '{"source":["aws.ec2"],"detail-type":["EC2 Instance State-change Notification"],"detail":{"state":["running","terminated"]}}' \
  --event '{"id":"1","source":"aws.ec2","detail-type":"EC2 Instance State-change Notification","account":"123456789012","time":"2025-01-01T00:00:00Z","region":"us-east-1","detail":{"instance-id":"i-12345","state":"running"}}'
# Expected output: true!
```

---

### Lab 3 – Create a Time-Zone-Aware Cron Schedule with EventBridge Scheduler

**Objective:** Use **EventBridge Scheduler** (the modern cron engine) to schedule a recurring weekday 7:00 PM IST target (`sqs:sendMessage`) with an IAM execution role.

```bash
# 1) Create IAM Role allowing scheduler.amazonaws.com to send to our SQS queue
cat > sched-trust.json <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Service": "scheduler.amazonaws.com" },
    "Action": "sts:AssumeRole"
  }]
}
EOF

aws iam create-role --role-name InternSchedulerRole --assume-role-policy-document file://sched-trust.json
aws iam put-role-policy --role-name InternSchedulerRole --policy-name SendToSQS \
  --policy-document "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sqs:SendMessage\",\"Resource\":\"$FRAUD_Q_ARN\"}]}"
sleep 10

# 2) Create a Time-Zone-Aware Cron Schedule (Mon-Fri at 19:00 Asia/Kolkata)
aws scheduler create-schedule \
  --name "intern-weekday-dev-stop-reminder" \
  --schedule-expression "cron(0 19 ? * MON-FRI *)" \
  --schedule-expression-timezone "Asia/Kolkata" \
  --flexible-time-window '{"Mode":"OFF"}' \
  --target "{\"Arn\":\"$FRAUD_Q_ARN\",\"RoleArn\":\"arn:aws:iam::${ACCOUNT_ID}:role/InternSchedulerRole\",\"Input\":\"{\\\"reminder\\\":\\\"Shut down dev instances!\\\"}\"}"

aws scheduler get-schedule --name "intern-weekday-dev-stop-reminder" \
  --query "{Name:Name, Cron:ScheduleExpression, TZ:ScheduleExpressionTimezone, State:State}"
```

---

## 6. Cleanup

```bash
aws scheduler delete-schedule --name "intern-weekday-dev-stop-reminder"
aws iam delete-role-policy --role-name InternSchedulerRole --policy-name SendToSQS
aws iam delete-role --role-name InternSchedulerRole

aws events remove-targets --rule "HighValueOrderRule" --event-bus-name "intern-app-bus" --ids FraudSQS
aws events delete-rule --name "HighValueOrderRule" --event-bus-name "intern-app-bus"
aws events delete-event-bus --name "intern-app-bus"

aws events remove-targets --rule "InternEC2StateAuditRule" --ids CWLogTarget
aws events delete-rule --name "InternEC2StateAuditRule"

aws logs delete-log-group --log-group-name "$EB_LOG_GRP"
aws sqs delete-queue --queue-url "$FRAUD_Q_URL"

rm -f eb-sqs-policy.json sched-trust.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** AWS service events on the Default Bus are **Free**! Custom events cost **$1.00 per million events**. EventBridge Scheduler includes **14 million free invocations/month** in Always Free Tier!
- **Common Mistakes:**
  1. Confusing **SNS vs EventBridge**: Use SNS for simple high-fan-out push/email/SMS alerts; use **EventBridge** when you need deep JSON content filtering, AWS state-change rules, SaaS partner integrations, or schema archive/replay.
  2. Forgetting to create a target resource permission (like SQS Queue Policy) or IAM Role (for Scheduler) — events silently fail to deliver unless a DLQ is attached!
  3. Using `cron()` expressions without specifying `ScheduleExpressionTimezone` in EventBridge Scheduler (defaults to UTC!).

---

## 8. Quick Quiz

1. Which EventBridge Event Bus receives events from EC2, S3, and KMS automatically? *(The Default Event Bus.)*
2. How does EventBridge Scheduler improve over classic CloudWatch/EventBridge Cron Rules? *(Supports millions of schedules, one-time schedules, built-in time zones like `Asia/Kolkata`, and native retries/DLQs.)*
3. How can you test if an EventBridge JSON pattern will match a sample event before deploying? *(Run `aws events test-event-pattern`.)*
