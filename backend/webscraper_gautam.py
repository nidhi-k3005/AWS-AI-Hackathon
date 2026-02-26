# lambda_function.py
import json
import requests
from datetime import datetime
import os

import boto3

s3     = boto3.client("s3")
BUCKET = "bedrock-context-001"   # your bucket name

FIRECRAWL_API_KEY = os.environ["FIRECRAWL_KEY"]   # move to AWS Secrets Manager later
SERPAPI_KEY       = os.environ["SERPER_KEY"]

def research_company(company_name):
    print(f"Researching: {company_name}...")

    general = requests.get(
        "https://serpapi.com/search",
        params={"q": f"{company_name} Texas", "api_key": SERPAPI_KEY, "num": 5, "gl": "us"}
    ).json()

    news = requests.get(
        "https://serpapi.com/search",
        params={"q": f"{company_name} Texas", "api_key": SERPAPI_KEY, "tbm": "nws", "num": 10, "gl": "us"}
    ).json()

    news2 = requests.get(
        "https://serpapi.com/search",
        params={"q": f"{company_name} funding revenue growth strategy", "api_key": SERPAPI_KEY, "tbm": "nws", "num": 10, "gl": "us"}
    ).json()

    # Merge and deduplicate news
    seen_titles = set()
    all_news    = []
    for n in news.get("news_results", []) + news2.get("news_results", []):
        if n.get("title") not in seen_titles:
            seen_titles.add(n.get("title"))
            all_news.append({
                "title":   n.get("title"),
                "source":  n.get("source"),
                "date":    n.get("date"),
                "snippet": n.get("snippet"),
                "link":    n.get("link") or n.get("url") or "#"
            })

    organic = general.get("organic_results", [])
    kg      = general.get("knowledge_graph", {})

    result = {
        "company": company_name,
        "website": organic[0]["link"] if organic else None,
        "knowledge_graph": {
            "description": kg.get("description"),
            "founded":     kg.get("founded"),
            "hq":          kg.get("headquarters"),
            "ceo":         kg.get("ceo"),
            "employees":   kg.get("number_of_employees"),
            "revenue":     kg.get("revenue"),
            "type":        kg.get("type"),
        },
        "snippets":          [{"title": r.get("title"), "snippet": r.get("snippet"), "source": r.get("link")} for r in organic if r.get("snippet")],
        "news":              all_news,
        "related_searches":  [r.get("query") for r in general.get("related_searches", [])],
        "answer_box":        general.get("answer_box", {}).get("answer") or general.get("answer_box", {}).get("snippet")
    }

    print(f"  Website:   {result['website']}")
    print(f"  CEO:       {result['knowledge_graph']['ceo'] or 'Not found'}")
    print(f"  Founded:   {result['knowledge_graph']['founded'] or 'Not found'}")
    print(f"  News:      {len(result['news'])} items")
    print(f"  Snippets:  {len(result['snippets'])} items")

    return result

def scrape_company_website(url, company_name):
    print(f"\nScraping {url} ...")

    pages_to_scrape = [
        url,
        url.rstrip("/") + "/about",
        url.rstrip("/") + "/about-us",
        url.rstrip("/") + "/how-it-works",
        url.rstrip("/") + "/solutions",
        url.rstrip("/") + "/services",
    ]

    combined    = ""
    total_chars = 0

    for page_url in pages_to_scrape:
        try:
            response = requests.post(
                "https://api.firecrawl.dev/v1/scrape",
                headers={"Authorization": f"Bearer {FIRECRAWL_API_KEY}", "Content-Type": "application/json"},
                json={"url": page_url, "formats": ["markdown"], "onlyMainContent": True},
                timeout=15
            )
            if response.status_code != 200:
                continue

            content = response.json().get("data", {}).get("markdown", "").strip()
            if len(content) < 100:
                continue

            combined    += f"### {page_url}\n{content}\n\n---\n\n"
            total_chars += len(content)
            print(f"  Got {len(content):,} chars from {page_url}")

        except Exception as e:
            print(f"  Skipped {page_url} ({e})")
            continue

    print(f"\n  Total scraped: {total_chars:,} characters")
    return combined

# This is the only new thing — the Lambda entry point
def lambda_handler(event, context):
    company_name = event.get("company_name")
    person_name  = event.get("person_name", "general")
    linkedin_url = event.get("linkedin_url", None)
    website_url  = event.get("website_url", None)

    # Step 1: SerpAPI
    company_data = research_company(company_name)
    url          = website_url or company_data.get("website")

    # Step 2: Firecrawl
    scraped_text = scrape_company_website(url, company_name)

    # Step 3: Build output string
    kg  = company_data["knowledge_graph"]
    out = f"# {company_name}\n**Website:** {url}\n\n---\n\n"

    out += "## Knowledge Graph\n"
    out += "| Field | Value |\n|-------|-------|\n"
    for label, key in [("Description","description"),("Founded","founded"),("HQ","hq"),("CEO","ceo"),("Employees","employees"),("Revenue","revenue"),("Type","type")]:
        if kg.get(key):
            out += f"| {label} | {kg[key]} |\n"

    if company_data["answer_box"]:
        out += f"\n---\n\n## Google's Direct Answer\n{company_data['answer_box']}\n"

    out += "\n---\n\n## Recent News\n"
    for n in company_data["news"]:
        out += f"**{n['title']}** — *{n['source']}, {n['date']}*\n"
        out += f"{n['snippet']}\n"
        out += f"[Read more]({n['link']})\n\n"

    out += "\n---\n\n## Search Snippets\n"
    for s in company_data["snippets"]:
        out += f"**{s['title']}**\n{s['snippet']}\n\n"

    out += "\n---\n\n## Related Searches\n"
    out += "\n".join(f"- {r}" for r in company_data["related_searches"])

    out += f"\n\n---\n\n## Website Content\n{scraped_text}"

    # Step 4: Save to S3
    saved_path = save_output_to_s3(company_name, person_name, out)

    return {
        "statusCode": 200,
        "body": json.dumps({
            "status":     "success",
            "s3_folder":  f"s3://{BUCKET}/{slugify(company_name)}/",
            "saved_file": saved_path
        })
    }

def slugify(text):
    return text.lower().strip().replace(" ", "-").replace("/", "-")


def save_output_to_s3(company_name, person_name, output_markdown):
    timestamp = datetime.now().strftime("%Y%m%d")
    key       = f"{slugify(company_name)}/{slugify(person_name)}/interview_brief_{timestamp}.md"

    s3.put_object(
        Bucket      = BUCKET,
        Key         = key,
        Body        = output_markdown.encode("utf-8"),
        ContentType = "text/plain"
    )

    print(f"Saved: s3://{BUCKET}/{key}")
    return key