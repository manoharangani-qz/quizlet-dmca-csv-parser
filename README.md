# quizlet-dmca-csv-parser

Parses a BigQuery export of Zendesk tickets (copyright/DMCA reports mentioning
Ascend Learning) and extracts the reported quizlet.com content URLs into a
flat, SQL-friendly CSV.

## Input

A CSV exported from BigQuery with columns: `id, created_at, description,
via_channel, is_ascend_learning`. The query used to generate it is documented
at the top of `read_bq_results.py`.

## What it does

- Filters to rows where `is_ascend_learning` is true.
- Extracts every `quizlet.com/<id>/<slug>` content URL referenced in each
  ticket's description (descriptions are raw email/PDF text with mid-URL line
  wraps, which the parser reassembles).
- Classifies each ticket as `DMCA` or `Email` based on whether "dmca" appears
  in the description.

## Output

- `content_urls_output.csv` — one row per unique content URL per ticket:
  `content_url, set_id, zendesk_ticket, report_date`
- `content_urls_summary.csv` — one row per ticket:
  `zendesk_ticket, report_date, url_count, report_type`

## Usage

Place the source CSV alongside the script (update `CSV_PATH` in
`read_bq_results.py` if the filename differs), then run:

```
python3 read_bq_results.py
```
