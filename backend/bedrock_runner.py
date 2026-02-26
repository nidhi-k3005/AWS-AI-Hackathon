import json
import os
import re
import logging
import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

S3_BUCKET     = os.environ["S3_BUCKET"]
BEDROCK_MODEL = "anthropic.claude-3-5-sonnet-20241022-v2:0"

s3      = boto3.client("s3")
bedrock = boto3.client("bedrock-runtime", region_name=os.environ.get("AWS_REGION", "us-west-2"))


def slugify(text):
    text = text.lower().strip()
    text = re.sub(r"[^\w\s-]", "", text)
    text = re.sub(r"\s+", "-", text)
    return text


def load_context_from_s3(company_name, person_name):
    base_path = f"{slugify(company_name)}/{slugify(person_name)}"
    files     = [
        "context_bundle.json",
        "company_research.json",
        "person_research.json",
        "industry_research.json",
    ]

    combined = {}
    for filename in files:
        key = f"{base_path}/{filename}"
        try:
            response = s3.get_object(Bucket=S3_BUCKET, Key=key)
            content  = json.loads(response["Body"].read().decode("utf-8"))
            combined[filename.replace(".json", "")] = content
            logger.info(f"Loaded from S3: {key}")
        except Exception as e:
            logger.warning(f"Could not load {key}: {e}")

    return combined


def call_bedrock(prompt, context):
    full_prompt = f"""{prompt}

<research_context>
{json.dumps(context, indent=2, default=str)}
</research_context>"""

    response = bedrock.invoke_model(
        modelId=BEDROCK_MODEL,
        contentType="application/json",
        accept="application/json",
        body=json.dumps({
            "anthropic_version": "bedrock-2023-05-31",
            "max_tokens": 4000,
            "messages": [{"role": "user", "content": full_prompt}],
        }),
    )

    body = json.loads(response["body"].read())
    return body["content"][0]["text"]


def parse_documents(full_text):
    """Split Bedrock output into two separate documents."""
    interviewer_brief  = ""
    interviewee_packet = ""

    if "==== DOCUMENT 1: INTERVIEWER BRIEF ====" in full_text:
        parts = full_text.split("==== DOCUMENT 2: INTERVIEWEE PACKET ====")
        interviewer_brief = parts[0].replace("==== DOCUMENT 1: INTERVIEWER BRIEF ====", "").strip()
        if len(parts) > 1:
            interviewee_packet = parts[1].replace("==== END ====", "").strip()
    else:
        # If delimiters not found just return full text as brief
        interviewer_brief = full_text.strip()

    return interviewer_brief, interviewee_packet


def lambda_handler(event, context):
    try:
        body         = json.loads(event.get("body", "{}")) if isinstance(event.get("body"), str) else event
        company_name = body.get("company_name", "").strip()
        person_name  = body.get("person_name", "").strip()
        prompt       = body.get("prompt", "").strip()

        if not company_name:
            return _response(400, {"error": "company_name is required"})
        if not person_name:
            return _response(400, {"error": "person_name is required"})
        if not prompt:
            return _response(400, {"error": "prompt is required"})

        # Step 1 — Load context from S3 (files stay in S3)
        logger.info("Step 1: Loading context from S3...")
        context = load_context_from_s3(company_name, person_name)

        # Step 2 — Call Bedrock with prompt + context
        logger.info("Step 2: Calling Bedrock...")
        full_text = call_bedrock(prompt, context)

        # Step 3 — Parse into two documents
        logger.info("Step 3: Parsing documents...")
        brief, packet = parse_documents(full_text)

        # Return directly — no S3 saving
        return _response(200, {
            "status": "success",
            "output": {
                "interviewer_brief":  brief,
                "interviewee_packet": packet,
            },
        })

    except Exception as e:
        logger.exception("Unhandled error")
        return _response(500, {"error": str(e)})


def _response(status_code, body):
    return {
        "statusCode": status_code,
        "headers":    {"Content-Type": "application/json"},
        "body":       json.dumps(body, default=str),
    }