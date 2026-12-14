-- GENERATED DDL PREVIEW ONLY; use Alembic migration and review in real PostgreSQL.
-- Independent MOHIM staging schema; NOT authoritative v0.3.3 E01-E41.


CREATE TABLE accounts (
	id SERIAL NOT NULL, 
	email VARCHAR(254) NOT NULL, 
	password_hash TEXT NOT NULL, 
	role VARCHAR(20) NOT NULL, 
	mfa_secret_encrypted TEXT NOT NULL, 
	active BOOLEAN NOT NULL, 
	failed_logins INTEGER NOT NULL, 
	last_totp_counter INTEGER, 
	locked_until TIMESTAMP WITH TIME ZONE, 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	PRIMARY KEY (id), 
	CONSTRAINT account_role_allowed CHECK (role IN ('admin','researcher','reviewer','patient'))
)

;
CREATE UNIQUE INDEX ix_accounts_email ON accounts (email);


CREATE TABLE condition_contexts (
	id SERIAL NOT NULL, 
	source_id VARCHAR(100) NOT NULL, 
	label JSON NOT NULL, 
	priorities JSON NOT NULL, 
	guardrail JSON NOT NULL, 
	reviewed_for_clinical_use BOOLEAN NOT NULL, 
	PRIMARY KEY (id), 
	UNIQUE (source_id)
)

;


CREATE TABLE evidence_entries (
	id SERIAL NOT NULL, 
	source_id VARCHAR(100) NOT NULL, 
	topic VARCHAR(140) NOT NULL, 
	claim JSON NOT NULL, 
	state VARCHAR(70) NOT NULL, 
	source_url TEXT, 
	full_record JSON NOT NULL, 
	reviewed_for_clinical_use BOOLEAN NOT NULL, 
	PRIMARY KEY (id), 
	UNIQUE (source_id)
)

;


CREATE TABLE food_aliases (
	id SERIAL NOT NULL, 
	internal_id VARCHAR(80) NOT NULL, 
	name_en VARCHAR(200) NOT NULL, 
	name_es VARCHAR(200) NOT NULL, 
	expected_fdc_id INTEGER, 
	verification_state VARCHAR(32) NOT NULL, 
	PRIMARY KEY (id), 
	CONSTRAINT food_alias_state CHECK (verification_state IN ('pending','verified','rejected')), 
	UNIQUE (internal_id)
)

;


CREATE TABLE food_snapshots (
	id SERIAL NOT NULL, 
	fdc_id INTEGER NOT NULL, 
	description TEXT NOT NULL, 
	data_type VARCHAR(80) NOT NULL, 
	publication_date VARCHAR(32), 
	source VARCHAR(50) NOT NULL, 
	payload_sha256 VARCHAR(64) NOT NULL, 
	payload_json JSON NOT NULL, 
	fetched_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	PRIMARY KEY (id), 
	CONSTRAINT uniq_fdc_payload UNIQUE (fdc_id, payload_sha256)
)

;
CREATE INDEX ix_food_snapshots_fdc_id ON food_snapshots (fdc_id);


CREATE TABLE schema_contracts (
	id SERIAL NOT NULL, 
	version VARCHAR(30) NOT NULL, 
	designation VARCHAR(150) NOT NULL, 
	status VARCHAR(50) NOT NULL, 
	decision_state JSON NOT NULL, 
	source_digest VARCHAR(64), 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	PRIMARY KEY (id), 
	UNIQUE (version)
)

;


CREATE TABLE audit_events (
	id SERIAL NOT NULL, 
	actor_id INTEGER, 
	operation VARCHAR(80) NOT NULL, 
	resource VARCHAR(80) NOT NULL, 
	reference VARCHAR(120), 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	PRIMARY KEY (id), 
	FOREIGN KEY(actor_id) REFERENCES accounts (id) ON DELETE SET NULL
)

;


CREATE TABLE food_nutrients (
	id SERIAL NOT NULL, 
	snapshot_id INTEGER NOT NULL, 
	nutrient_id INTEGER NOT NULL, 
	name VARCHAR(240) NOT NULL, 
	unit VARCHAR(32) NOT NULL, 
	amount_per_100g NUMERIC(18, 6) NOT NULL, 
	PRIMARY KEY (id), 
	CONSTRAINT uniq_snapshot_nutrient UNIQUE (snapshot_id, nutrient_id), 
	FOREIGN KEY(snapshot_id) REFERENCES food_snapshots (id) ON DELETE RESTRICT
)

;
CREATE INDEX ix_food_nutrients_snapshot_id ON food_nutrients (snapshot_id);


CREATE TABLE intake_entries (
	id SERIAL NOT NULL, 
	account_id INTEGER NOT NULL, 
	snapshot_id INTEGER NOT NULL, 
	grams NUMERIC(12, 2) NOT NULL, 
	eaten_on VARCHAR(10) NOT NULL, 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	PRIMARY KEY (id), 
	CONSTRAINT valid_grams CHECK (grams > 0 AND grams <= 5000), 
	FOREIGN KEY(account_id) REFERENCES accounts (id) ON DELETE RESTRICT, 
	FOREIGN KEY(snapshot_id) REFERENCES food_snapshots (id) ON DELETE RESTRICT
)

;
CREATE INDEX ix_intake_entries_account_id ON intake_entries (account_id);


CREATE TABLE login_sessions (
	id SERIAL NOT NULL, 
	account_id INTEGER NOT NULL, 
	token_hash VARCHAR(64) NOT NULL, 
	csrf_token VARCHAR(90) NOT NULL, 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	expires_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	revoked_at TIMESTAMP WITH TIME ZONE, 
	PRIMARY KEY (id), 
	FOREIGN KEY(account_id) REFERENCES accounts (id) ON DELETE CASCADE, 
	UNIQUE (token_hash)
)

;
CREATE INDEX ix_login_sessions_account_id ON login_sessions (account_id);


CREATE TABLE usda_request_events (
	id SERIAL NOT NULL, 
	actor_id INTEGER, 
	fdc_id INTEGER, 
	operation VARCHAR(40) NOT NULL, 
	outcome VARCHAR(30) NOT NULL, 
	response_status INTEGER, 
	upstream_remaining INTEGER, 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	PRIMARY KEY (id), 
	FOREIGN KEY(actor_id) REFERENCES accounts (id) ON DELETE SET NULL
)

;
