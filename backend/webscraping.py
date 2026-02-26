import json
import os
import re
import time
import logging
import requests
import boto3
from tavily import TavilyClient

# ── Logging ────────────────────────────────────────────────────────────────────
logger = logging.getLogger()
logger.setLevel(logging.INFO)

# ── Clients ────────────────────────────────────────────────────────────────────
SERPER_KEY    = os.environ["SERPER_KEY"]
TAVILY_KEY    = os.environ["TAVILY_KEY"]
S3_BUCKET     = os.environ["S3_BUCKET"]
BEDROCK_MODEL = "anthropic.claude-3-5-sonnet-20241022-v2:0"

tavily  = TavilyClient(api_key=TAVILY_KEY)
s3      = boto3.client("s3")
bedrock = boto3.client("bedrock-runtime", region_name=os.environ.get("AWS_REGION", "us-west-2"))

SERPER_HEADERS = {
    "X-API-KEY":    SERPER_KEY,
    "Content-Type": "application/json",
}

# ── Helpers ────────────────────────────────────────────────────────────────────

def slugify(text):
    text = text.lower().strip()
    text = re.sub(r"[^\w\s-]", "", text)
    text = re.sub(r"\s+", "-", text)
    return text

def clean_text(text, max_chars=3000):
    text = re.sub(r"\s+", " ", text).strip()
    return text[:max_chars] if len(text) > max_chars else text

def extract_snippets(serper_data, key="organic"):
    return [
        {
            "title":   item.get("title", ""),
            "snippet": item.get("snippet", ""),
            "url":     item.get("link", ""),
            "date":    item.get("date", ""),
        }
        for item in serper_data.get(key, [])
        if item.get("snippet")
    ]

def extract_knowledge_graph(serper_data):
    kg = serper_data.get("knowledgeGraph", {})
    if not kg:
        return {}
    return {
        "name":         kg.get("title", ""),
        "type":         kg.get("type", ""),
        "description":  kg.get("description", ""),
        "website":      kg.get("website", ""),
        "founded":      kg.get("attributes", {}).get("Founded", ""),
        "headquarters": kg.get("attributes", {}).get("Headquarters", ""),
        "ceo":          kg.get("attributes", {}).get("CEO", ""),
        "employees":    kg.get("attributes", {}).get("Number of employees", ""),
    }

def safe_serper(endpoint, payload, label):
    try:
        r = requests.post(
            f"https://google.serper.dev/{endpoint}",
            headers=SERPER_HEADERS,
            json=payload,
            timeout=10,
        )
        r.raise_for_status()
        return r.json()
    except Exception as e:
        logger.warning(f"[Serper/{label}] failed: {e}")
        return {}

def safe_tavily_search(query, label, depth="advanced"):
    try:
        return tavily.search(
            query=query,
            search_depth=depth,
            max_results=5,
            include_answer=True,
        )
    except Exception as e:
        logger.warning(f"[Tavily/{label}] failed: {e}")
        return {}

def safe_tavily_extract(url, label):
    try:
        result = tavily.extract(urls=[url])
        return result["results"][0].get("raw_content", "")
    except Exception as e:
        logger.warning(f"[Tavily/{label}] extract failed: {e}")
        return ""

# ── Research Functions ─────────────────────────────────────────────────────────

def research_company(company_name):
    logger.info(f"Researching company: {company_name}")
    data = {}

    overview = safe_serper("search", {"q": f"{company_name} company overview", "num": 10}, "overview")
    data["google_organic"]  = extract_snippets(overview, "organic")
    data["knowledge_graph"] = extract_knowledge_graph(overview)

    news = safe_serper("news", {"q": company_name, "num": 10, "tbs": "qdr:m"}, "news")
    data["recent_news"] = extract_snippets(news, "news")

    competitors = safe_serper("search", {"q": f"{company_name} competitors market position industry Texas", "num": 5}, "competitors")
    data["competitors_market"] = extract_snippets(competitors, "organic")

    strategy = safe_serper("search", {"q": f"{company_name} challenges opportunities strategy 2024 2025", "num": 5}, "strategy")
    data["strategy_challenges"] = extract_snippets(strategy, "organic")

    deep = safe_tavily_search(f"{company_name} company profile products services business model Texas", "company_deep")
    data["tavily_summary"] = deep.get("answer", "")
    data["tavily_sources"] = [
        {"title": r.get("title"), "content": clean_text(r.get("content", "")), "url": r.get("url")}
        for r in deep.get("results", [])
    ]

    website_url = (
        data["knowledge_graph"].get("website")
        or (data["google_organic"][0]["url"] if data["google_organic"] else None)
    )
    if website_url:
        data["website_content"] = clean_text(safe_tavily_extract(website_url, "website"))
        data["website_url"]     = website_url

    return data

def research_person(person_name, company_name, linkedin_url):
    logger.info(f"Researching person: {person_name} @ {company_name}")
    data = {}

    person = safe_serper("search", {"q": f'"{person_name}" {company_name}', "num": 10}, "person")
    data["google_results"] = extract_snippets(person, "organic")

    content = safe_serper("search", {"q": f'"{person_name}" {company_name} interview article talk podcast quote', "num": 5}, "content")
    data["published_content"] = extract_snippets(content, "organic")

    news = safe_serper("news", {"q": f'"{person_name}" {company_name}', "num": 5, "tbs": "qdr:y"}, "person_news")
    data["news_mentions"] = extract_snippets(news, "news")

    if linkedin_url:
        data["linkedin_content"] = clean_text(safe_tavily_extract(linkedin_url, "linkedin"), max_chars=4000)
        data["linkedin_url"]     = linkedin_url

    deep = safe_tavily_search(f"{person_name} {company_name} background experience expertise role", "person_deep")
    data["tavily_summary"] = deep.get("answer", "")
    data["tavily_sources"] = [
        {"title": r.get("title"), "content": clean_text(r.get("content", "")), "url": r.get("url")}
        for r in deep.get("results", [])
    ]

    return data

def research_industry(company_name):
    logger.info(f"Researching industry for: {company_name}")

    sector = safe_tavily_search(f"{company_name} industry sector market Texas", "sector", depth="basic")
    texas  = safe_serper("search", {"q": f"{company_name} industry Texas economy trends opportunities 2025", "num": 5}, "texas")

    return {
        "sector_summary":  sector.get("answer", ""),
        "texas_ecosystem": extract_snippets(texas, "organic"),
    }

def build_context_bundle(company_name, person_name, linkedin_url):
    logger.info("Building context bundle...")
    return {
        "meta": {
            "company_name": company_name,
            "person_name":  person_name,
            "linkedin_url": linkedin_url,
            "generated_at": time.strftime("%Y-%m-%d %H:%M UTC", time.gmtime()),
        },
        "company":  research_company(company_name),
        "person":   research_person(person_name, company_name, linkedin_url),
        "industry": research_industry(company_name),
    }

# ── S3 Functions ───────────────────────────────────────────────────────────────

def save_to_s3(bundle, company_name, person_name):
    base_path = f"{slugify(company_name)}/{slugify(person_name)}"

    files_to_save = {
        "context_bundle.json":    bundle,
        "company_research.json":  bundle.get("company", {}),
        "person_research.json":   bundle.get("person", {}),
        "industry_research.json": bundle.get("industry", {}),
    }

    saved_paths = {}
    for filename, content in files_to_save.items():
        key = f"{base_path}/{filename}"
        s3.put_object(
            Bucket=S3_BUCKET,
            Key=key,
            Body=json.dumps(content, indent=2, default=str),
            ContentType="application/json",
        )
        saved_paths[filename] = f"s3://{S3_BUCKET}/{key}"
        logger.info(f"Saved: s3://{S3_BUCKET}/{key}")

    return saved_paths


def load_from_s3(company_name, person_name):
    """
    Reads all 4 JSON files from S3 and merges them
    into a single context object to pass to Bedrock.
    """
    base_path = f"{slugify(company_name)}/{slugify(person_name)}"

    files_to_load = [
        "context_bundle.json",
        "company_research.json",
        "person_research.json",
        "industry_research.json",
    ]

    combined = {}
    for filename in files_to_load:
        key = f"{base_path}/{filename}"
        try:
            response = s3.get_object(Bucket=S3_BUCKET, Key=key)
            content  = json.loads(response["Body"].read().decode("utf-8"))
            label    = filename.replace(".json", "")
            combined[label] = content
            logger.info(f"Loaded from S3: {key}")
        except Exception as e:
            logger.warning(f"Could not load {key}: {e}")

    return combined

# ── Bedrock ────────────────────────────────────────────────────────────────────

def call_bedrock(context, company_name, person_name):
    """
    Passes all S3 context files to Claude on Bedrock and generates:
    1. Interviewer Brief  (2-3 pages)
    2. Interviewee Packet (1 page)
    """
    logger.info("Calling Bedrock...")

    prompt = f"""You are an expert business intelligence researcher preparing a senior interviewer at Texas A&M Mays Business School.

You have been given structured research files about a company and a specific person who will be interviewed.
Your job is to generate two professional documents.

<research_context>
{json.dumps(context, indent=2, default=str)}
</research_context>

Generate BOTH documents below, separated exactly as shown.

==== DOCUMENT 1: INTERVIEWER BRIEF ====

Write a 2-3 page interviewer brief for the Texas A&M interviewer meeting with {person_name} from {company_name}.

Include these sections:
1. COMPANY OVERVIEW (2 paragraphs): What the company does, market position, recent news, key facts.
2. ABOUT THE PERSON (1-2 paragraphs): Their role, background, expertise, anything notable.
3. WHAT WE THINK WE KNOW (this section will be shared with the interviewee): A humble, first-person summary of what AI discovered about their organization. Written warmly, acknowledging AI limitations.
4. INTERVIEW QUESTIONS (8-10 questions): Open-ended discovery questions sequenced from rapport-building to market understanding to challenges to opportunities. For each question include a one-line note on WHY this question is valuable.
5. FOLLOW-UP STEMS: 3-4 generic follow-up prompts the interviewer can use at any point.
6. KEY KNOWLEDGE GAPS: Bullet list of what we still don't know that this interview should uncover.

Rules for questions:
- Never ask yes/no questions
- Never ask leading questions
- Each question should surface something public data cannot answer
- Questions should feel curious and respectful, not interrogative

==== DOCUMENT 2: INTERVIEWEE PACKET ====

Write a 1-page pre-interview packet to be sent directly to {person_name} before the interview.

Tone: warm, humble, credibility-building.

Include:
1. OPENING (2-3 sentences): Who we are, why we are reaching out, what we are trying to learn about Texas business ecosystems.
2. WHAT WE LEARNED ABOUT YOUR ORGANIZATION: A concise summary of what AI discovered. End with: "We know AI-generated research isn't perfect — we'd love to hear what we got wrong or missed."
3. PREVIEW QUESTIONS (5-6 questions): A subset of the best questions, worded conversationally. Ask them to select 2-3 that interest them most.
4. CLOSING (2-3 sentences): Express genuine curiosity and gratitude.

==== END ===="""

    response = bedrock.invoke_model(
        modelId=BEDROCK_MODEL,
        contentType="application/json",
        accept="application/json",
        body=json.dumps({
            "anthropic_version": "bedrock-2023-05-31",
            "max_tokens": 4000,
            "messages": [{"role": "user", "content": prompt}],
        }),
    )

    response_body = json.loads(response["body"].read())
    full_text     = response_body["content"][0]["text"]

    # Split into two documents
    interviewer_brief  = ""
    interviewee_packet = ""

    if "==== DOCUMENT 1: INTERVIEWER BRIEF ====" in full_text:
        parts = full_text.split("==== DOCUMENT 2: INTERVIEWEE PACKET ====")
        interviewer_brief = parts[0].replace("==== DOCUMENT 1: INTERVIEWER BRIEF ====", "").strip()
        if len(parts) > 1:
            interviewee_packet = parts[1].replace("==== END ====", "").strip()

    return {
        "interviewer_brief":  interviewer_brief,
        "interviewee_packet": interviewee_packet,
    }


def save_documents_to_s3(documents, company_name, person_name):
    """Save the Bedrock-generated documents back to S3."""
    base_path = f"{slugify(company_name)}/{slugify(person_name)}"

    saved = {}
    for doc_name, content in documents.items():
        key = f"{base_path}/{doc_name}.txt"
        s3.put_object(
            Bucket=S3_BUCKET,
            Key=key,
            Body=content,
            ContentType="text/plain",
        )
        saved[doc_name] = f"s3://{S3_BUCKET}/{key}"
        logger.info(f"Saved document: s3://{S3_BUCKET}/{key}")

    return saved

# ── Lambda Handler ─────────────────────────────────────────────────────────────

def lambda_handler(event, context):
    try:
        body         = json.loads(event.get("body", "{}")) if isinstance(event.get("body"), str) else event
        company_name = body.get("company_name", "").strip()
        person_name  = body.get("person_name", "").strip()
        linkedin_url = body.get("linkedin_url", "").strip()

        if not company_name:
            return _response(400, {"error": "company_name is required"})
        if not person_name:
            return _response(400, {"error": "person_name is required"})

        # Step 1 — Research via Serper + Tavily
        logger.info("Step 1: Building context bundle...")
        bundle = build_context_bundle(company_name, person_name, linkedin_url)

        # Step 2 — Save all JSON files to S3
        logger.info("Step 2: Saving research to S3...")
        saved_paths = save_to_s3(bundle, company_name, person_name)

        # Step 3 — Load all JSON files back from S3
        logger.info("Step 3: Loading context from S3...")
        context_from_s3 = load_from_s3(company_name, person_name)

        # Step 4 — Pass context to Bedrock and generate documents
        logger.info("Step 4: Calling Bedrock...")
        documents = call_bedrock(context_from_s3, company_name, person_name)

        # Step 5 — Save generated documents back to S3
        logger.info("Step 5: Saving generated documents to S3...")
        doc_paths = save_documents_to_s3(documents, company_name, person_name)

        return _response(200, {
            "status":    "success",
            "s3_folder": f"s3://{S3_BUCKET}/{slugify(company_name)}/{slugify(person_name)}/",
            "files": {
                "research":  saved_paths,
                "documents": doc_paths,
            },
            "output": {
                "interviewer_brief":  documents["interviewer_brief"],
                "interviewee_packet": documents["interviewee_packet"],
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