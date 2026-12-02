<p align="center"><img src="assets/banner.png" alt="TechDistribuidora banner" width="100%"></p>

# TechDistribuidora: from purchase order to dashboard

An end-to-end automation project. A purchase order arrives as a JSON request, gets enriched automatically (exchange rate, category, priority, alert), is stored in a spreadsheet, and feeds SQL analysis and a Power BI dashboard.

> **All data is fictitious.** TechDistribuidora is an invented IT hardware distributor created for this portfolio project.

![Architecture](docs/architecture.png)

## What it does

1. **Receives** a new order through an n8n webhook (`POST` with supplier, description, amount in USD and country of origin).
2. **Normalizes** it: generates the order id and date, and enforces types.
3. **Enriches** it with the live USD to ARS exchange rate and computes the amount in pesos.
4. **Classifies** the purchase into one of 8 categories using keyword rules first. Only ambiguous descriptions go to an LLM (Groq, `openai/gpt-oss-20b`).
5. **Validates** the LLM answer in code against an allowed list. Anything unexpected falls back to `Otros`.
6. **Assigns priority and alert** from the USD amount.
7. **Stores** the full record (12 columns) in Google Sheets.
8. **Notifies** by email when the order is flagged as high-value.
9. **Analyzes** the data with 10 SQL queries and a Power BI executive dashboard.

## Dashboard

![Dashboard](docs/dashboard.png)

Key figures on the 40 sample orders: USD 175,512.94 total spend, 40 orders, 10 flagged orders. Servers concentrate 36% of spend.

## Data model

| Column | Description |
|---|---|
| `fecha` | Order date (`YYYY-MM-DD`) |
| `id_orden` | Order id, e.g. `ORD-2026001` |
| `proveedor` | Supplier |
| `descripcion` | Free-text description of the purchase |
| `categoria` | One of: Notebooks, Periféricos, Redes, Servidores, Almacenamiento, Software, Impresión, Accesorios, Otros |
| `origen_categoria` | `regla` (keyword rules) or `ia` (LLM) |
| `monto_usd` | Amount in USD |
| `pais_origen` | Country of origin |
| `tipo_cambio` | USD to ARS rate at the time of the order |
| `monto_ars` | `monto_usd * tipo_cambio` |
| `prioridad` | `alta` (>= USD 8,000), `media` (>= 2,000), `baja` |
| `alerta` | `SI` when `monto_usd >= 8000`, otherwise `NO` |

## Design decisions

- **Rules first, LLM second.** Keyword rules are free, instant and deterministic. The model is used only when the rules cannot decide, which keeps cost and variance low. In the sample data, 80% of orders are classified by rules and 20% by the LLM.
- **Never trust the model output blindly.** The answer is matched against the allowed categories in code, so a malformed reply cannot corrupt the dataset.
- **Secrets stay out of the workflow.** API keys live in n8n credentials. The exported workflow contains credential names only.
- **Normalize before enriching.** Fields are typed and named once, so every later step and the Sheet columns line up without extra mapping.

## SQL

[`sql/queries.sql`](sql/queries.sql) contains 10 business queries using aggregations, CTEs and window functions (`RANK`, `LAG`, `ROW_NUMBER`, running totals): spend by category with share of total, supplier ranking, month-over-month change, daily cumulative spend, flagged orders, priority mix, imported vs local spend, rules vs LLM coverage, top category per supplier, and exchange-rate effect by month.

A ready SQLite database with the sample data is included: [`sql/techdistribuidora.db`](sql/techdistribuidora.db). Open it with DB Browser for SQLite or the `sqlite3` CLI.

## Repository layout

```
workflows/   n8n workflow export (importable JSON)
sql/         business queries and a SQLite copy of the data
data/        ordenes.csv, the dataset behind the dashboard
dashboard/   Power BI file (.pbix)
docs/        architecture diagram and dashboard screenshot
assets/      logo and banner
```

## How to reproduce

1. **Create the Sheet.** Import `data/ordenes.csv` into a new Google Sheet named `TechDistribuidora_Ordenes`, tab `Ordenes`.
2. **Import the workflow.** In n8n, create a workflow and paste the contents of `workflows/` (or use *Import from file*).
3. **Set credentials.** Google Sheets (OAuth), an HTTP Header Auth credential for Groq (`Authorization: Bearer <your key>`), and a Gmail credential for alerts.
4. **Point the nodes** at your Sheet and set the alert recipient.
5. **Test.** Use *Execute workflow*, then send:

```bash
curl -X POST "<your n8n test webhook url>" \
  -H "Content-Type: application/json" \
  -d '{"proveedor":"CompuMundo SA","descripcion":"Notebook Lenovo x3","monto_usd":2500,"pais_origen":"Argentina"}'
```

6. **Dashboard.** Open the `.pbix` in Power BI Desktop. It reads `data/ordenes.csv` straight from this repository on GitHub, so it works without any setup. To use your own data, open *Transform data > Advanced Editor* and point `Source` to your CSV.

## Known limitations

- The webhook has no authentication, which is fine for a demo but not for production. A shared secret header would be the first fix.
- Order ids are timestamp-based, so two orders in the same second would collide.
- If the exchange-rate API is down, the run fails instead of using a cached rate.
- Alert and priority thresholds are fixed values, not configurable.
- The dashboard reads the CSV committed in this repo, not a live connection to the Sheet.

## Stack

n8n, Google Sheets, Groq (`openai/gpt-oss-20b`), open.er-api.com, Gmail, SQL (SQLite), Power BI.

## Author

Franco Ruiz. Data, BI and applied AI.
