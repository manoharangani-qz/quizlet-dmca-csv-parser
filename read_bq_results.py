import csv
import re

# Query used to generate CSV_PATH:
#
# SELECT
#   id,
#   created_at,
#   description,
#   CASE
#     WHEN REGEXP_CONTAINS(LOWER(description), r'ascend\s+learning') THEN TRUE
#     ELSE FALSE
#   END AS is_ascend_learning
# FROM `compact-sylph-785.zendesk.ticket`
# WHERE LOWER(description) LIKE '%ascend%learning%'
# ORDER BY created_at DESC
# LIMIT 1000

CSV_PATH = "bq-results-20260717-213609-1784324193253.csv"
OUTPUT_PATH = "content_urls_output.csv"
SUMMARY_PATH = "content_urls_summary.csv"
FIELDNAMES = ["content_url", "set_id", "zendesk_ticket", "report_date"]
SUMMARY_FIELDNAMES = ["zendesk_ticket", "report_date", "url_count", "report_type"]
ZENDESK_TICKET_URL = "https://quizlet.zendesk.com/agent/tickets/{}"
DMCA_MARKER = "dmca"

# Matches quizlet.com flashcard-style content URLs, e.g.
# https://quizlet.com/1002782956/ati-pharmacology-the-neurological-system-part-2-test-flash-cards/
CONTENT_URL_RE = re.compile(r"https?://(?:www\.)?quizlet\.com/\d+/[a-z0-9][a-z0-9\-]*/?")
SET_ID_RE = re.compile(r"quizlet\.com/(\d+)/")


def load_rows(path=CSV_PATH):
    with open(path, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        return list(reader)


def extract_content_urls(description):
    # PDF/email text extraction wraps mid-URL; newlines can be stripped
    # since real slug characters never include whitespace.
    flattened = description.replace("\n", "")
    seen = set()
    urls = []
    for match in CONTENT_URL_RE.findall(flattened):
        if match not in seen:
            seen.add(match)
            urls.append(match)
    return urls


def extract_set_id(content_url):
    match = SET_ID_RE.search(content_url)
    return match.group(1) if match else None


def transform_rows(rows):
    output = []
    summary = []
    for row in rows:
        if row["is_ascend_learning"].strip().lower() != "true":
            continue
        ticket_url = ZENDESK_TICKET_URL.format(row["id"])
        report_date = row["created_at"]
        description = row["description"]
        content_urls = extract_content_urls(description)
        for content_url in content_urls:
            output.append({
                "content_url": content_url,
                "set_id": extract_set_id(content_url),
                "zendesk_ticket": ticket_url,
                "report_date": report_date,
            })
        report_type = "DMCA" if DMCA_MARKER in description.lower() else "Email"
        summary.append({
            "zendesk_ticket": ticket_url,
            "report_date": report_date,
            "url_count": len(content_urls),
            "report_type": report_type,
        })
    return output, summary


def write_csv(rows, fieldnames, path):
    with open(path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    rows = load_rows()
    output, summary = transform_rows(rows)
    write_csv(output, FIELDNAMES, OUTPUT_PATH)
    write_csv(summary, SUMMARY_FIELDNAMES, SUMMARY_PATH)
    print(f"From {len(rows)} source rows -> {len(output)} output rows")
    print(f"Written to {OUTPUT_PATH}")
    print(f"Written to {SUMMARY_PATH}")
