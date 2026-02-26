# AggieBrief – AWS Backend Setup

## 1. DynamoDB Table

Create one table:

### aggiebrief-interviews
| Setting | Value |
|---------|-------|
| Partition key | `id` (String) |

No sort key needed.

---

## 2. Lambda Function

1. Create a Lambda function (Python 3.12 runtime)
2. Upload `lambda_function.py` — no dependencies, stdlib only
3. Set the handler to `lambda_function.handler`

### Environment Variables
| Key | Value |
|-----|-------|
| `INTERVIEWS_TABLE` | `aggiebrief-interviews` |

### IAM Permissions
Give the Lambda role these DynamoDB actions on the table:
```json
{
  "Effect": "Allow",
  "Action": [
    "dynamodb:GetItem",
    "dynamodb:PutItem",
    "dynamodb:UpdateItem",
    "dynamodb:Scan"
  ],
  "Resource": "arn:aws:dynamodb:REGION:ACCOUNT_ID:table/aggiebrief-interviews"
}
```

---

## 3. API Gateway (HTTP API)

1. Create an HTTP API
2. Add one route: `ANY /{proxy+}` → Lambda integration
3. Deploy to a stage (e.g. `prod`)
4. Copy the invoke URL

---

## 4. Flutter — flip the switch

In `lib/services/api_service.dart`:

```dart
const bool useMockApi = false;
const String baseUrl  = 'https://<your-api-gateway-id>.execute-api.us-east-1.amazonaws.com';
```

---

## API Routes

| Method | Path | Description |
|--------|------|-------------|
| GET | `/interviews` | List all interviews |
| POST | `/interviews` | Schedule a new interview |
| GET | `/interviews/{id}/brief` | Get AI brief (null until generated) |
| GET | `/interviews/{id}/packet` | Get pre-interview packet |
| POST | `/interviews/{id}/send-email` | Send brief email (SES stub) |
| POST | `/interviews/{id}/transcript` | Upload transcript text |
| GET | `/interviews/{id}/insights` | Get post-interview insights |
| GET | `/insights/summary` | Dashboard summary stats |
