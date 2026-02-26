"""
AggieBrief – AWS Lambda Handler
No authentication — all routes are open.

DynamoDB table required:
  aggiebrief-interviews  PK: id (S)

Environment variables:
  INTERVIEWS_TABLE  – DynamoDB table name (default: aggiebrief-interviews)
"""

import json
import os
import uuid
from datetime import datetime, timezone

import boto3
from boto3.dynamodb.conditions import Key

# ── Configuration ──────────────────────────────────────────────────────────────

TABLE_INTERVIEWS = os.environ.get("INTERVIEWS_TABLE", "aggiebrief-interviews")

dynamodb         = boto3.resource("dynamodb")
interviews_table = dynamodb.Table(TABLE_INTERVIEWS)

# ── HTTP response helpers ──────────────────────────────────────────────────────

CORS_HEADERS = {
    "Content-Type":                 "application/json",
    "Access-Control-Allow-Origin":  "*",
    "Access-Control-Allow-Headers": "Content-Type,Authorization",
    "Access-Control-Allow-Methods": "GET,POST,PUT,DELETE,OPTIONS",
}

def response(status: int, body=None) -> dict:
    return {"statusCode": status, "headers": CORS_HEADERS, "body": json.dumps(body)}

def ok(body=None)              -> dict: return response(200, body)
def created(body=None)         -> dict: return response(201, body)
def err(status: int, msg: str) -> dict: return response(status, {"error": msg})

# ── Route handlers ─────────────────────────────────────────────────────────────

def handle_get_interviews() -> dict:
    """GET /interviews — return all interviews."""
    result     = interviews_table.scan()
    interviews = result.get("Items", [])
    interviews.sort(key=lambda i: i.get("dateTime", ""))
    return ok(interviews)


def handle_create_interview(event) -> dict:
    """POST /interviews"""
    body = json.loads(event.get("body") or "{}")

    required = ["interviewerName", "intervieweeName", "intervieweeEmail", "dateTime", "companyName", "industry"]
    for field in required:
        if not body.get(field):
            return err(400, f"Missing required field: {field}")

    interview_id = body.get("id") or str(uuid.uuid4())
    item = {
        "id":               interview_id,
        "interviewerName":  body["interviewerName"],
        "intervieweeName":  body["intervieweeName"],
        "intervieweeEmail": body["intervieweeEmail"],
        "dateTime":         body["dateTime"],
        "companyName":      body["companyName"],
        "industry":         body["industry"],
        "notes":            body.get("notes", ""),
        "status":           "pending",
        "attachments":      body.get("attachments", []),
        "createdAt":        datetime.now(timezone.utc).isoformat(),
    }
    # DynamoDB does not accept None — only add optional fields if present
    if body.get("linkedinUrl"):
        item["linkedinUrl"] = body["linkedinUrl"]
    if body.get("meetingLink"):
        item["meetingLink"] = body["meetingLink"]
    interviews_table.put_item(Item=item)
    return created(item)


def handle_get_brief(interview_id: str) -> dict:
    """
    GET /interviews/{id}/brief
    Returns the brief if generated, or null if still pending.
    Flutter checks res.data == null to show a 'not ready' state.
    """
    item = interviews_table.get_item(Key={"id": interview_id}).get("Item")
    if not item:
        return err(404, "Interview not found")
    return ok(item.get("brief"))  # null until an AI pipeline writes it


def handle_get_packet(interview_id: str) -> dict:
    """GET /interviews/{id}/packet"""
    item = interviews_table.get_item(Key={"id": interview_id}).get("Item")
    if not item:
        return err(404, "Interview not found")
    return ok(item.get("packet"))


def handle_send_email(interview_id: str) -> dict:
    """POST /interviews/{id}/send-email — hook up SES here later."""
    item = interviews_table.get_item(Key={"id": interview_id}).get("Item")
    if not item:
        return err(404, "Interview not found")
    # TODO: boto3 SES call goes here
    return ok({"sent": True})


def handle_upload_transcript(event, interview_id: str) -> dict:
    """POST /interviews/{id}/transcript — stores text, marks interview completed."""
    item = interviews_table.get_item(Key={"id": interview_id}).get("Item")
    if not item:
        return err(404, "Interview not found")

    body = json.loads(event.get("body") or "{}")
    interviews_table.update_item(
        Key={"id": interview_id},
        UpdateExpression="SET #s = :s, transcript = :t, updatedAt = :u",
        ExpressionAttributeNames={"#s": "status"},
        ExpressionAttributeValues={
            ":s": "completed",
            ":t": body.get("text", ""),
            ":u": datetime.now(timezone.utc).isoformat(),
        },
    )
    return ok({"uploaded": True})


def handle_get_insights(interview_id: str) -> dict:
    """GET /interviews/{id}/insights — null until AI pipeline writes it."""
    item = interviews_table.get_item(Key={"id": interview_id}).get("Item")
    if not item:
        return err(404, "Interview not found")
    return ok(item.get("insights"))


def handle_get_summary() -> dict:
    """GET /insights/summary — aggregate stats for the dashboard."""
    result = interviews_table.scan()
    items  = result.get("Items", [])

    total      = len(items)
    with_brief = sum(1 for i in items if i.get("brief")  is not None)
    completed  = sum(1 for i in items if i.get("status") == "completed")

    return ok({
        "totalInterviews":     total,
        "briefsGenerated":     with_brief,
        "transcriptsAnalyzed": completed,
        "avgPrepTimeSaved":    round(completed * 3.5, 1),
    })

# ── Main router ────────────────────────────────────────────────────────────────

def lambda_handler(event, context):
    try:
        method = (
            event.get("requestContext", {}).get("http", {}).get("method") or
            event.get("httpMethod", "GET")
        ).upper()
        path = (
            event.get("requestContext", {}).get("http", {}).get("path") or
            event.get("path", "/")
        )

        # CORS preflight
        if method == "OPTIONS":
            return response(200, {})

        # /interviews
        if path == "/interviews":
            if method == "GET":  return handle_get_interviews()
            if method == "POST": return handle_create_interview(event)

        # /insights/summary
        if path == "/insights/summary" and method == "GET":
            return handle_get_summary()

        # /interviews/{id}/...
        parts = path.strip("/").split("/")
        if len(parts) >= 2 and parts[0] == "interviews":
            interview_id = parts[1]
            sub          = parts[2] if len(parts) > 2 else None

            if sub == "brief"      and method == "GET":  return handle_get_brief(interview_id)
            if sub == "packet"     and method == "GET":  return handle_get_packet(interview_id)
            if sub == "send-email" and method == "POST": return handle_send_email(interview_id)
            if sub == "transcript" and method == "POST": return handle_upload_transcript(event, interview_id)
            if sub == "insights"   and method == "GET":  return handle_get_insights(interview_id)

        return err(404, f"No route for {method} {path}")

    except Exception as e:
        import traceback
        print(traceback.format_exc())
        return err(500, str(e))
