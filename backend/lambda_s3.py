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
SERPER_KEY = os.environ["SERPER_KEY"]
TAVILY_KEY = os.environ["TAVILY_KEY"]
S3_BUCKET  = os.environ["S3_BUCKET"]

tavily = TavilyClient(api_key=TAVILY_KEY)
s3     = boto3.client("s3")

SERPER_HEADERS = {
    "X-API-KEY":    SERPER_KEY,
    "Content-Type": "application/json",
}

# ── Helpers ────────────────────────────────────────────────────────────────────

def slugify(text):
    """'ExxonMobil' → 'exxonmobil', 'Darren Woods' → 'darren-woods'"""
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

    # 1. Google search — overview + Knowledge Graph
    overview = safe_serper("search", {"q": f"{company_name} company overview", "num": 10}, "overview")
    data["google_organic"]  = extract_snippets(overview, "organic")
    data["knowledge_graph"] = extract_knowledge_graph(overview)

    # 2. Recent news — past month
    news = safe_serper("news", {"q": company_name, "num": 10, "tbs": "qdr:m"}, "news")
    data["recent_news"] = extract_snippets(news, "news")

    # 3. Competitors & market position
    competitors = safe_serper("search", {"q": f"{company_name} competitors market position industry Texas", "num": 5}, "competitors")
    data["competitors_market"] = extract_snippets(competitors, "organic")

    # 4. Strategy & challenges
    strategy = safe_serper("search", {"q": f"{company_name} challenges opportunities strategy 2024 2025", "num": 5}, "strategy")
    data["strategy_challenges"] = extract_snippets(strategy, "organic")

    # 5. Tavily deep research
    deep = safe_tavily_search(f"{company_name} company profile products services business model Texas", "company_deep")
    data["tavily_summary"] = deep.get("answer", "")
    data["tavily_sources"] = [
        {"title": r.get("title"), "content": clean_text(r.get("content", "")), "url": r.get("url")}
        for r in deep.get("results", [])
    ]

    # 6. Extract company website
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

    # 1. Google search — person + company
    person = safe_serper("search", {"q": f'"{person_name}" {company_name}', "num": 10}, "person")
    data["google_results"] = extract_snippets(person, "organic")

    # 2. Published work — articles, talks, quotes
    content = safe_serper("search", {"q": f'"{person_name}" {company_name} interview article talk podcast quote', "num": 5}, "content")
    data["published_content"] = extract_snippets(content, "organic")

    # 3. Recent news mentions — past year
    news = safe_serper("news", {"q": f'"{person_name}" {company_name}', "num": 5, "tbs": "qdr:y"}, "person_news")
    data["news_mentions"] = extract_snippets(news, "news")

    # 4. LinkedIn profile via Tavily
    if linkedin_url:
        data["linkedin_content"] = clean_text(safe_tavily_extract(linkedin_url, "linkedin"), max_chars=4000)
        data["linkedin_url"]     = linkedin_url

    # 5. Tavily deep research on person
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

    company_data  = research_company(company_name)
    person_data   = research_person(person_name, company_name, linkedin_url)
    industry_data = research_industry(company_name)

    return {
        "meta": {
            "company_name": company_name,
            "person_name":  person_name,
            "linkedin_url": linkedin_url,
            "generated_at": time.strftime("%Y-%m-%d %H:%M UTC", time.gmtime()),
        },
        "company": {
            "knowledge_graph":     company_data.get("knowledge_graph", {}),
            "overview_summary":    company_data.get("tavily_summary", ""),
            "website_content":     company_data.get("website_content", ""),
            "website_url":         company_data.get("website_url", ""),
            "google_snippets":     company_data.get("google_organic", []),
            "recent_news":         company_data.get("recent_news", []),
            "competitors_market":  company_data.get("competitors_market", []),
            "strategy_challenges": company_data.get("strategy_challenges", []),
            "deep_sources":        company_data.get("tavily_sources", []),
        },
        "person": {
            "overview_summary":  person_data.get("tavily_summary", ""),
            "linkedin_content":  person_data.get("linkedin_content", ""),
            "google_snippets":   person_data.get("google_results", []),
            "published_content": person_data.get("published_content", []),
            "news_mentions":     person_data.get("news_mentions", []),
            "deep_sources":      person_data.get("tavily_sources", []),
        },
        "industry": {
            "sector_summary":  industry_data.get("sector_summary", ""),
            "texas_ecosystem": industry_data.get("texas_ecosystem", []),
        },
    }

# ── S3 Save ────────────────────────────────────────────────────────────────────

def save_to_s3(bundle, company_name, person_name):
    """
    Saves to S3 in this structure:
    {bucket}/
      {company-name}/
        {person-name}/
          context_bundle.json
          company_research.json
          person_research.json
          industry_research.json
    """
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

        # Step 1 — Research
        logger.info("Step 1: Building context bundle...")
        bundle = build_context_bundle(company_name, person_name, linkedin_url)

        # Step 2 — Save to S3
        logger.info("Step 2: Saving to S3...")
        saved_paths = save_to_s3(bundle, company_name, person_name)

        return _response(200, {
            "status":      "success",
            "s3_folder":   f"s3://{S3_BUCKET}/{slugify(company_name)}/{slugify(person_name)}/",
            "saved_files": saved_paths,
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