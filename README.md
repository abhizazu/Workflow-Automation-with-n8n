# Real-Time Web Data Extraction Pipeline via LLM Schema Enforcement

An event-driven, production-grade automation architecture that orchestrates real-time database ingestion, JavaScript string sanitization, and strict semantic extraction using Google Gemini and LangChain structured parsing layers.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Orchestration | n8n (Self-Hosted) |
| AI Engine | Google Gemini 1.5-Flash |
| Framework | LangChain Expression Language (LCEL) |
| Database | PostgreSQL (WAL event triggers) |
| Data Processing | JavaScript (ES6+) |

---

## Pipeline Architecture

The workflow is engineered across five modular micro-stages to ensure isolation, traceability, and computational efficiency.

```
[Postgres WAL Trigger]
        │
        ▼
[JS Sanitization Block]   ← strips HTML boilerplate, whitespace noise
        │
        ▼
[Gemini 1.5-Flash Agent]  ← situational semantic prompt
        │
        ▼
[LangChain Structured Output Parser]  ← enforces strict JSON schema
        │
        ▼
[Postgres INSERT]         ← auto-incremented SERIAL PKs
```

### Stage Descriptions

**1. Data Ingestion — Postgres Trigger**
Listens 24/7 to the database using `LISTEN/NOTIFY`. The millisecond an external web-scraper script dumps unstructured raw text rows into the database, n8n fires the workflow instantly.

**2. Data Sanitization — JavaScript Block**
Processes raw scraped HTML/markdown text strings, removing excessive whitespace, layout noise, and duplicate text structures before any token hits the LLM.

**3. Semantic Core — AI Agent**
Feeds the optimised text payload into Google Gemini 1.5-Flash with situational prompts tuned to the extraction domain.

**4. Grammatical Constraint — Structured Output Parser**
Overrides standard conversational LLM responses, forcing the model to compile outputs into a database-ready JSON array that maps exactly to the backend schema.

**5. Transactional Finalizer — Postgres Target**
Iterates over the structured array and inserts fresh records natively back into index-ready relational tables.

---

## Production Engineering Challenges Solved

### 1. Token Expenditure & Cost Optimisation

**Problem:** Raw web scrapers capture significant layout boilerplate — CSS class strings, navigation text, double spaces — which blows out LLM context windows and spikes API token costs.

**Solution:** An intermediate JavaScript compilation layer distils page noise down to pure semantic content before hitting the API. This cuts computational overhead and token consumption by up to **60%**.

---

### 2. LangChain Native Version Alignment (`parts` Bug Fix)

**Problem:** The workflow crashed during testing with:

```
Cannot read properties of undefined (reading 'parts')
```

**Root cause:** An internal n8n framework mismatch where the agent attempted to process responses through an implicit Tool-Calling format handler (`format_final_json_response`), which was incompatible with the Gemini response structure at runtime.

**Solution:**
- Enforced strict model selection (`gemini-1.5-flash`)
- Disabled manual canvas constraints
- Aligned schema requirements natively within the Structured Parser node — bypassing the implicit handler entirely

---

### 3. Primary Key Sequence & Collision Management

**Problem:** Database write operations threw:

```
duplicate key value violates unique constraint
```

The pipeline was copying static parent sequence IDs into downstream item splits.

**Solution:** Stripped primary key fields out of the write-node parameters entirely, delegating full index assignment back to the PostgreSQL engine via auto-incrementing `SERIAL` constraints.

---

## Deployment

### Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) installed and running
- Google AI Studio API key

### Steps

**1. Set Up Your Local Folder**

Create a folder on your computer named `gemini-n8n-data-pipeline` and place three files inside it:

- `n8n_workflow.json` — the workflow file you downloaded from this repository.
- `init_schema.sql` — create a text file with the following database setup script:

```sql
CREATE TABLE IF NOT EXISTS competitor_prices (
    id            SERIAL PRIMARY KEY,
    product_name  VARCHAR(255) NOT NULL,
    price         VARCHAR(50),
    billing_cycle VARCHAR(50),
    scraped_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    check_date    DATE      DEFAULT CURRENT_DATE
);
```

- `README.md` — this file (the main page people will read).

Your folder should look like this:

```
gemini-n8n-data-pipeline/
├── My workflow.json
├── init_schema.sql
├── docker-compose.yml
└── README.md
```

---

**2. Start Postgres and n8n with Docker Compose**

From inside your `gemini-n8n-data-pipeline/` folder, run:

```bash
docker compose up -d
```

This spins up two containers:

| Container | What it runs | Port |
|---|---|---|
| `pipeline_postgres` | PostgreSQL 16 | `5432` |
| `pipeline_n8n` | n8n (self-hosted) | `5678` |

Useful commands:

```bash
# View live logs
docker compose logs -f n8n

# Stop containers (volumes are preserved)
docker compose down

# Full reset — deletes all data
docker compose down -v
```

> **Security note:** The `POSTGRES_PASSWORD` is hardcoded in `docker-compose.yml` for convenience. For production, move it to a `.env` file and reference it as `${POSTGRES_PASSWORD}`.

---

**3. Initialise the Database**

Once the Postgres container is running, load the schema:

```bash
docker exec -i pipeline_postgres psql -U abhishek_admin -d data_pipeline_db < init_schema.sql
```

This creates the `competitor_prices` table, indexes, and the `LISTEN/NOTIFY` trigger.

---

**4. Import the Workflow**

1. Open n8n at **http://localhost:5678**.
2. Create a blank canvas.
3. Click **Settings → Import from File**.
4. Upload `My workflow.json`.

**5. Configure Credentials**

1. Double-click the **Gemini model node**.
2. Select your credential set (or create a new one).
3. Paste your **Google AI Studio API key**.
4. Double-click the **Postgres nodes** and point them to:
   - **Host:** `localhost`
   - **Port:** `5432`
   - **Database:** `data_pipeline_db`
   - **User:** `abhishek_admin`

**6. Activate**

Flip the workflow toggle to **Active**. The Postgres trigger will begin listening via `LISTEN/NOTIFY` immediately.

---

## File Reference

| File | Purpose |
|---|---|
| `My workflow.json` | Full n8n workflow export — import this into your n8n canvas |
| `init_schema.sql` | PostgreSQL DDL — creates tables, indexes, and the NOTIFY trigger |
| `docker-compose.yml` | Spins up Postgres 16 + n8n together with a single `docker compose up -d` |
| `README.md` | This file |

---

## Architecture Notes

- The pipeline is **stateless between runs** — each Postgres `NOTIFY` event is a fully independent execution.
- The Structured Output Parser enforces a strict JSON schema so downstream INSERT logic never encounters unexpected field types.
- Primary keys are intentionally excluded from write parameters to avoid collision with `SERIAL` sequences when the scraper inserts multiple rows in rapid succession.
- Gemini 1.5-Flash is selected over Pro variants for **latency and cost** at this pipeline's throughput level.

---

## License

MIT
