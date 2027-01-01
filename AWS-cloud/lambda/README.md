# AWS Lambda – Hands-on Guide for Interns

> **Goal:** Master serverless compute on AWS! Understand event-driven execution, IAM execution roles, cold starts, environment variables, and integrations with API Gateway / S3 / DynamoDB through 3 hands-on labs.

---

## Table of Contents

1. [The Big Picture (Analogy)](#1-the-big-picture-analogy)
2. [Core Concepts](#2-core-concepts)
3. [Real-World Organization Use Cases & Examples](#3-real-world-organization-use-cases--examples)
4. [Prerequisites](#4-prerequisites)
5. [Hands-on Labs (3 Practices)](#5-hands-on-labs-3-practices)
   - [Lab 1 – Deploy & Invoke Your First Python Lambda Function (CLI + Function URL)](#lab-1--deploy--invoke-your-first-python-lambda-function-cli--function-url)
   - [Lab 2 – Scheduled Automation (EventBridge Cron Trigger)](#lab-2--scheduled-automation-eventbridge-cron-trigger)
   - [Lab 3 – Event-Driven File Processor (S3 Upload Triggers Lambda)](#lab-3--event-driven-file-processor-s3-upload-triggers-lambda)
6. [Cleanup](#6-cleanup)
7. [Cost & Common Mistakes](#7-cost--common-mistakes)
8. [Quick Quiz](#8-quick-quiz)

---

## 1. The Big Picture (Analogy)

Think of AWS Lambda like **hiring an on-demand Uber driver instead of owning a car**:

| Owning an EC2 Server | AWS Lambda (Serverless) |
|----------------------|-------------------------|
| You buy/rent the car 24/7 even while parked at night | You pay **only for the milliseconds** your code runs |
| You maintain oil, tires, OS security patches | AWS manages the OS, servers, and scaling automatically |
| If 1,000 people need rides at once, you run out of cars | AWS automatically spins up parallel execution environments |

```
  [ Trigger / Event Source ]          [ AWS Lambda ]              [ Downstream ]
  - API Gateway / Function URL  --->  lambda_handler(event, ctx)  ---> DynamoDB / S3
  - S3 Object Created           --->  (Runs up to 15 mins max)   ---> SNS Email/SMS
  - EventBridge Schedule (Cron) --->  Logs to CloudWatch         ---> Third-party API
  - SQS / DynamoDB Streams
```

> **Say it simply:** *Upload your function code, attach an event trigger, and AWS runs and scales it automatically—charging $0 when idle.*

---

## 2. Core Concepts

- **Handler Function:** Entry point `def lambda_handler(event, context):`
  - `event`: JSON payload from the trigger (HTTP request, S3 filename, SQS message).
  - `context`: Runtime metadata (function name, remaining execution time, request ID).
- **Execution Role:** Every Lambda needs an **IAM Role** defining what AWS services the code is allowed to call (plus `AWSLambdaBasicExecutionRole` to write logs to CloudWatch).
- **Limits to Know:**
  - Maximum execution timeout: **15 minutes (900 seconds)**.
  - Memory configurable from **128 MB to 10,240 MB** (CPU scales proportionally with memory!).
  - Ephemeral `/tmp` storage: up to **10 GB**.
- **Cold Start:** First invocation (or scale-out) allocates a microVM and initializes runtime + imports (~100ms–1s+). Subsequent warm invocations reuse the environment. Keep packages small and initialize SDK clients (like `boto3.client(...)`) **outside** `lambda_handler` so warm invocations reuse connections!
- **Runtimes:** Python, Node.js, Java, Go, .NET, Ruby, or custom Docker container images (up to 10 GB).

---

## 3. Real-World Organization Use Cases & Examples

1. **Image/Document Processing Pipeline**
   - *Scenario:* Users upload 5 MB profile photos or raw CSV reports to S3.
   - *Solution:* S3 fires an event triggering Lambda to resize thumbnails, scan metadata, or parse CSV rows into DynamoDB automatically.
2. **Serverless REST APIs & Webhooks**
   - *Scenario:* Building a microservice endpoint (`/api/orders`) or receiving Stripe/GitHub webhooks without running 24/7 EC2 servers.
   - *Solution:* **Amazon API Gateway** (or Lambda Function URL) routes HTTPS requests straight to Lambda.
3. **FinOps Cost-Saving Automation (Dev Server Auto-Stop)**
   - *Scenario:* Developers forget to turn off EC2/RDS test instances at 7 PM, wasting thousands per month.
   - *Solution:* An **EventBridge cron rule** invokes a Python Lambda every evening at 7 PM to stop all EC2 instances tagged `Environment=Dev`.
4. **Security & Compliance Auto-Remediation**
   - *Scenario:* Someone accidentally makes an S3 bucket public or opens SSH port 22 to `0.0.0.0/0`.
   - *Solution:* AWS Config / EventBridge triggers a Lambda within seconds to revert the insecure rule and send an SNS alert to the security team.

---

## 4. Prerequisites

- AWS CLI v2 or AWS CloudShell.
- `zip` utility (available in CloudShell / Linux / macOS; on Windows PowerShell use `Compress-Archive`).

---

## 5. Hands-on Labs (3 Practices)

### Lab 1 – Deploy & Invoke Your First Python Lambda Function (CLI + Function URL)

**Objective:** Create a basic execution IAM role, package a Python Lambda function, invoke it via CLI, and expose it via an HTTPS **Lambda Function URL**.

```bash
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION=${AWS_DEFAULT_REGION:-us-east-1}
FUNC_NAME="intern-hello-lambda"

# 1) Create IAM Execution Role for Lambda
cat > lambda-trust.json <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Service": "lambda.amazonaws.com" },
    "Action": "sts:AssumeRole"
  }]
}
EOF

aws iam create-role --role-name InternLambdaBasicRole \
  --assume-role-policy-document file://lambda-trust.json

aws iam attach-role-policy --role-name InternLambdaBasicRole \
  --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole

echo "Waiting 10s for IAM role propagation..."
sleep 10

# 2) Write Python Lambda code
cat > lambda_function.py <<'EOF'
import json
import os
from datetime import datetime, timezone

def lambda_handler(event, context):
    # Supports both direct CLI invoke and Function URL HTTP query params
    query = event.get("queryStringParameters") or {}
    name = event.get("name") or query.get("name") or "Intern"
    org = os.environ.get("ORG_NAME", "Our Engineering Org")

    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({
            "message": f"Welcome to {org}, {name}!",
            "utc_time": datetime.now(timezone.utc).isoformat(),
            "request_id": context.aws_request_id
        })
    }
EOF

zip function.zip lambda_function.py

# 3) Create the Lambda function
aws lambda create-function \
  --function-name "$FUNC_NAME" \
  --runtime python3.12 \
  --role "arn:aws:iam::${ACCOUNT_ID}:role/InternLambdaBasicRole" \
  --handler lambda_function.lambda_handler \
  --zip-file fileb://function.zip \
  --environment "Variables={ORG_NAME=AcmeCloud}"

# 4) Invoke directly via AWS CLI
aws lambda invoke \
  --function-name "$FUNC_NAME" \
  --cli-binary-format raw-in-base64-out \
  --payload '{"name":"Asha"}' \
  response.json && cat response.json

# 5) Create a public HTTPS Function URL and test with curl
FUNC_URL=$(aws lambda create-function-url-config \
  --function-name "$FUNC_NAME" \
  --auth-type NONE \
  --query FunctionUrl --output text)

aws lambda add-permission \
  --function-name "$FUNC_NAME" \
  --statement-id FunctionURLAllowPublicAccess \
  --action lambda:InvokeFunctionUrl \
  --principal "*" \
  --function-url-auth-type NONE

curl -s "${FUNC_URL}?name=Ravi"
```

**Explain it:** Why did we add `AWSLambdaBasicExecutionRole`? *(Without it, Lambda cannot create log groups or write `print()` / logging output to Amazon CloudWatch Logs.)*

---

### Lab 2 – Scheduled Automation (EventBridge Cron Trigger)

**Objective:** Automatically trigger a Lambda function every 2 minutes using **Amazon EventBridge** (simulating a daily cleanup or health-check job) and verify logs in CloudWatch.

```bash
# 1) Create an EventBridge scheduled rule (every 2 minutes)
RULE_ARN=$(aws events put-rule \
  --name intern-healthcheck-schedule \
  --schedule-expression "rate(2 minutes)" \
  --state ENABLED \
  --query RuleArn --output text)

# 2) Allow EventBridge to invoke our Lambda
aws lambda add-permission \
  --function-name "$FUNC_NAME" \
  --statement-id AllowEventBridgeInvoke \
  --action lambda:InvokeFunction \
  --principal events.amazonaws.com \
  --source-arn "$RULE_ARN"

# 3) Attach the Lambda as the target of the rule
FUNC_ARN=$(aws lambda get-function --function-name "$FUNC_NAME" --query Configuration.FunctionArn --output text)

aws events put-targets \
  --rule intern-healthcheck-schedule \
  --targets "Id=1,Arn=$FUNC_ARN"

echo "Scheduled! Wait ~2-3 minutes, then check CloudWatch Logs:"
sleep 130
aws logs tail "/aws/lambda/$FUNC_NAME" --since 5m
```

*(Note: After verifying, disable or delete the rule in Cleanup so it doesn't keep running every 2 minutes.)*

---

### Lab 3 – Event-Driven File Processor (S3 Upload Triggers Lambda)

**Objective:** Whenever a `.txt` or `.csv` file is uploaded to an S3 bucket, automatically trigger a Lambda that logs the filename, size, and uploader metadata.

```bash
BUCKET="org-lambda-trigger-$RANDOM$RANDOM"
if [ "$REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$BUCKET"
else
  aws s3api create-bucket --bucket "$BUCKET" --create-bucket-configuration LocationConstraint="$REGION"
fi

# 1) Write an S3 event processor Lambda
cat > s3_processor.py <<'EOF'
import json

def lambda_handler(event, context):
    for record in event.get("Records", []):
        bucket = record["s3"]["bucket"]["name"]
        key = record["s3"]["object"]["key"]
        size = record["s3"]["object"].get("size", 0)
        print(f"[AUTO-PROCESSOR] New file uploaded -> s3://{bucket}/{key} ({size} bytes)")
    return {"status": "processed"}
EOF

zip s3_processor.zip s3_processor.py

S3_FUNC="intern-s3-processor"
S3_FUNC_ARN=$(aws lambda create-function \
  --function-name "$S3_FUNC" \
  --runtime python3.12 \
  --role "arn:aws:iam::${ACCOUNT_ID}:role/InternLambdaBasicRole" \
  --handler s3_processor.lambda_handler \
  --zip-file fileb://s3_processor.zip \
  --query FunctionArn --output text)

# 2) Grant S3 permission to invoke this Lambda
aws lambda add-permission \
  --function-name "$S3_FUNC" \
  --statement-id AllowS3Invoke \
  --action lambda:InvokeFunction \
  --principal s3.amazonaws.com \
  --source-arn "arn:aws:s3:::$BUCKET" \
  --source-account "$ACCOUNT_ID"

# 3) Configure S3 Event Notification
cat > s3-notify.json <<EOF
{
  "LambdaFunctionConfigurations": [
    {
      "LambdaFunctionArn": "$S3_FUNC_ARN",
      "Events": ["s3:ObjectCreated:*"]
    }
  ]
}
EOF

aws s3api put-bucket-notification-configuration \
  --bucket "$BUCKET" \
  --notification-configuration file://s3-notify.json

# 4) Test by uploading a file and checking CloudWatch Logs!
echo "id,name,role" > team.csv
aws s3 cp team.csv "s3://$BUCKET/uploads/team.csv"

sleep 15
aws logs tail "/aws/lambda/$S3_FUNC" --since 2m
```

**Explain it:** How does Lambda know *which* file was uploaded? *(S3 passes a JSON `event` containing `Records[0].s3.bucket.name` and `Records[0].s3.object.key`.)*

---

## 6. Cleanup

```bash
aws events remove-targets --rule intern-healthcheck-schedule --ids 1
aws events delete-rule --name intern-healthcheck-schedule

aws lambda delete-function-url-config --function-name "$FUNC_NAME"
aws lambda delete-function --function-name "$FUNC_NAME"
aws lambda delete-function --function-name "$S3_FUNC"

aws s3 rb "s3://$BUCKET" --force

aws iam detach-role-policy --role-name InternLambdaBasicRole \
  --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole
aws iam delete-role --role-name InternLambdaBasicRole

rm -f lambda-trust.json lambda_function.py function.zip response.json s3_processor.py s3_processor.zip s3-notify.json team.csv
```

---

## 7. Cost & Common Mistakes

- **Cost:** Always Free Tier includes **1 million requests/month** and **400,000 GB-seconds** of compute time! You pay $0 when your function isn't running.
- **Common Mistakes:**
  1. Creating an **infinite S3 loop**: Lambda triggered on S3 upload writes its output file back into the *same* S3 bucket/prefix, triggering itself infinitely and causing a huge bill! *(Always use a separate output bucket or prefix filter like `input/` → `output/`.)*
  2. Creating `boto3.client(...)` inside `lambda_handler` instead of outside at module scope (slower warm runs).
  3. Trying to run jobs longer than **15 minutes** (use **ECS Fargate** or **AWS Step Functions** for long workflows).
  4. Putting a Lambda inside a VPC without a NAT Gateway when it needs to call public internet APIs.

---

## 8. Quick Quiz

1. What is the maximum execution timeout of an AWS Lambda function? *(15 minutes / 900 seconds.)*
2. What is a "cold start", and how do you minimize it? *(Delay when AWS spins up a fresh execution environment; minimize by keeping deployment packages lean, initializing SDK clients outside the handler, or using Provisioned Concurrency.)*
3. How do you prevent an infinite loop when Lambda is triggered by S3? *(Use prefix/suffix filters or write output to a different bucket.)*
