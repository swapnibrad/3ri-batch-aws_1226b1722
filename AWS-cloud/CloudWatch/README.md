# Amazon CloudWatch – Hands-on Guide for Interns

> **Goal:** Master observability in AWS! Learn CloudWatch Metrics, Logs & Logs Insights, Alarms, Dashboards, and SNS notifications through real organizational use cases and 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Publish Custom Metrics & Build a CloudWatch Metric Alarm + SNS Alert](#lab-1--publish-custom-metrics--build-a-cloudwatch-metric-alarm--sns-alert)
   - [Lab 2 – Push Application Logs & Query Errors with CloudWatch Logs Insights](#lab-2--push-application-logs--query-errors-with-cloudwatch-logs-insights)
   - [Lab 3 – Create a CloudWatch Dashboard via CLI](#lab-3--create-a-cloudwatch-dashboard-via-cli)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of Amazon CloudWatch as **your car's dashboard, black-box flight recorder, and check-engine warning light combined**:

| Real World | Amazon CloudWatch |
|------------|-------------------|
| Speedometer / temperature numbers over time | **CloudWatch Metrics** (`CPUUtilization`, `5XXErrors`) |
| Detailed diary of everything your app printed | **CloudWatch Logs** (Log Groups & Log Streams) |
| Fast SQL-like search across millions of log lines | **CloudWatch Logs Insights** |
| "Warning light + buzzer if engine temp > 100°C for 5 mins" | **CloudWatch Alarms** (triggers SNS / Auto Scaling) |
| Cockpit monitor combining all key gauges on one screen | **CloudWatch Dashboard** |

```
  [ EC2 / Lambda / RDS / Custom App ]
        |                  |
    (Metrics)            (Logs)
        v                  v
  [ CloudWatch ]     [ Log Groups ] ---> [ Logs Insights Query ]
        |
   (Threshold breached!)
        v
  [ CloudWatch Alarm ] ---> [ SNS Email / Slack ] or [ Auto Scaling ]
```

> **Say it simply:** *CloudWatch collects **metrics**, **logs**, and **traces** across all AWS resources so you can visualize health, search errors, and alert or auto-scale automatically.*

---

## 2. Core Concepts

- **Metrics:** Time-series numeric data organized by **Namespace** (e.g., `AWS/EC2`, `AWS/Lambda`, or your own `InternApp/Orders`), **Metric Name**, and **Dimensions** (e.g., `Environment=Prod`).
  - *Important Note:* Default EC2 metrics (CPU, Network, Disk I/O) do **NOT** include **Memory (RAM) or Disk Space Free** — you must install the **CloudWatch Agent** inside EC2 to collect RAM/Disk metrics!
- **Logs:**
  - **Log Group:** Folder for an app/service (e.g., `/aws/lambda/my-func`). **Always set a Retention Policy** (e.g., 14 or 30 days) — default is *Never Expire*!
  - **Log Stream:** Individual sequence of log events from one container/instance.
- **Alarms:** Watch a single metric (or metric math expression) over evaluation periods. States: `OK`, `ALARM`, `INSUFFICIENT_DATA`. Can trigger SNS, Auto Scaling, or EC2 Stop/Reboot actions.
- **Billing Alarms:** Create a Billing Alarm in **`us-east-1`** to get alerted whenever estimated AWS charges cross e.g. `$10`!

---

## 3. Real-World Organization Use Cases & Examples

1. **Proactive Incident Alerting (5xx Error / Latency Alarms)**
   - *Scenario:* Users experience HTTP 500 errors on the checkout API, and engineering shouldn't find out from Twitter.
   - *Solution:* Create a CloudWatch Alarm on `AWS/ApplicationELB -> HTTPCode_Target_5XX_Count > 5` for 2 minutes → sends SNS alert to on-call PagerDuty/Slack.
2. **Fast Root-Cause Debugging with Logs Insights**
   - *Scenario:* An API request timed out 10 minutes ago across 20 ECS containers.
   - *Solution:* Query `/ecs/orders-api` in **CloudWatch Logs Insights**: `fields @timestamp, @message | filter @message like /ERROR/ | sort @timestamp desc | limit 20`.
3. **FinOps Billing Guardrails**
   - *Scenario:* An intern accidentally leaves a GPU instance running over the weekend.
   - *Solution:* Set a CloudWatch Billing Alarm (`AWS/Billing -> EstimatedCharges > $5` in `us-east-1`) + AWS Budgets alert.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Publish Custom Metrics & Build a CloudWatch Metric Alarm + SNS Alert

**Objective:** Simulate an application emitting a custom business metric (`CheckoutErrors`), create an SNS topic, and attach a CloudWatch Alarm that fires into `ALARM` state when errors cross a threshold.

```bash
# 1) Create an SNS topic for the alarm
ALARM_TOPIC=$(aws sns create-topic --name intern-cw-alarms --query TopicArn --output text)

# 2) Create a CloudWatch Alarm watching custom metric "CheckoutErrors" >= 3
aws cloudwatch put-metric-alarm \
  --alarm-name "InternHighCheckoutErrors" \
  --alarm-description "Alert when CheckoutErrors >= 3 in 1 minute" \
  --namespace "InternApp/Payments" \
  --metric-name "CheckoutErrors" \
  --dimensions Name=Environment,Value=Dev \
  --statistic Sum \
  --period 60 \
  --evaluation-periods 1 \
  --threshold 3 \
  --comparison-operator GreaterThanOrEqualToThreshold \
  --treat-missing-data notBreaching \
  --alarm-actions "$ALARM_TOPIC"

# 3) Push 5 simulated error data points to CloudWatch
aws cloudwatch put-metric-data \
  --namespace "InternApp/Payments" \
  --metric-data '[{"MetricName":"CheckoutErrors","Dimensions":[{"Name":"Environment","Value":"Dev"}],"Value":5,"Unit":"Count"}]'

echo "Waiting 65s for CloudWatch Alarm evaluation..."
sleep 65

# 4) Verify alarm transitioned to ALARM state
aws cloudwatch describe-alarms --alarm-names "InternHighCheckoutErrors" \
  --query "MetricAlarms[0].{Name:AlarmName, State:StateValue, Reason:StateReason}" \
  --output json
```

---

### Lab 2 – Push Application Logs & Query Errors with CloudWatch Logs Insights

**Objective:** Create a Log Group with a 7-day retention policy, push sample app logs (INFO + ERROR), and query only `ERROR` lines using **Logs Insights**.

```bash
LOG_GROUP="/intern/demo-orders-api"
LOG_STREAM="app-instance-01"

# 1) Create Log Group + set 7-day retention (cost best practice!)
aws logs create-log-group --log-group-name "$LOG_GROUP"
aws logs put-retention-policy --log-group-name "$LOG_GROUP" --retention-in-days 7
aws logs create-log-stream --log-group-name "$LOG_GROUP" --log-stream-name "$LOG_STREAM"

# 2) Push sample JSON/text log events with current epoch milliseconds
NOW_MS=$(($(date +%s) * 1000))
aws logs put-log-events \
  --log-group-name "$LOG_GROUP" \
  --log-stream-name "$LOG_STREAM" \
  --log-events \
    "timestamp=$NOW_MS,message=\"INFO Order ORD-1001 processed in 42ms\"" \
    "timestamp=$((NOW_MS+1000)),message=\"ERROR Payment gateway timeout for ORD-1002\"" \
    "timestamp=$((NOW_MS+2000)),message=\"ERROR Invalid card token for ORD-1003\""

sleep 15

# 3) Run a CloudWatch Logs Insights query filtering only ERROR events
START_SEC=$(($(date +%s) - 300))
END_SEC=$(($(date +%s) + 60))

QID=$(aws logs start-query \
  --log-group-name "$LOG_GROUP" \
  --start-time "$START_SEC" \
  --end-time "$END_SEC" \
  --query-string 'fields @timestamp, @message | filter @message like /ERROR/ | sort @timestamp desc' \
  --query queryId --output text)

sleep 5
aws logs get-query-results --query-id "$QID" --query "results" --output json
```

---

### Lab 3 – Create a CloudWatch Dashboard via CLI

**Objective:** Create a reusable JSON CloudWatch Dashboard displaying our custom `CheckoutErrors` metric (useful for tracking deployments in Git!).

```bash
REGION=${AWS_DEFAULT_REGION:-us-east-1}

cat > dashboard.json <<EOF
{
  "widgets": [
    {
      "type": "metric",
      "x": 0, "y": 0, "width": 12, "height": 6,
      "properties": {
        "metrics": [
          [ "InternApp/Payments", "CheckoutErrors", "Environment", "Dev", { "stat": "Sum" } ]
        ],
        "period": 60,
        "region": "$REGION",
        "title": "Dev Checkout Errors (1-min Sum)"
      }
    }
  ]
}
EOF

aws cloudwatch put-dashboard \
  --dashboard-name "Intern-Ops-Dashboard" \
  --dashboard-body file://dashboard.json

aws cloudwatch list-dashboards --output table
```

---

## 6. Cleanup

```bash
aws cloudwatch delete-dashboards --dashboard-names "Intern-Ops-Dashboard"
aws cloudwatch delete-alarms --alarm-names "InternHighCheckoutErrors"
aws logs delete-log-group --log-group-name "$LOG_GROUP"
aws sns delete-topic --topic-arn "$ALARM_TOPIC"
rm -f dashboard.json
```

---

## 7. Cost & Common Mistakes

- **Cost:** Free Tier includes **10 custom metrics**, **10 alarms**, **5 GB log ingestion/month**, and **3 dashboards**.
- **Common Mistakes:**
  1. Leaving Log Group retention at **Never Expire** (logs accumulate forever and inflate monthly storage bills — always set 7/30/90 days!).
  2. Expecting EC2 **RAM** or **Disk Usage** alarms out-of-the-box without installing the **CloudWatch Agent**.
  3. Leaving `--treat-missing-data` as `missing` on sparse custom metrics, causing false-positive `INSUFFICIENT_DATA` noise.

---

## 8. Quick Quiz

1. Which two OS metrics are NOT collected by default on EC2 without installing the CloudWatch Agent? *(Memory/RAM utilization and Disk space usage.)*
2. What is the default retention setting for a newly created CloudWatch Log Group? *(Never expire.)*
3. In which region must you configure AWS Billing Alarms? *(`us-east-1` N. Virginia.)*
