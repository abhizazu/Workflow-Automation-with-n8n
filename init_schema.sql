-- =============================================================================
-- init_schema.sql
-- Database initialisation script for the Real-Time Web Data Extraction Pipeline
-- Run once against your PostgreSQL instance before activating the n8n workflow.
-- =============================================================================

-- Enable the pgcrypto extension (optional — used if you want UUID primary keys later)
-- CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- -----------------------------------------------------------------------------
-- Table: competitor_prices
-- Stores structured pricing data extracted by the Gemini LLM pipeline.
-- The `id` column is auto-managed by PostgreSQL — never pass it from n8n.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS competitor_prices (
    id            SERIAL        PRIMARY KEY,
    product_name  VARCHAR(255)  NOT NULL,
    price         VARCHAR(50),
    billing_cycle VARCHAR(50),
    scraped_at    TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    check_date    DATE          DEFAULT CURRENT_DATE
);

-- -----------------------------------------------------------------------------
-- Index: speed up queries filtered by check_date or product_name
-- -----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_competitor_prices_check_date
    ON competitor_prices (check_date DESC);

CREATE INDEX IF NOT EXISTS idx_competitor_prices_product_name
    ON competitor_prices (product_name);

-- -----------------------------------------------------------------------------
-- (Optional) Table: raw_scrape_queue
-- Holds unprocessed raw HTML/text rows written by the external scraper.
-- The Postgres WAL trigger watches this table and fires the n8n workflow.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS raw_scrape_queue (
    id          SERIAL       PRIMARY KEY,
    raw_content TEXT         NOT NULL,
    source_url  VARCHAR(500),
    inserted_at TIMESTAMP    DEFAULT CURRENT_TIMESTAMP,
    processed   BOOLEAN      DEFAULT FALSE
);

-- Notify n8n automatically whenever a new raw row is inserted
-- (requires pg_notify to be available and the n8n trigger configured to LISTEN)
CREATE OR REPLACE FUNCTION notify_n8n_on_insert()
RETURNS TRIGGER AS $$
BEGIN
    PERFORM pg_notify('new_scrape_row', row_to_json(NEW)::text);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_notify_n8n ON raw_scrape_queue;
CREATE TRIGGER trg_notify_n8n
    AFTER INSERT ON raw_scrape_queue
    FOR EACH ROW EXECUTE FUNCTION notify_n8n_on_insert();
