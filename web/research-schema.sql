-- Nutrition Operationalization v0.3.3 | additive relational schema, provisional.
-- No legacy public tables modified; no source fixtures or participant records loaded.
SET LOCAL lock_timeout = '5s';
CREATE SCHEMA nutrition_research;
REVOKE ALL ON SCHEMA nutrition_research FROM PUBLIC;
CREATE TYPE nutrition_research.tri_status AS ENUM ('yes','no','unknown','not_applicable','declined');
CREATE TYPE nutrition_research.basis_source AS ENUM ('self_report','clinician','record');
CREATE TYPE nutrition_research.life_stage AS ENUM ('infant','child','adolescent','adult','older_adult','pregnancy','lactation');
CREATE TYPE nutrition_research.reference_sex_category AS ENUM ('female','male','not_required','declined');
CREATE TYPE nutrition_research.applicability AS ENUM ('required','excluded','any');
CREATE TYPE nutrition_research.data_type AS ENUM ('foundation','sr_legacy','survey_fndds','branded','experimental','manual','other');
CREATE TYPE nutrition_research.product_category AS ENUM ('food','beverage','supplement','mushroom_extract','herb','other');
CREATE TYPE nutrition_research.preparation_state AS ENUM ('raw','cooked','dried','processed','unknown');
CREATE TYPE nutrition_research.estimation_method AS ENUM ('weighed','household_measure','photo_estimate','recall','label_serving','other');
CREATE TYPE nutrition_research.time_resolution_status AS ENUM ('resolved','ambiguous_unresolved','nonexistent_rejected','corrected');
CREATE TYPE nutrition_research.completeness AS ENUM ('complete','partial','unknown');
CREATE TYPE nutrition_research.contribution_status AS ENUM ('known','missing','incompatible','unavailable');
CREATE TYPE nutrition_research.missing_reason AS ENUM ('nutrient_absent_in_source','source_version_missing','binding_missing','unit_incompatible','form_incompatible','gram_basis_missing','recipe_unresolved','retention_missing','date_ineligible','synthetic_in_production');
CREATE TYPE nutrition_research.coverage_status AS ENUM ('complete','partial','unavailable');
CREATE TYPE nutrition_research.aggregation_basis AS ENUM ('window_total','daily_mean');
CREATE TYPE nutrition_research.window_kind AS ENUM ('local_calendar_day','rolling_24h','multi_day_calendar','custom');
CREATE TYPE nutrition_research.window_inclusion_policy AS ENUM ('denominator_dates_only','all_observed_dates');
CREATE TYPE nutrition_research.day_status AS ENUM ('complete','partial','unobserved','confirmed_zero_intake');
CREATE TYPE nutrition_research.day_basis AS ENUM ('logger_declaration','clinician_observation','device_record');
CREATE TYPE nutrition_research.incomplete_day_policy AS ENUM ('exclude','include_flagged');
CREATE TYPE nutrition_research.retention_decision_kind AS ENUM ('factor','no_adjustment');
CREATE TYPE nutrition_research.binding_reason AS ENUM ('initial','source_refresh','recipe_edit','rematch');
CREATE TYPE nutrition_research.snapshot_reason AS ENUM ('initial','intake_correction','binding_change','timeline_change','day_assessment_change','rule_change','reference_change','approval_change');
CREATE TYPE nutrition_research.reference_type AS ENUM ('RDA','AI','EAR','UL','DV','clinical_target');
CREATE TYPE nutrition_research.selection_block_reason AS ENUM ('unresolved_status','basis_insufficient','concurrent_status_unspecified','no_applicable_reference','timeline_conflict','multi_stratum','basis_incompatible');
CREATE TYPE nutrition_research.review_outcome AS ENUM ('reviewed','rejected');
CREATE TYPE nutrition_research.translation_status AS ENUM ('draft','reviewed','rejected','stale');
CREATE TYPE nutrition_research.translator_type AS ENUM ('person','automated');
CREATE TYPE nutrition_research.ingredient_kind AS ENUM ('food_source','nested_recipe');
CREATE TYPE nutrition_research.rule_family AS ENUM ('unit_conversion','retention','aggregation','day_assignment','reference_selection','timeline_selection','age_resolution');
CREATE TYPE nutrition_research.run_mode AS ENUM ('production','validation');
CREATE TYPE nutrition_research.evidence_family AS ENUM ('composition','dietary_observation','human_intervention','lab_animal_mechanism','traditional_practice','implementation_function');
CREATE TYPE nutrition_research.disposition AS ENUM ('supported','unsupported','indeterminate');
CREATE TYPE nutrition_research.validation_outcome AS ENUM ('pass','fail','error','not_run');
CREATE TABLE nutrition_research.implementation_release (
 release_id text PRIMARY KEY, spec_version text NOT NULL, source_sha256 text NOT NULL,
 source_library_id text NOT NULL, decisions jsonb NOT NULL, schema_installed_at timestamptz NOT NULL DEFAULT now(),
 calculation_engine_enabled boolean NOT NULL DEFAULT false CHECK (NOT calculation_engine_enabled),
 stratified_comparison_enabled boolean NOT NULL DEFAULT false CHECK (NOT stratified_comparison_enabled),
 readiness text NOT NULL DEFAULT 'relational_schema_only',
 notes text NOT NULL);
CREATE TABLE nutrition_research.entity_contract (entity_id text PRIMARY KEY, entity_name text UNIQUE NOT NULL, table_name text UNIQUE NOT NULL, definition jsonb NOT NULL);
CREATE TABLE nutrition_research.rule_contract (rule_id text PRIMARY KEY, definition jsonb NOT NULL, enforcement text NOT NULL);
CREATE TABLE nutrition_research.fixture_contract (fixture_id text PRIMARY KEY, definition jsonb NOT NULL);
CREATE TABLE nutrition_research.profile (
 "profile_id" uuid NOT NULL PRIMARY KEY,
 "pseudonymous_id" text NOT NULL,
 "created_at" timestamptz NOT NULL
);
COMMENT ON TABLE nutrition_research.profile IS 'E01 Profile | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.profile."profile_id" IS 'S* | Stable pseudonymous identity / Identidad seudónima';
COMMENT ON COLUMN nutrition_research.profile."pseudonymous_id" IS 'S* | Governance-issued pseudonym; no PHI / Seudónimo sin datos identificables';
COMMENT ON COLUMN nutrition_research.profile."created_at" IS 'S* | —';
CREATE TABLE nutrition_research.profile_timeline_version (
 "timeline_version_id" uuid NOT NULL PRIMARY KEY,
 "profile_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "asserted_at" timestamptz NOT NULL,
 "asserted_by" text NOT NULL,
 "correction_reason" text,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$')
);
COMMENT ON TABLE nutrition_research.profile_timeline_version IS 'E02 ProfileTimelineVersion | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.profile_timeline_version."timeline_version_id" IS 'S* | Immutable complete set of segments asserted at one instant / Conjunto completo e inmutable';
COMMENT ON COLUMN nutrition_research.profile_timeline_version."profile_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.profile_timeline_version."supersedes_nullable" IS 'S* | Same profile; one root; one successor / Misma cadena';
COMMENT ON COLUMN nutrition_research.profile_timeline_version."asserted_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.profile_timeline_version."asserted_by" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.profile_timeline_version."correction_reason" IS 'S* | Required when supersedes set / Obligatorio si corrección';
COMMENT ON COLUMN nutrition_research.profile_timeline_version."record_sha256" IS 'D | Over this row and its ordered segments / Sobre fila y segmentos';
CREATE TABLE nutrition_research.profile_segment (
 "segment_id" uuid NOT NULL PRIMARY KEY,
 "timeline_version_id" uuid NOT NULL,
 "effective_from" date NOT NULL,
 "effective_to" date,
 "age_reference" numeric(5,2) NOT NULL,
 "age_as_of" date NOT NULL,
 "reference_sex_category" nutrition_research.reference_sex_category NOT NULL,
 "life_stage" nutrition_research.life_stage NOT NULL,
 "pregnancy_status" nutrition_research.tri_status NOT NULL,
 "lactation_status" nutrition_research.tri_status NOT NULL,
 "gestational_week" integer,
 "postpartum_month" integer,
 "status_basis" text,
 "basis_source" nutrition_research.basis_source,
 "reference_set_version_id" uuid NOT NULL,
 "patient_goals" jsonb,
 "language" text NOT NULL,
 CHECK (effective_to IS NULL OR effective_to > effective_from),
 CHECK (age_reference >= 0),
 CHECK (gestational_week IS NULL OR (pregnancy_status='yes' AND gestational_week>=0)),
 CHECK (postpartum_month IS NULL OR (lactation_status='yes' AND postpartum_month>=0)),
 CHECK (life_stage <> 'pregnancy' OR pregnancy_status='yes'),
 CHECK (life_stage <> 'lactation' OR lactation_status='yes'),
 CHECK ((pregnancy_status <> 'not_applicable' AND lactation_status <> 'not_applicable') OR (nullif(btrim(status_basis),'') IS NOT NULL AND basis_source IS NOT NULL))
);
COMMENT ON TABLE nutrition_research.profile_segment IS 'E03 ProfileSegment | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.profile_segment."segment_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.profile_segment."timeline_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.profile_segment."effective_from" IS 'S* | Inclusive / Incluido';
COMMENT ON COLUMN nutrition_research.profile_segment."effective_to" IS 'S* | Exclusive; null = open; ≤ 1 open per version / Excluido; un abierto por versión';
COMMENT ON COLUMN nutrition_research.profile_segment."age_reference" IS 'S* | Age in years at age_as_of / Edad en age_as_of';
COMMENT ON COLUMN nutrition_research.profile_segment."age_as_of" IS 'S* | Anchor date for age resolution (§5.2) / Fecha ancla';
COMMENT ON COLUMN nutrition_research.profile_segment."reference_sex_category" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.profile_segment."life_stage" IS 'S* | Must agree with statuses (R13) / Debe concordar';
COMMENT ON COLUMN nutrition_research.profile_segment."pregnancy_status" IS 'S* | Never inferred / Nunca inferido';
COMMENT ON COLUMN nutrition_research.profile_segment."lactation_status" IS 'S* | Never inferred / Nunca inferido';
COMMENT ON COLUMN nutrition_research.profile_segment."gestational_week" IS 'S* | Only when pregnancy = yes';
COMMENT ON COLUMN nutrition_research.profile_segment."postpartum_month" IS 'S* | Only when lactation = yes';
COMMENT ON COLUMN nutrition_research.profile_segment."status_basis" IS 'S* | Required when either status = not_applicable / Obligatorio si not_applicable';
COMMENT ON COLUMN nutrition_research.profile_segment."basis_source" IS 'S* | Required with status_basis; governs §5.1 / Rige la tabla de aplicabilidad';
COMMENT ON COLUMN nutrition_research.profile_segment."reference_set_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.profile_segment."patient_goals" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.profile_segment."language" IS 'S* | —';
CREATE TABLE nutrition_research.hypothesis (
 "hypothesis_id" uuid NOT NULL PRIMARY KEY,
 "statement" text NOT NULL,
 "pathway_type" text NOT NULL,
 "alternatives" text NOT NULL,
 "boundaries" text NOT NULL,
 "registered_at" timestamptz NOT NULL,
 "supersedes_nullable" uuid
);
COMMENT ON TABLE nutrition_research.hypothesis IS 'E04 Hypothesis | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.hypothesis."hypothesis_id" IS 'S* | One MOHIM directional hypothesis / Hipótesis direccional';
COMMENT ON COLUMN nutrition_research.hypothesis."statement" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.hypothesis."pathway_type" IS 'S* | structural, relational, functional, agentic';
COMMENT ON COLUMN nutrition_research.hypothesis."alternatives" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.hypothesis."boundaries" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.hypothesis."registered_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.hypothesis."supersedes_nullable" IS 'S* | —';
CREATE TABLE nutrition_research.nutrient (
 "nutrient_id" uuid NOT NULL PRIMARY KEY,
 "supersedes_nullable" uuid,
 "usda_nutrient_number" text,
 "name_en" text NOT NULL,
 "canonical_unit" text NOT NULL,
 "nutrient_form" text NOT NULL,
 "equivalence_system" text,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$')
);
COMMENT ON TABLE nutrition_research.nutrient IS 'E05 Nutrient | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.nutrient."nutrient_id" IS 'S* | Immutable semantic identity; any change is a new row / Identidad inmutable';
COMMENT ON COLUMN nutrition_research.nutrient."supersedes_nullable" IS 'S* | Prior semantics / Semántica anterior';
COMMENT ON COLUMN nutrition_research.nutrient."usda_nutrient_number" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient."name_en" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient."canonical_unit" IS 'S* | Unit of all comparisons / Unidad canónica';
COMMENT ON COLUMN nutrition_research.nutrient."nutrient_form" IS 'S* | Mass or activity form / Forma';
COMMENT ON COLUMN nutrition_research.nutrient."equivalence_system" IS 'S* | Named system for activity forms / Sistema de equivalencia';
COMMENT ON COLUMN nutrition_research.nutrient."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.conversion_mapping (
 "mapping_id" uuid NOT NULL PRIMARY KEY,
 "supersedes_nullable" uuid,
 "from_nutrient_id" uuid NOT NULL,
 "to_nutrient_id" uuid NOT NULL,
 "factor" numeric(14,8) NOT NULL,
 "applicability_conditions" jsonb NOT NULL,
 "is_bioactivity" boolean NOT NULL,
 "source" text NOT NULL,
 "license" text NOT NULL,
 "reviewed_by" text NOT NULL,
 "reviewed_at" timestamptz NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (factor>0),
 CHECK (from_nutrient_id<>to_nutrient_id)
);
COMMENT ON TABLE nutrition_research.conversion_mapping IS 'E06 ConversionMapping | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.conversion_mapping."mapping_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.conversion_mapping."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.conversion_mapping."from_nutrient_id" IS 'S* | Source form / Forma origen';
COMMENT ON COLUMN nutrition_research.conversion_mapping."to_nutrient_id" IS 'S* | Target form / Forma destino';
COMMENT ON COLUMN nutrition_research.conversion_mapping."factor" IS 'S* | Multiply from-amount (in from canonical_unit) to get to-amount / Factor';
COMMENT ON COLUMN nutrition_research.conversion_mapping."applicability_conditions" IS 'S* | Machine-checkable preconditions (e.g. source form, population); empty = unconditional / Precondiciones';
COMMENT ON COLUMN nutrition_research.conversion_mapping."is_bioactivity" IS 'S* | True when the mapping is an equivalence, not a mass conversion; must be true to cross equivalence systems / Equivalencia, no masa';
COMMENT ON COLUMN nutrition_research.conversion_mapping."source" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.conversion_mapping."license" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.conversion_mapping."reviewed_by" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.conversion_mapping."reviewed_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.conversion_mapping."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.food_source (
 "food_source_id" uuid NOT NULL PRIMARY KEY,
 "product_category" nutrition_research.product_category NOT NULL,
 "created_at" timestamptz NOT NULL
);
COMMENT ON TABLE nutrition_research.food_source IS 'E07 FoodSource | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.food_source."food_source_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source."product_category" IS 'S* | Never mixed / Nunca mezclada';
COMMENT ON COLUMN nutrition_research.food_source."created_at" IS 'S* | —';
CREATE TABLE nutrition_research.food_source_version (
 "food_source_version_id" uuid NOT NULL PRIMARY KEY,
 "food_source_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "payload_sha256" text NOT NULL CHECK ("payload_sha256" ~ '^[0-9a-f]{64}$'),
 "fdc_id" integer,
 "name_original" text NOT NULL,
 "data_type" nutrition_research.data_type NOT NULL,
 "preparation_state" nutrition_research.preparation_state NOT NULL,
 "preparation_detail" text,
 "brand" text,
 "species" text,
 "concentration" text,
 "basis_quantity" numeric(10,3) NOT NULL,
 "basis_unit" text NOT NULL,
 "retrieved_at" timestamptz NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (basis_quantity>0),
 CHECK (fdc_id IS NULL OR fdc_id>0)
);
COMMENT ON TABLE nutrition_research.food_source_version IS 'E08 FoodSourceVersion | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.food_source_version."food_source_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."food_source_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."payload_sha256" IS 'S* | Raw payload hash (domain: payload) / Hash de bytes crudos';
COMMENT ON COLUMN nutrition_research.food_source_version."fdc_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."name_original" IS 'S* | Verbatim / Textual';
COMMENT ON COLUMN nutrition_research.food_source_version."data_type" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."preparation_state" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."preparation_detail" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."brand" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."species" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."concentration" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."basis_quantity" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."basis_unit" IS 'S* | g required for gram-dependent conversion / g obligatorio';
COMMENT ON COLUMN nutrition_research.food_source_version."retrieved_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.food_source_version."record_sha256" IS 'D | Canonical record (domain: record) / Registro canónico';
CREATE TABLE nutrition_research.source_payload (
 "payload_sha256" text NOT NULL PRIMARY KEY CHECK ("payload_sha256" ~ '^[0-9a-f]{64}$'),
 "media_type" text NOT NULL,
 "byte_length" integer NOT NULL,
 "storage_uri" text NOT NULL CHECK (length(btrim("storage_uri"))>0),
 "provenance_url" text CHECK (length(btrim("provenance_url"))>0),
 "retrieved_at" timestamptz NOT NULL,
 CHECK (byte_length>=0)
);
COMMENT ON TABLE nutrition_research.source_payload IS 'E09 SourcePayload | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.source_payload."payload_sha256" IS 'S* | Content address of raw bytes / Dirección por contenido';
COMMENT ON COLUMN nutrition_research.source_payload."media_type" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.source_payload."byte_length" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.source_payload."storage_uri" IS 'S* | Authoritative copy inside the governed boundary; retrievable / Copia autoritativa';
COMMENT ON COLUMN nutrition_research.source_payload."provenance_url" IS 'S* | External origin; never used for retrieval / Solo procedencia';
COMMENT ON COLUMN nutrition_research.source_payload."retrieved_at" IS 'S* | —';
CREATE TABLE nutrition_research.nutrient_source (
 "nutrient_source_id" uuid NOT NULL PRIMARY KEY,
 "food_source_id" uuid NOT NULL,
 "nutrient_id" uuid NOT NULL
);
COMMENT ON TABLE nutrition_research.nutrient_source IS 'E10 NutrientSource | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.nutrient_source."nutrient_source_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient_source."food_source_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient_source."nutrient_id" IS 'S* | —';
CREATE TABLE nutrition_research.nutrient_source_version (
 "nutrient_source_version_id" uuid NOT NULL PRIMARY KEY,
 "nutrient_source_id" uuid NOT NULL,
 "food_source_version_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "amount" numeric(14,6),
 "unit" text NOT NULL,
 "nutrient_form" text NOT NULL,
 "derivation" text,
 "uncertainty" jsonb,
 "is_verified_zero" boolean NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (amount IS NULL OR amount>=0),
 CHECK ((amount IS DISTINCT FROM 0 OR is_verified_zero) AND (NOT is_verified_zero OR amount=0 AND amount IS NOT NULL))
);
COMMENT ON TABLE nutrition_research.nutrient_source_version IS 'E11 NutrientSourceVersion | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."nutrient_source_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."nutrient_source_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."food_source_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."amount" IS 'S* | Null = not reported / Nulo = no informado';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."unit" IS 'S* | As reported / Informada';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."nutrient_form" IS 'S* | As reported; mapped via E06 or incompatible / Informada';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."derivation" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."uncertainty" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."is_verified_zero" IS 'S* | True only when source explicitly reports 0 / Solo si la fuente informa 0';
COMMENT ON COLUMN nutrition_research.nutrient_source_version."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.recipe (
 "recipe_id" uuid NOT NULL PRIMARY KEY,
 "profile_id" uuid
);
COMMENT ON TABLE nutrition_research.recipe IS 'E12 Recipe | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.recipe."recipe_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe."profile_id" IS 'S* | Null = shared / Nulo = compartida';
CREATE TABLE nutrition_research.recipe_version (
 "recipe_version_id" uuid NOT NULL PRIMARY KEY,
 "recipe_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "name_original" text NOT NULL,
 "finished_edible_yield_g" numeric(10,2) NOT NULL,
 "yield_method" nutrition_research.estimation_method NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 "created_at" timestamptz NOT NULL,
 CHECK (finished_edible_yield_g>0)
);
COMMENT ON TABLE nutrition_research.recipe_version IS 'E13 RecipeVersion | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.recipe_version."recipe_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe_version."recipe_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe_version."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe_version."name_original" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe_version."finished_edible_yield_g" IS 'S* | Per batch; > 0 / Por lote';
COMMENT ON COLUMN nutrition_research.recipe_version."yield_method" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe_version."record_sha256" IS 'D | Over row, ingredients, decisions / Fila e hijos';
COMMENT ON COLUMN nutrition_research.recipe_version."created_at" IS 'S* | —';
CREATE TABLE nutrition_research.recipe_ingredient (
 "recipe_ingredient_id" uuid NOT NULL PRIMARY KEY,
 "recipe_version_id" uuid NOT NULL,
 "ordinal" integer NOT NULL,
 "ingredient_kind" nutrition_research.ingredient_kind NOT NULL,
 "food_source_version_id" uuid,
 "nested_recipe_version_id" uuid,
 "input_grams" numeric(10,2) NOT NULL,
 "input_state" nutrition_research.preparation_state NOT NULL,
 CHECK (ordinal>0),
 CHECK (input_grams>0),
 CHECK ((ingredient_kind='food_source' AND food_source_version_id IS NOT NULL AND nested_recipe_version_id IS NULL) OR (ingredient_kind='nested_recipe' AND food_source_version_id IS NULL AND nested_recipe_version_id IS NOT NULL))
);
COMMENT ON TABLE nutrition_research.recipe_ingredient IS 'E14 RecipeIngredient | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.recipe_ingredient."recipe_ingredient_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe_ingredient."recipe_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe_ingredient."ordinal" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.recipe_ingredient."ingredient_kind" IS 'S* | XOR selector';
COMMENT ON COLUMN nutrition_research.recipe_ingredient."food_source_version_id" IS 'S* | Iff food_source';
COMMENT ON COLUMN nutrition_research.recipe_ingredient."nested_recipe_version_id" IS 'S* | Iff nested_recipe; acyclic';
COMMENT ON COLUMN nutrition_research.recipe_ingredient."input_grams" IS 'S* | Per batch, edible / Por lote';
COMMENT ON COLUMN nutrition_research.recipe_ingredient."input_state" IS 'S* | —';
CREATE TABLE nutrition_research.retention_decision (
 "retention_decision_id" uuid NOT NULL PRIMARY KEY,
 "recipe_ingredient_id" uuid NOT NULL,
 "nutrient_id" uuid NOT NULL,
 "decision_kind" nutrition_research.retention_decision_kind NOT NULL,
 "factor" numeric(6,4),
 "reason" text,
 "source" text NOT NULL,
 "license" text NOT NULL,
 "reuse_rights_verified_at" timestamptz,
 "synthetic" boolean NOT NULL,
 "assumption_note" text,
 CHECK ((decision_kind='factor' AND factor IS NOT NULL AND factor BETWEEN 0 AND 1) OR (decision_kind='no_adjustment' AND factor IS NULL AND nullif(btrim(reason),'') IS NOT NULL))
);
COMMENT ON TABLE nutrition_research.retention_decision IS 'E15 RetentionDecision | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.retention_decision."retention_decision_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.retention_decision."recipe_ingredient_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.retention_decision."nutrient_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.retention_decision."decision_kind" IS 'S* | factor: sourced measured/estimated retention, 0–1 inclusive (1.0000 = measured full retention); no_adjustment: documented decision to apply none / Factor (incluye 1.0000 medido) o sin ajuste';
COMMENT ON COLUMN nutrition_research.retention_decision."factor" IS 'S* | Required iff factor; 0 ≤ f ≤ 1';
COMMENT ON COLUMN nutrition_research.retention_decision."reason" IS 'S* | Required iff no_adjustment';
COMMENT ON COLUMN nutrition_research.retention_decision."source" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.retention_decision."license" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.retention_decision."reuse_rights_verified_at" IS 'S* | Null ⇒ unusable in production (R41)';
COMMENT ON COLUMN nutrition_research.retention_decision."synthetic" IS 'S* | True ⇒ never usable in production (R42) / Nunca en producción';
COMMENT ON COLUMN nutrition_research.retention_decision."assumption_note" IS 'S* | —';
CREATE TABLE nutrition_research.intake (
 "intake_id" uuid NOT NULL PRIMARY KEY,
 "profile_id" uuid NOT NULL,
 "created_at" timestamptz NOT NULL
);
COMMENT ON TABLE nutrition_research.intake IS 'E16 Intake | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.intake."intake_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake."profile_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake."created_at" IS 'S* | —';
CREATE TABLE nutrition_research.intake_version (
 "intake_version_id" uuid NOT NULL PRIMARY KEY,
 "intake_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "observed_at_utc" timestamptz,
 "original_local_datetime" timestamp without time zone NOT NULL,
 "original_utc_offset" interval,
 "original_timezone" text NOT NULL,
 "time_resolution_status" nutrition_research.time_resolution_status NOT NULL,
 "entered_food_source_version_id" uuid,
 "entered_recipe_version_id" uuid,
 "grams_consumed" numeric(10,2) NOT NULL,
 "batch_multiplier" numeric(6,3) NOT NULL,
 "estimation_method" nutrition_research.estimation_method NOT NULL,
 "product_category" nutrition_research.product_category NOT NULL,
 "completeness" nutrition_research.completeness NOT NULL,
 "correction_reason" text,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (grams_consumed>0),
 CHECK (batch_multiplier>0),
 CHECK ((entered_food_source_version_id IS NOT NULL)::int+(entered_recipe_version_id IS NOT NULL)::int=1),
 CHECK (supersedes_nullable IS NULL OR nullif(btrim(correction_reason),'') IS NOT NULL)
);
COMMENT ON TABLE nutrition_research.intake_version IS 'E17 IntakeVersion | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.intake_version."intake_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_version."intake_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_version."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_version."observed_at_utc" IS 'D | Null until resolved/corrected';
COMMENT ON COLUMN nutrition_research.intake_version."original_local_datetime" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_version."original_utc_offset" IS 'S* | Required on an ambiguous hour / Obligatorio en hora ambigua';
COMMENT ON COLUMN nutrition_research.intake_version."original_timezone" IS 'S* | IANA';
COMMENT ON COLUMN nutrition_research.intake_version."time_resolution_status" IS 'D | —';
COMMENT ON COLUMN nutrition_research.intake_version."entered_food_source_version_id" IS 'S* | As matched at entry; calculation uses E18 / Al ingresar';
COMMENT ON COLUMN nutrition_research.intake_version."entered_recipe_version_id" IS 'S* | XOR with food';
COMMENT ON COLUMN nutrition_research.intake_version."grams_consumed" IS 'S* | Edible grams / Gramos comestibles';
COMMENT ON COLUMN nutrition_research.intake_version."batch_multiplier" IS 'S* | Batches prepared; default 1; stock-fraction check only (R39) / Solo existencias';
COMMENT ON COLUMN nutrition_research.intake_version."estimation_method" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_version."product_category" IS 'D | —';
COMMENT ON COLUMN nutrition_research.intake_version."completeness" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_version."correction_reason" IS 'S* | Required when supersedes set';
COMMENT ON COLUMN nutrition_research.intake_version."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.intake_binding (
 "binding_id" uuid NOT NULL PRIMARY KEY,
 "intake_version_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "food_source_version_id" uuid,
 "recipe_version_id" uuid,
 "binding_reason" nutrition_research.binding_reason NOT NULL,
 "bound_by" text NOT NULL,
 "bound_at" timestamptz NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK ((food_source_version_id IS NOT NULL)::int+(recipe_version_id IS NOT NULL)::int=1)
);
COMMENT ON TABLE nutrition_research.intake_binding IS 'E18 IntakeBinding | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.intake_binding."binding_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_binding."intake_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_binding."supersedes_nullable" IS 'S* | Same intake_version_id';
COMMENT ON COLUMN nutrition_research.intake_binding."food_source_version_id" IS 'S* | XOR';
COMMENT ON COLUMN nutrition_research.intake_binding."recipe_version_id" IS 'S* | XOR';
COMMENT ON COLUMN nutrition_research.intake_binding."binding_reason" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_binding."bound_by" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_binding."bound_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intake_binding."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.calculation_rule_version (
 "rule_version_id" uuid NOT NULL PRIMARY KEY,
 "rule_family" nutrition_research.rule_family NOT NULL,
 "version_label" text NOT NULL,
 "supersedes_nullable" uuid,
 "specification" text NOT NULL,
 "implementation_uri" text NOT NULL CHECK (length(btrim("implementation_uri"))>0),
 "executable_sha256" text NOT NULL CHECK ("executable_sha256" ~ '^[0-9a-f]{64}$'),
 "reviewed_by" text NOT NULL,
 "reviewed_at" timestamptz NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$')
);
COMMENT ON TABLE nutrition_research.calculation_rule_version IS 'E19 CalculationRuleVersion | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."rule_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."rule_family" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."version_label" IS 'S* | Semantic version';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."specification" IS 'S* | Human-readable rule / Texto de la regla';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."implementation_uri" IS 'S* | Executable retained inside the governed boundary / Ejecutable retenido';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."executable_sha256" IS 'S* | Hash of the executable bytes (domain: executable) / Hash del ejecutable';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."reviewed_by" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."reviewed_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.calculation_rule_version."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.day_assessment (
 "day_assessment_id" uuid NOT NULL PRIMARY KEY,
 "profile_id" uuid NOT NULL,
 "local_date" date NOT NULL,
 "logging_timezone" text NOT NULL,
 "status" nutrition_research.day_status NOT NULL,
 "declarant" text NOT NULL,
 "declarant_role" text NOT NULL,
 "assessed_at" timestamptz NOT NULL,
 "basis" nutrition_research.day_basis NOT NULL,
 "note" text,
 "supersedes_nullable" uuid
);
COMMENT ON TABLE nutrition_research.day_assessment IS 'E20 DayAssessment | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.day_assessment."day_assessment_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.day_assessment."profile_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.day_assessment."local_date" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.day_assessment."logging_timezone" IS 'S* | IANA; defines the assessed interval; part of chain identity / Define el intervalo';
COMMENT ON COLUMN nutrition_research.day_assessment."status" IS 'S* | confirmed_zero_intake = declarant confirms nothing consumed on that interval (§5.3) / Cero confirmado';
COMMENT ON COLUMN nutrition_research.day_assessment."declarant" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.day_assessment."declarant_role" IS 'S* | logger, clinician, device';
COMMENT ON COLUMN nutrition_research.day_assessment."assessed_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.day_assessment."basis" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.day_assessment."note" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.day_assessment."supersedes_nullable" IS 'S* | Same (profile_id, local_date, logging_timezone)';
CREATE TABLE nutrition_research.observation_window (
 "window_id" uuid NOT NULL PRIMARY KEY,
 "profile_id" uuid NOT NULL,
 "window_kind" nutrition_research.window_kind NOT NULL,
 "analysis_timezone" text NOT NULL,
 "start_local" timestamp without time zone NOT NULL,
 "end_local" timestamp without time zone NOT NULL,
 "start_utc" timestamptz NOT NULL,
 "end_utc" timestamptz NOT NULL,
 "duration_hours" numeric(8,4) NOT NULL,
 "expected_dates" date[] NOT NULL,
 "incomplete_day_policy" nutrition_research.incomplete_day_policy NOT NULL,
 "window_inclusion_policy" nutrition_research.window_inclusion_policy NOT NULL,
 "day_assignment_rule_version_id" uuid NOT NULL,
 CHECK (end_local>start_local),
 CHECK (end_utc>start_utc),
 CHECK (duration_hours>0),
 CHECK (cardinality(expected_dates)>0)
);
COMMENT ON TABLE nutrition_research.observation_window IS 'E21 ObservationWindow | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.observation_window."window_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.observation_window."profile_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.observation_window."window_kind" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.observation_window."analysis_timezone" IS 'S* | IANA; never changed by travel / Nunca cambia por viaje';
COMMENT ON COLUMN nutrition_research.observation_window."start_local" IS 'S* | Inclusive';
COMMENT ON COLUMN nutrition_research.observation_window."end_local" IS 'S* | Exclusive';
COMMENT ON COLUMN nutrition_research.observation_window."start_utc" IS 'D | Under manifest tzdata_version';
COMMENT ON COLUMN nutrition_research.observation_window."end_utc" IS 'D | —';
COMMENT ON COLUMN nutrition_research.observation_window."duration_hours" IS 'D | 23/24/25 for one local day';
COMMENT ON COLUMN nutrition_research.observation_window."expected_dates" IS 'D | —';
COMMENT ON COLUMN nutrition_research.observation_window."incomplete_day_policy" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.observation_window."window_inclusion_policy" IS 'S* | Governs in_window_total (R42) / Rige el total de ventana';
COMMENT ON COLUMN nutrition_research.observation_window."day_assignment_rule_version_id" IS 'S* | —';
CREATE TABLE nutrition_research.window_snapshot (
 "snapshot_id" uuid NOT NULL PRIMARY KEY,
 "window_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "manifest_id" uuid NOT NULL,
 "frozen_at" timestamptz NOT NULL,
 "snapshot_reason" nutrition_research.snapshot_reason NOT NULL,
 "member_count" integer NOT NULL,
 "observed_date_count" integer NOT NULL,
 "complete_date_count" integer NOT NULL,
 "partial_date_count" integer NOT NULL,
 "confirmed_zero_date_count" integer NOT NULL,
 "unobserved_date_count" integer NOT NULL,
 "denominator_dates" date[] NOT NULL,
 "stratum_count" integer NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (member_count>=0),
 CHECK (stratum_count>=0),
 CHECK (observed_date_count>=0),
 CHECK (complete_date_count>=0),
 CHECK (partial_date_count>=0),
 CHECK (confirmed_zero_date_count>=0),
 CHECK (unobserved_date_count>=0)
);
COMMENT ON TABLE nutrition_research.window_snapshot IS 'E22 WindowSnapshot | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.window_snapshot."snapshot_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."window_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."manifest_id" IS 'S* | Shared; not unique / Compartible';
COMMENT ON COLUMN nutrition_research.window_snapshot."frozen_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."snapshot_reason" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."member_count" IS 'D | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."observed_date_count" IS 'D | Distinct assigned dates with ≥ 1 member';
COMMENT ON COLUMN nutrition_research.window_snapshot."complete_date_count" IS 'D | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."partial_date_count" IS 'D | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."confirmed_zero_date_count" IS 'D | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."unobserved_date_count" IS 'D | —';
COMMENT ON COLUMN nutrition_research.window_snapshot."denominator_dates" IS 'D | complete ∪ confirmed_zero ∪ (partial iff include_flagged); never unobserved';
COMMENT ON COLUMN nutrition_research.window_snapshot."stratum_count" IS 'D | Distinct (segment, age stratum) across eligible members (§5.4) / Estratos';
COMMENT ON COLUMN nutrition_research.window_snapshot."record_sha256" IS 'D | Over members, days, manifest_id';
CREATE TABLE nutrition_research.window_snapshot_member (
 "member_id" uuid NOT NULL PRIMARY KEY,
 "snapshot_id" uuid NOT NULL,
 "intake_version_id" uuid NOT NULL,
 "binding_id" uuid NOT NULL,
 "profile_segment_id" uuid,
 "resolved_age" numeric(6,3),
 "assigned_local_date" date NOT NULL,
 "in_daily_mean" boolean NOT NULL,
 "in_window_total" boolean NOT NULL
);
COMMENT ON TABLE nutrition_research.window_snapshot_member IS 'E23 WindowSnapshotMember | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."member_id" IS 'S* | Addressable key / Clave direccionable';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."snapshot_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."intake_version_id" IS 'S* | One version per intake_id per snapshot';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."binding_id" IS 'S* | Current at frozen_at';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."profile_segment_id" IS 'D | Pinned timeline’s segment containing assigned_local_date; null ⇒ timeline_conflict';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."resolved_age" IS 'D | Age on assigned_local_date per §5.2';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."assigned_local_date" IS 'D | —';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."in_daily_mean" IS 'D | assigned_local_date ∈ denominator_dates';
COMMENT ON COLUMN nutrition_research.window_snapshot_member."in_window_total" IS 'D | Per window_inclusion_policy';
CREATE TABLE nutrition_research.window_snapshot_day (
 "snapshot_day_id" uuid NOT NULL PRIMARY KEY,
 "snapshot_id" uuid NOT NULL,
 "local_date" date NOT NULL,
 "day_start_utc" timestamptz NOT NULL,
 "day_end_utc" timestamptz NOT NULL,
 "day_assessment_id" uuid,
 "interval_match" boolean NOT NULL,
 "status" nutrition_research.day_status NOT NULL,
 "in_denominator" boolean NOT NULL
);
COMMENT ON TABLE nutrition_research.window_snapshot_day IS 'E24 WindowSnapshotDay | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."snapshot_day_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."snapshot_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."local_date" IS 'S* | In analysis_timezone';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."day_start_utc" IS 'D | —';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."day_end_utc" IS 'D | Exclusive';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."day_assessment_id" IS 'S* | Pinned only when interval_match';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."interval_match" IS 'D | Assessment interval under logging_timezone equals [day_start_utc, day_end_utc)';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."status" IS 'D | Assessment status when matched, else unobserved';
COMMENT ON COLUMN nutrition_research.window_snapshot_day."in_denominator" IS 'D | —';
CREATE TABLE nutrition_research.version_manifest (
 "manifest_id" uuid NOT NULL PRIMARY KEY,
 "timeline_as_of" timestamptz NOT NULL,
 "tzdata_version" text NOT NULL,
 "run_mode" nutrition_research.run_mode NOT NULL,
 "profile_timeline_version_id" uuid NOT NULL,
 "binding_ids" uuid[] NOT NULL,
 "food_source_version_ids" uuid[] NOT NULL,
 "nutrient_source_version_ids" uuid[] NOT NULL,
 "recipe_version_ids" uuid[] NOT NULL,
 "retention_decision_ids" uuid[] NOT NULL,
 "conversion_mapping_ids" uuid[] NOT NULL,
 "day_assessments" jsonb NOT NULL,
 "reference_set_version_id" uuid NOT NULL,
 "rule_version_ids" uuid[] NOT NULL,
 "assessment_method_approval_id" uuid,
 "stratified_rule_version_id" uuid,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (nullif(btrim(tzdata_version),'') IS NOT NULL),
 CHECK (stratified_rule_version_id IS NULL),
 CHECK (cardinality(rule_version_ids)=7)
);
COMMENT ON TABLE nutrition_research.version_manifest IS 'E25 VersionManifest | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.version_manifest."manifest_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.version_manifest."timeline_as_of" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.version_manifest."tzdata_version" IS 'S* | IANA release';
COMMENT ON COLUMN nutrition_research.version_manifest."run_mode" IS 'S* | production or validation (R41, R42)';
COMMENT ON COLUMN nutrition_research.version_manifest."profile_timeline_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.version_manifest."binding_ids" IS 'S* | Ordered by member';
COMMENT ON COLUMN nutrition_research.version_manifest."food_source_version_ids" IS 'D | Transitive closure';
COMMENT ON COLUMN nutrition_research.version_manifest."nutrient_source_version_ids" IS 'D | —';
COMMENT ON COLUMN nutrition_research.version_manifest."recipe_version_ids" IS 'D | —';
COMMENT ON COLUMN nutrition_research.version_manifest."retention_decision_ids" IS 'D | —';
COMMENT ON COLUMN nutrition_research.version_manifest."conversion_mapping_ids" IS 'D | Mappings reachable for nutrients in scope';
COMMENT ON COLUMN nutrition_research.version_manifest."day_assessments" IS 'S* | Ordered [{date, day_assessment_id or null}]';
COMMENT ON COLUMN nutrition_research.version_manifest."reference_set_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.version_manifest."rule_version_ids" IS 'S* | Exactly one per rule_family (seven)';
COMMENT ON COLUMN nutrition_research.version_manifest."assessment_method_approval_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.version_manifest."stratified_rule_version_id" IS 'S* | Declared stratified calculation for multi-stratum windows (§5.4); null ⇒ blocked';
COMMENT ON COLUMN nutrition_research.version_manifest."record_sha256" IS 'D | Canonical record; equal hash ⇒ same row reused';
CREATE TABLE nutrition_research.reference_set_version (
 "reference_set_version_id" uuid NOT NULL PRIMARY KEY,
 "reference_set_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "name" text NOT NULL,
 "publisher" text NOT NULL,
 "publication_version" text NOT NULL,
 "source_url" text NOT NULL CHECK (length(btrim("source_url"))>0),
 "is_clinical_set" boolean NOT NULL,
 "reviewer" text NOT NULL,
 "reviewed_at" timestamptz NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$')
);
COMMENT ON TABLE nutrition_research.reference_set_version IS 'E26 ReferenceSetVersion | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.reference_set_version."reference_set_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference_set_version."reference_set_id" IS 'S* | Series identity';
COMMENT ON COLUMN nutrition_research.reference_set_version."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference_set_version."name" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference_set_version."publisher" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference_set_version."publication_version" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference_set_version."source_url" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference_set_version."is_clinical_set" IS 'S* | Only clinical_target rows, and vice versa';
COMMENT ON COLUMN nutrition_research.reference_set_version."reviewer" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference_set_version."reviewed_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference_set_version."record_sha256" IS 'D | Over all child Reference rows';
CREATE TABLE nutrition_research.reference (
 "reference_id" uuid NOT NULL PRIMARY KEY,
 "reference_set_version_id" uuid NOT NULL,
 "nutrient_id" uuid NOT NULL,
 "reference_type" nutrition_research.reference_type NOT NULL,
 "value" numeric(14,6) NOT NULL,
 "unit" text NOT NULL,
 "life_stage" nutrition_research.life_stage NOT NULL,
 "reference_sex_category" nutrition_research.reference_sex_category NOT NULL,
 "age_min" numeric(5,2) NOT NULL,
 "age_max" numeric(5,2) NOT NULL,
 "pregnancy_applicability" nutrition_research.applicability NOT NULL,
 "lactation_applicability" nutrition_research.applicability NOT NULL,
 "applicable_sources" text,
 "applicable_forms" text,
 "clinical_indication" text,
 "clinical_reviewer" text,
 "clinical_profile_id" uuid,
 "effective_from" date NOT NULL,
 "effective_to" date,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (value>0),
 CHECK (age_min>=0 AND age_max>age_min),
 CHECK (effective_to IS NULL OR effective_to>effective_from),
 CHECK ((reference_type='clinical_target' AND clinical_profile_id IS NOT NULL AND nullif(btrim(clinical_indication),'') IS NOT NULL AND nullif(btrim(clinical_reviewer),'') IS NOT NULL) OR (reference_type<>'clinical_target' AND clinical_profile_id IS NULL AND clinical_indication IS NULL AND clinical_reviewer IS NULL))
);
COMMENT ON TABLE nutrition_research.reference IS 'E27 Reference | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.reference."reference_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."reference_set_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."nutrient_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."reference_type" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."value" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."unit" IS 'S* | Convertible to canonical_unit';
COMMENT ON COLUMN nutrition_research.reference."life_stage" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."reference_sex_category" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."age_min" IS 'S* | Inclusive, years';
COMMENT ON COLUMN nutrition_research.reference."age_max" IS 'S* | Exclusive, years';
COMMENT ON COLUMN nutrition_research.reference."pregnancy_applicability" IS 'S* | §5.1';
COMMENT ON COLUMN nutrition_research.reference."lactation_applicability" IS 'S* | §5.1';
COMMENT ON COLUMN nutrition_research.reference."applicable_sources" IS 'S* | UL scope';
COMMENT ON COLUMN nutrition_research.reference."applicable_forms" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."clinical_indication" IS 'S* | Iff clinical_target';
COMMENT ON COLUMN nutrition_research.reference."clinical_reviewer" IS 'S* | Iff clinical_target';
COMMENT ON COLUMN nutrition_research.reference."clinical_profile_id" IS 'S* | Iff clinical_target';
COMMENT ON COLUMN nutrition_research.reference."effective_from" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."effective_to" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.reference."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.assessment_method (
 "assessment_method_id" uuid NOT NULL PRIMARY KEY,
 "name" text NOT NULL
);
COMMENT ON TABLE nutrition_research.assessment_method IS 'E28 AssessmentMethod | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.assessment_method."assessment_method_id" IS 'S* | Stable identity / Identidad';
COMMENT ON COLUMN nutrition_research.assessment_method."name" IS 'S* | —';
CREATE TABLE nutrition_research.assessment_method_version (
 "method_version_id" uuid NOT NULL PRIMARY KEY,
 "assessment_method_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "version_label" text NOT NULL,
 "population_scope" text NOT NULL,
 "nutrient_scope" uuid[] NOT NULL,
 "source" text NOT NULL,
 "usual_intake_method" text NOT NULL,
 "min_observed_days" integer NOT NULL,
 "within_person_variability_method" text NOT NULL,
 "requirement_uncertainty_method" text NOT NULL,
 "assumptions" text NOT NULL,
 "applicability_checks" jsonb NOT NULL,
 "uncertainty_output" text NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (population_scope IN ('individual','group')),
 CHECK (min_observed_days>0),
 CHECK (cardinality(nutrient_scope)>0)
);
COMMENT ON TABLE nutrition_research.assessment_method_version IS 'E29 AssessmentMethodVersion | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.assessment_method_version."method_version_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."assessment_method_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."supersedes_nullable" IS 'S* | A change is a new version / Cambio = versión nueva';
COMMENT ON COLUMN nutrition_research.assessment_method_version."version_label" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."population_scope" IS 'S* | individual or group';
COMMENT ON COLUMN nutrition_research.assessment_method_version."nutrient_scope" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."source" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."usual_intake_method" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."min_observed_days" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."within_person_variability_method" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."requirement_uncertainty_method" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."assumptions" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."applicability_checks" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."uncertainty_output" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_version."record_sha256" IS 'D | Specification fields only; no review state / Solo especificación';
CREATE TABLE nutrition_research.assessment_method_approval (
 "approval_id" uuid NOT NULL PRIMARY KEY,
 "method_version_id" uuid NOT NULL,
 "outcome" nutrition_research.review_outcome NOT NULL,
 "reviewer" text NOT NULL,
 "reviewed_at" timestamptz NOT NULL,
 "supersedes_nullable" uuid
);
COMMENT ON TABLE nutrition_research.assessment_method_approval IS 'E30 AssessmentMethodApproval | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.assessment_method_approval."approval_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_approval."method_version_id" IS 'S* | Approves one immutable version';
COMMENT ON COLUMN nutrition_research.assessment_method_approval."outcome" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_approval."reviewer" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_approval."reviewed_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.assessment_method_approval."supersedes_nullable" IS 'S* | Same method_version_id';
CREATE TABLE nutrition_research.comparison (
 "comparison_id" uuid NOT NULL PRIMARY KEY,
 "snapshot_id" uuid NOT NULL,
 "nutrient_id" uuid NOT NULL,
 "aggregation_basis" nutrition_research.aggregation_basis NOT NULL,
 "eligible_member_ids" uuid[] NOT NULL,
 "selected_profile_segment_id" uuid,
 "selected_age_stratum" jsonb,
 "expected_contribution_count" integer NOT NULL,
 "known_contribution_count" integer NOT NULL,
 "known_total" numeric(14,6),
 "denominator_date_count" integer,
 "daily_mean" numeric(14,6),
 "coverage_status" nutrition_research.coverage_status NOT NULL,
 "missing_item_count" integer NOT NULL,
 "missing_contribution_ids" uuid[] NOT NULL,
 "reference_id" uuid,
 "selection_block_reason" nutrition_research.selection_block_reason,
 "reference_percent" numeric(8,3),
 "partial_subtotal_ratio" numeric(8,3),
 "adequacy_inference" jsonb,
 "calculation_artifact_id" uuid NOT NULL,
 "interpretation" text NOT NULL,
 CHECK (expected_contribution_count>=0 AND known_contribution_count BETWEEN 0 AND expected_contribution_count),
 CHECK (missing_item_count>=0),
 CHECK (known_total IS NULL OR known_total>=0),
 CHECK ((aggregation_basis='daily_mean' AND denominator_date_count IS NOT NULL AND denominator_date_count>=0) OR (aggregation_basis='window_total' AND denominator_date_count IS NULL AND daily_mean IS NULL)),
 CHECK (denominator_date_count IS DISTINCT FROM 0 OR daily_mean IS NULL),
 CHECK (coverage_status='complete' OR reference_percent IS NULL),
 CHECK (reference_percent IS NULL OR reference_id IS NOT NULL),
 CHECK (selection_block_reason IS NULL OR (reference_id IS NULL AND reference_percent IS NULL AND adequacy_inference IS NULL)),
 CHECK (aggregation_basis<>'window_total' OR reference_percent IS NULL)
);
COMMENT ON TABLE nutrition_research.comparison IS 'E31 Comparison | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.comparison."comparison_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.comparison."snapshot_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.comparison."nutrient_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.comparison."aggregation_basis" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.comparison."eligible_member_ids" IS 'D | E23.member_id with in_daily_mean (daily_mean) or in_window_total (window_total); each must belong to snapshot_id';
COMMENT ON COLUMN nutrition_research.comparison."selected_profile_segment_id" IS 'D | Null when multi_stratum or timeline_conflict';
COMMENT ON COLUMN nutrition_research.comparison."selected_age_stratum" IS 'D | {age_min, age_max} of the matched reference; null when blocked';
COMMENT ON COLUMN nutrition_research.comparison."expected_contribution_count" IS 'D | Leaves across eligible members';
COMMENT ON COLUMN nutrition_research.comparison."known_contribution_count" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison."known_total" IS 'D | Σ known amounts; 0 when all eligible dates are confirmed_zero and no contributions exist (§5.3); null when no known value and no confirmed-zero basis';
COMMENT ON COLUMN nutrition_research.comparison."denominator_date_count" IS 'D | daily_mean only';
COMMENT ON COLUMN nutrition_research.comparison."daily_mean" IS 'D | known_total ÷ denominator_date_count; null on 0';
COMMENT ON COLUMN nutrition_research.comparison."coverage_status" IS 'D | §5.3 definition';
COMMENT ON COLUMN nutrition_research.comparison."missing_item_count" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison."missing_contribution_ids" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison."reference_id" IS 'D | Null when blocked';
COMMENT ON COLUMN nutrition_research.comparison."selection_block_reason" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison."reference_percent" IS 'D | Only when coverage complete, reference set, basis compatible';
COMMENT ON COLUMN nutrition_research.comparison."partial_subtotal_ratio" IS 'D | Never implies adequacy or absence of excess';
COMMENT ON COLUMN nutrition_research.comparison."adequacy_inference" IS 'D | Null unless manifest approval outcome = reviewed and method applicable';
COMMENT ON COLUMN nutrition_research.comparison."calculation_artifact_id" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison."interpretation" IS 'D | Canonical token';
CREATE TABLE nutrition_research.comparison_contribution (
 "contribution_id" uuid NOT NULL PRIMARY KEY,
 "comparison_id" uuid NOT NULL,
 "member_id" uuid NOT NULL,
 "binding_id" uuid NOT NULL,
 "ingredient_path" uuid[] NOT NULL,
 "food_source_version_id" uuid,
 "nutrient_source_version_id" uuid,
 "conversion_mapping_id" uuid,
 "leaf_grams" numeric(10,3) NOT NULL,
 "retention_steps_applied" integer NOT NULL,
 "cumulative_retention" numeric(8,6) NOT NULL,
 "amount" numeric(14,6),
 "status" nutrition_research.contribution_status NOT NULL,
 "missing_reason" nutrition_research.missing_reason,
 "conversion_rule_version_id" uuid NOT NULL,
 "retention_rule_version_id" uuid,
 CHECK (leaf_grams>=0),
 CHECK (retention_steps_applied>=0),
 CHECK (cumulative_retention BETWEEN 0 AND 1),
 CHECK ((status='known' AND amount IS NOT NULL AND missing_reason IS NULL) OR (status<>'known' AND amount IS NULL AND missing_reason IS NOT NULL))
);
COMMENT ON TABLE nutrition_research.comparison_contribution IS 'E32 ComparisonContribution | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.comparison_contribution."contribution_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.comparison_contribution."comparison_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.comparison_contribution."member_id" IS 'D | Must be in eligible_member_ids';
COMMENT ON COLUMN nutrition_research.comparison_contribution."binding_id" IS 'D | = member’s binding';
COMMENT ON COLUMN nutrition_research.comparison_contribution."ingredient_path" IS 'D | E14 ids from binding root; empty for simple food';
COMMENT ON COLUMN nutrition_research.comparison_contribution."food_source_version_id" IS 'D | Leaf';
COMMENT ON COLUMN nutrition_research.comparison_contribution."nutrient_source_version_id" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison_contribution."conversion_mapping_id" IS 'D | When a form mapping was applied';
COMMENT ON COLUMN nutrition_research.comparison_contribution."leaf_grams" IS 'D | After per-batch share scaling (R39)';
COMMENT ON COLUMN nutrition_research.comparison_contribution."retention_steps_applied" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison_contribution."cumulative_retention" IS 'D | Π factor_applied';
COMMENT ON COLUMN nutrition_research.comparison_contribution."amount" IS 'D | Canonical unit';
COMMENT ON COLUMN nutrition_research.comparison_contribution."status" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison_contribution."missing_reason" IS 'D | Iff status ≠ known';
COMMENT ON COLUMN nutrition_research.comparison_contribution."conversion_rule_version_id" IS 'D | —';
COMMENT ON COLUMN nutrition_research.comparison_contribution."retention_rule_version_id" IS 'D | —';
CREATE TABLE nutrition_research.contribution_retention_step (
 "step_id" uuid NOT NULL PRIMARY KEY,
 "contribution_id" uuid NOT NULL,
 "step_ordinal" integer NOT NULL,
 "recipe_version_id" uuid NOT NULL,
 "recipe_ingredient_id" uuid NOT NULL,
 "retention_decision_id" uuid NOT NULL,
 "concentration_share" numeric(10,6) NOT NULL,
 "leaf_grams_through" numeric(10,3) NOT NULL,
 "amount_before" numeric(14,6) NOT NULL,
 "factor_applied" numeric(6,4) NOT NULL,
 "amount_after" numeric(14,6) NOT NULL,
 CHECK (step_ordinal>0),
 CHECK (concentration_share>0),
 CHECK (leaf_grams_through>=0),
 CHECK (factor_applied BETWEEN 0 AND 1),
 CHECK (amount_before>=0 AND amount_after>=0)
);
COMMENT ON TABLE nutrition_research.contribution_retention_step IS 'E33 ContributionRetentionStep | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."step_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."contribution_id" IS 'D | —';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."step_ordinal" IS 'D | 1 = outermost';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."recipe_version_id" IS 'D | —';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."recipe_ingredient_id" IS 'D | —';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."retention_decision_id" IS 'D | Never null';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."concentration_share" IS 'D | w_k ÷ Y_k per batch';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."leaf_grams_through" IS 'D | —';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."amount_before" IS 'D | Canonical unit';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."factor_applied" IS 'D | Decision factor, or 1 for no_adjustment';
COMMENT ON COLUMN nutrition_research.contribution_retention_step."amount_after" IS 'D | —';
CREATE TABLE nutrition_research.calculation_artifact (
 "calculation_artifact_id" uuid NOT NULL PRIMARY KEY,
 "comparison_id" uuid NOT NULL,
 "manifest_id" uuid NOT NULL,
 "serialized_tree" jsonb NOT NULL,
 "artifact_sha256" text NOT NULL CHECK ("artifact_sha256" ~ '^[0-9a-f]{64}$'),
 "executable_sha256" text NOT NULL CHECK ("executable_sha256" ~ '^[0-9a-f]{64}$'),
 "produced_at" timestamptz NOT NULL
);
COMMENT ON TABLE nutrition_research.calculation_artifact IS 'E34 CalculationArtifact | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.calculation_artifact."calculation_artifact_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.calculation_artifact."comparison_id" IS 'D | —';
COMMENT ON COLUMN nutrition_research.calculation_artifact."manifest_id" IS 'D | —';
COMMENT ON COLUMN nutrition_research.calculation_artifact."serialized_tree" IS 'D | —';
COMMENT ON COLUMN nutrition_research.calculation_artifact."artifact_sha256" IS 'D | Domain: artifact';
COMMENT ON COLUMN nutrition_research.calculation_artifact."executable_sha256" IS 'D | Engine that produced it';
COMMENT ON COLUMN nutrition_research.calculation_artifact."produced_at" IS 'D | —';
CREATE TABLE nutrition_research.translation (
 "translation_id" uuid NOT NULL PRIMARY KEY,
 "entity_name" text NOT NULL,
 "entity_id" uuid NOT NULL,
 "field_key" text NOT NULL,
 "source_language" text NOT NULL,
 "target_language" text NOT NULL,
 "source_string" text NOT NULL,
 "source_string_sha256" text NOT NULL CHECK ("source_string_sha256" ~ '^[0-9a-f]{64}$'),
 "translated_string" text NOT NULL,
 "translator_type" nutrition_research.translator_type NOT NULL,
 "translator_id" text NOT NULL,
 "tool_model_version" text,
 "translated_at" timestamptz NOT NULL,
 "status" nutrition_research.translation_status NOT NULL,
 "reviewer_id" text,
 "reviewed_at" timestamptz,
 "supersedes_nullable" uuid,
 "safety_relevant" boolean NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (source_language<>target_language),
 CHECK ((translator_type='automated' AND nullif(btrim(tool_model_version),'') IS NOT NULL) OR (translator_type='person' AND tool_model_version IS NULL)),
 CHECK ((reviewer_id IS NULL)=(reviewed_at IS NULL))
);
COMMENT ON TABLE nutrition_research.translation IS 'E35 Translation | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.translation."translation_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."entity_name" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."entity_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."field_key" IS 'S* | Text columns only';
COMMENT ON COLUMN nutrition_research.translation."source_language" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."target_language" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."source_string" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."source_string_sha256" IS 'D | Domain: string';
COMMENT ON COLUMN nutrition_research.translation."translated_string" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."translator_type" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."translator_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."tool_model_version" IS 'S* | Iff automated';
COMMENT ON COLUMN nutrition_research.translation."translated_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."status" IS 'D | stale when live source hash differs';
COMMENT ON COLUMN nutrition_research.translation."reviewer_id" IS 'S | —';
COMMENT ON COLUMN nutrition_research.translation."reviewed_at" IS 'S | —';
COMMENT ON COLUMN nutrition_research.translation."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."safety_relevant" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.translation."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.intervention (
 "intervention_id" uuid NOT NULL PRIMARY KEY,
 "hypothesis_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "components" jsonb NOT NULL,
 "dose" text NOT NULL,
 "duration_days" integer NOT NULL,
 "adherence_definition" text NOT NULL,
 "co_interventions" jsonb,
 "authorization_ref" text NOT NULL,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$'),
 CHECK (duration_days>0)
);
COMMENT ON TABLE nutrition_research.intervention IS 'E36 Intervention | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.intervention."intervention_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intervention."hypothesis_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intervention."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intervention."components" IS 'S* | [{binding_id or recipe_version_id or food_source_version_id, grams, frequency}]';
COMMENT ON COLUMN nutrition_research.intervention."dose" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intervention."duration_days" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intervention."adherence_definition" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intervention."co_interventions" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intervention."authorization_ref" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.intervention."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.outcome (
 "endpoint_id" uuid NOT NULL PRIMARY KEY,
 "hypothesis_id" uuid NOT NULL,
 "definition" text NOT NULL,
 "unit" text NOT NULL,
 "denominator" integer NOT NULL,
 "timepoint" date NOT NULL,
 "procedure" text NOT NULL,
 "assessor" text NOT NULL,
 "missingness" text NOT NULL,
 "baseline_link" uuid,
 "value" numeric(14,6),
 CHECK (denominator>=0)
);
COMMENT ON TABLE nutrition_research.outcome IS 'E37 Outcome | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.outcome."endpoint_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."hypothesis_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."definition" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."unit" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."denominator" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."timepoint" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."procedure" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."assessor" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."missingness" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."baseline_link" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.outcome."value" IS 'S* | Null = unmeasured';
CREATE TABLE nutrition_research.evidence (
 "record_id" uuid NOT NULL PRIMARY KEY,
 "hypothesis_id" uuid NOT NULL,
 "supersedes_nullable" uuid,
 "date_logged" date NOT NULL,
 "evidence_family" nutrition_research.evidence_family NOT NULL,
 "claim" text NOT NULL,
 "source" text NOT NULL,
 "population" text NOT NULL,
 "design" text NOT NULL,
 "counterevidence" text,
 "limitations" text NOT NULL,
 "competing_explanations" text NOT NULL,
 "falsification_threshold" text NOT NULL,
 "disposition" nutrition_research.disposition NOT NULL,
 "next_test" text,
 "record_sha256" text NOT NULL CHECK ("record_sha256" ~ '^[0-9a-f]{64}$')
);
COMMENT ON TABLE nutrition_research.evidence IS 'E38 Evidence | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.evidence."record_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."hypothesis_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."supersedes_nullable" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."date_logged" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."evidence_family" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."claim" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."source" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."population" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."design" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."counterevidence" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."limitations" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."competing_explanations" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."falsification_threshold" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."disposition" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."next_test" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.evidence."record_sha256" IS 'D | —';
CREATE TABLE nutrition_research.amendment (
 "event_id" uuid NOT NULL PRIMARY KEY,
 "actor" text NOT NULL,
 "timestamp" timestamptz NOT NULL,
 "reason" text NOT NULL,
 "entity_name" text NOT NULL,
 "previous_record_id" uuid NOT NULL,
 "replacement_record_id" uuid NOT NULL
);
COMMENT ON TABLE nutrition_research.amendment IS 'E39 Amendment | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.amendment."event_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.amendment."actor" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.amendment."timestamp" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.amendment."reason" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.amendment."entity_name" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.amendment."previous_record_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.amendment."replacement_record_id" IS 'S* | —';
CREATE TABLE nutrition_research.validation_run (
 "run_id" uuid NOT NULL PRIMARY KEY,
 "spec_version" text NOT NULL,
 "schema_sha256" text NOT NULL CHECK ("schema_sha256" ~ '^[0-9a-f]{64}$'),
 "executable_sha256" text NOT NULL CHECK ("executable_sha256" ~ '^[0-9a-f]{64}$'),
 "tzdata_version" text NOT NULL,
 "run_at" timestamptz NOT NULL,
 "runner" text NOT NULL
);
COMMENT ON TABLE nutrition_research.validation_run IS 'E40 ValidationRun | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.validation_run."run_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_run."spec_version" IS 'S* | e.g. 0.3.3';
COMMENT ON COLUMN nutrition_research.validation_run."schema_sha256" IS 'S* | Domain: executable (schema DDL bytes)';
COMMENT ON COLUMN nutrition_research.validation_run."executable_sha256" IS 'S* | Engine';
COMMENT ON COLUMN nutrition_research.validation_run."tzdata_version" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_run."run_at" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_run."runner" IS 'S* | —';
CREATE TABLE nutrition_research.validation_result (
 "result_id" uuid NOT NULL PRIMARY KEY,
 "run_id" uuid NOT NULL,
 "fixture_id" text NOT NULL,
 "rule_ids" text[] NOT NULL,
 "outcome" nutrition_research.validation_outcome NOT NULL,
 "expected" jsonb NOT NULL,
 "observed" jsonb,
 "detail" text
);
COMMENT ON TABLE nutrition_research.validation_result IS 'E41 ValidationResult | v0.3.3 PROVISIONAL | D fields materialized by a future validated engine; live-derived fields in _read view';
COMMENT ON COLUMN nutrition_research.validation_result."result_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_result."run_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_result."fixture_id" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_result."rule_ids" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_result."outcome" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_result."expected" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_result."observed" IS 'S* | —';
COMMENT ON COLUMN nutrition_research.validation_result."detail" IS 'S* | —';
CREATE UNIQUE INDEX profile_u0 ON nutrition_research.profile ("pseudonymous_id");
ALTER TABLE nutrition_research.profile_timeline_version ADD CONSTRAINT profile_timeline_version_profile_id_fk FOREIGN KEY ("profile_id") REFERENCES nutrition_research.profile("profile_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.profile_timeline_version ADD CONSTRAINT profile_timeline_version_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.profile_timeline_version("timeline_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX profile_timeline_version_u0 ON nutrition_research.profile_timeline_version ("profile_id","record_sha256");
ALTER TABLE nutrition_research.profile_segment ADD CONSTRAINT profile_segment_timeline_version_id_fk FOREIGN KEY ("timeline_version_id") REFERENCES nutrition_research.profile_timeline_version("timeline_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.profile_segment ADD CONSTRAINT profile_segment_reference_set_version_id_fk FOREIGN KEY ("reference_set_version_id") REFERENCES nutrition_research.reference_set_version("reference_set_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX profile_segment_u0 ON nutrition_research.profile_segment ("timeline_version_id","effective_from");
ALTER TABLE nutrition_research.hypothesis ADD CONSTRAINT hypothesis_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.hypothesis("hypothesis_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.nutrient ADD CONSTRAINT nutrient_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.nutrient("nutrient_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX nutrient_u0 ON nutrition_research.nutrient ("name_en","nutrient_form","supersedes_nullable") NULLS NOT DISTINCT;
CREATE UNIQUE INDEX nutrient_u1 ON nutrition_research.nutrient ("usda_nutrient_number");
ALTER TABLE nutrition_research.conversion_mapping ADD CONSTRAINT conversion_mapping_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.conversion_mapping("mapping_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.conversion_mapping ADD CONSTRAINT conversion_mapping_from_nutrient_id_fk FOREIGN KEY ("from_nutrient_id") REFERENCES nutrition_research.nutrient("nutrient_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.conversion_mapping ADD CONSTRAINT conversion_mapping_to_nutrient_id_fk FOREIGN KEY ("to_nutrient_id") REFERENCES nutrition_research.nutrient("nutrient_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX conversion_mapping_u0 ON nutrition_research.conversion_mapping ("from_nutrient_id","to_nutrient_id","supersedes_nullable") NULLS NOT DISTINCT;
ALTER TABLE nutrition_research.food_source_version ADD CONSTRAINT food_source_version_food_source_id_fk FOREIGN KEY ("food_source_id") REFERENCES nutrition_research.food_source("food_source_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.food_source_version ADD CONSTRAINT food_source_version_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.food_source_version("food_source_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.food_source_version ADD CONSTRAINT food_source_version_payload_sha256_fk FOREIGN KEY ("payload_sha256") REFERENCES nutrition_research.source_payload("payload_sha256") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX food_source_version_u0 ON nutrition_research.food_source_version ("food_source_id","payload_sha256");
ALTER TABLE nutrition_research.nutrient_source ADD CONSTRAINT nutrient_source_food_source_id_fk FOREIGN KEY ("food_source_id") REFERENCES nutrition_research.food_source("food_source_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.nutrient_source ADD CONSTRAINT nutrient_source_nutrient_id_fk FOREIGN KEY ("nutrient_id") REFERENCES nutrition_research.nutrient("nutrient_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX nutrient_source_u0 ON nutrition_research.nutrient_source ("food_source_id","nutrient_id");
ALTER TABLE nutrition_research.nutrient_source_version ADD CONSTRAINT nutrient_source_version_nutrient_source_id_fk FOREIGN KEY ("nutrient_source_id") REFERENCES nutrition_research.nutrient_source("nutrient_source_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.nutrient_source_version ADD CONSTRAINT nutrient_source_version_food_source_version_id_fk FOREIGN KEY ("food_source_version_id") REFERENCES nutrition_research.food_source_version("food_source_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.nutrient_source_version ADD CONSTRAINT nutrient_source_version_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.nutrient_source_version("nutrient_source_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX nutrient_source_version_u0 ON nutrition_research.nutrient_source_version ("nutrient_source_id","food_source_version_id");
ALTER TABLE nutrition_research.recipe ADD CONSTRAINT recipe_profile_id_fk FOREIGN KEY ("profile_id") REFERENCES nutrition_research.profile("profile_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.recipe_version ADD CONSTRAINT recipe_version_recipe_id_fk FOREIGN KEY ("recipe_id") REFERENCES nutrition_research.recipe("recipe_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.recipe_version ADD CONSTRAINT recipe_version_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.recipe_version("recipe_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX recipe_version_u0 ON nutrition_research.recipe_version ("recipe_id","record_sha256");
ALTER TABLE nutrition_research.recipe_ingredient ADD CONSTRAINT recipe_ingredient_recipe_version_id_fk FOREIGN KEY ("recipe_version_id") REFERENCES nutrition_research.recipe_version("recipe_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.recipe_ingredient ADD CONSTRAINT recipe_ingredient_food_source_version_id_fk FOREIGN KEY ("food_source_version_id") REFERENCES nutrition_research.food_source_version("food_source_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.recipe_ingredient ADD CONSTRAINT recipe_ingredient_nested_recipe_version_id_fk FOREIGN KEY ("nested_recipe_version_id") REFERENCES nutrition_research.recipe_version("recipe_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX recipe_ingredient_u0 ON nutrition_research.recipe_ingredient ("recipe_version_id","ordinal");
ALTER TABLE nutrition_research.retention_decision ADD CONSTRAINT retention_decision_recipe_ingredient_id_fk FOREIGN KEY ("recipe_ingredient_id") REFERENCES nutrition_research.recipe_ingredient("recipe_ingredient_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.retention_decision ADD CONSTRAINT retention_decision_nutrient_id_fk FOREIGN KEY ("nutrient_id") REFERENCES nutrition_research.nutrient("nutrient_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX retention_decision_u0 ON nutrition_research.retention_decision ("recipe_ingredient_id","nutrient_id");
ALTER TABLE nutrition_research.intake ADD CONSTRAINT intake_profile_id_fk FOREIGN KEY ("profile_id") REFERENCES nutrition_research.profile("profile_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.intake_version ADD CONSTRAINT intake_version_intake_id_fk FOREIGN KEY ("intake_id") REFERENCES nutrition_research.intake("intake_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.intake_version ADD CONSTRAINT intake_version_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.intake_version("intake_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.intake_version ADD CONSTRAINT intake_version_entered_food_source_version_id_fk FOREIGN KEY ("entered_food_source_version_id") REFERENCES nutrition_research.food_source_version("food_source_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.intake_version ADD CONSTRAINT intake_version_entered_recipe_version_id_fk FOREIGN KEY ("entered_recipe_version_id") REFERENCES nutrition_research.recipe_version("recipe_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX intake_version_u0 ON nutrition_research.intake_version ("intake_id","record_sha256");
ALTER TABLE nutrition_research.intake_binding ADD CONSTRAINT intake_binding_intake_version_id_fk FOREIGN KEY ("intake_version_id") REFERENCES nutrition_research.intake_version("intake_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.intake_binding ADD CONSTRAINT intake_binding_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.intake_binding("binding_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.intake_binding ADD CONSTRAINT intake_binding_food_source_version_id_fk FOREIGN KEY ("food_source_version_id") REFERENCES nutrition_research.food_source_version("food_source_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.intake_binding ADD CONSTRAINT intake_binding_recipe_version_id_fk FOREIGN KEY ("recipe_version_id") REFERENCES nutrition_research.recipe_version("recipe_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX intake_binding_u0 ON nutrition_research.intake_binding ("intake_version_id","record_sha256");
ALTER TABLE nutrition_research.calculation_rule_version ADD CONSTRAINT calculation_rule_version_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.calculation_rule_version("rule_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX calculation_rule_version_u0 ON nutrition_research.calculation_rule_version ("rule_family","version_label");
ALTER TABLE nutrition_research.day_assessment ADD CONSTRAINT day_assessment_profile_id_fk FOREIGN KEY ("profile_id") REFERENCES nutrition_research.profile("profile_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.day_assessment ADD CONSTRAINT day_assessment_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.day_assessment("day_assessment_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.observation_window ADD CONSTRAINT observation_window_profile_id_fk FOREIGN KEY ("profile_id") REFERENCES nutrition_research.profile("profile_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.observation_window ADD CONSTRAINT observation_window_day_assignment_rule_version_id_fk FOREIGN KEY ("day_assignment_rule_version_id") REFERENCES nutrition_research.calculation_rule_version("rule_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.window_snapshot ADD CONSTRAINT window_snapshot_window_id_fk FOREIGN KEY ("window_id") REFERENCES nutrition_research.observation_window("window_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.window_snapshot ADD CONSTRAINT window_snapshot_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.window_snapshot("snapshot_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.window_snapshot ADD CONSTRAINT window_snapshot_manifest_id_fk FOREIGN KEY ("manifest_id") REFERENCES nutrition_research.version_manifest("manifest_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX window_snapshot_u0 ON nutrition_research.window_snapshot ("window_id","record_sha256");
ALTER TABLE nutrition_research.window_snapshot_member ADD CONSTRAINT window_snapshot_member_snapshot_id_fk FOREIGN KEY ("snapshot_id") REFERENCES nutrition_research.window_snapshot("snapshot_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.window_snapshot_member ADD CONSTRAINT window_snapshot_member_intake_version_id_fk FOREIGN KEY ("intake_version_id") REFERENCES nutrition_research.intake_version("intake_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.window_snapshot_member ADD CONSTRAINT window_snapshot_member_binding_id_fk FOREIGN KEY ("binding_id") REFERENCES nutrition_research.intake_binding("binding_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.window_snapshot_member ADD CONSTRAINT window_snapshot_member_profile_segment_id_fk FOREIGN KEY ("profile_segment_id") REFERENCES nutrition_research.profile_segment("segment_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX window_snapshot_member_u0 ON nutrition_research.window_snapshot_member ("snapshot_id","intake_version_id");
ALTER TABLE nutrition_research.window_snapshot_day ADD CONSTRAINT window_snapshot_day_snapshot_id_fk FOREIGN KEY ("snapshot_id") REFERENCES nutrition_research.window_snapshot("snapshot_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.window_snapshot_day ADD CONSTRAINT window_snapshot_day_day_assessment_id_fk FOREIGN KEY ("day_assessment_id") REFERENCES nutrition_research.day_assessment("day_assessment_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX window_snapshot_day_u0 ON nutrition_research.window_snapshot_day ("snapshot_id","local_date");
ALTER TABLE nutrition_research.version_manifest ADD CONSTRAINT version_manifest_profile_timeline_version_id_fk FOREIGN KEY ("profile_timeline_version_id") REFERENCES nutrition_research.profile_timeline_version("timeline_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.version_manifest ADD CONSTRAINT version_manifest_reference_set_version_id_fk FOREIGN KEY ("reference_set_version_id") REFERENCES nutrition_research.reference_set_version("reference_set_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.version_manifest ADD CONSTRAINT version_manifest_assessment_method_approval_id_fk FOREIGN KEY ("assessment_method_approval_id") REFERENCES nutrition_research.assessment_method_approval("approval_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.version_manifest ADD CONSTRAINT version_manifest_stratified_rule_version_id_fk FOREIGN KEY ("stratified_rule_version_id") REFERENCES nutrition_research.calculation_rule_version("rule_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX version_manifest_u0 ON nutrition_research.version_manifest ("record_sha256");
ALTER TABLE nutrition_research.reference_set_version ADD CONSTRAINT reference_set_version_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.reference_set_version("reference_set_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX reference_set_version_u0 ON nutrition_research.reference_set_version ("record_sha256");
CREATE UNIQUE INDEX reference_set_version_u1 ON nutrition_research.reference_set_version ("reference_set_id","publication_version");
ALTER TABLE nutrition_research.reference ADD CONSTRAINT reference_reference_set_version_id_fk FOREIGN KEY ("reference_set_version_id") REFERENCES nutrition_research.reference_set_version("reference_set_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.reference ADD CONSTRAINT reference_nutrient_id_fk FOREIGN KEY ("nutrient_id") REFERENCES nutrition_research.nutrient("nutrient_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.reference ADD CONSTRAINT reference_clinical_profile_id_fk FOREIGN KEY ("clinical_profile_id") REFERENCES nutrition_research.profile("profile_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX reference_u0 ON nutrition_research.reference ("clinical_profile_id","nutrient_id","reference_type","effective_from") WHERE reference_type='clinical_target';
CREATE UNIQUE INDEX reference_u1 ON nutrition_research.reference ("reference_set_version_id","nutrient_id","reference_type","life_stage","reference_sex_category","age_min","pregnancy_applicability","lactation_applicability") WHERE reference_type<>'clinical_target';
CREATE UNIQUE INDEX assessment_method_u0 ON nutrition_research.assessment_method ("name");
ALTER TABLE nutrition_research.assessment_method_version ADD CONSTRAINT assessment_method_version_assessment_method_id_fk FOREIGN KEY ("assessment_method_id") REFERENCES nutrition_research.assessment_method("assessment_method_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.assessment_method_version ADD CONSTRAINT assessment_method_version_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.assessment_method_version("method_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX assessment_method_version_u0 ON nutrition_research.assessment_method_version ("assessment_method_id","version_label");
ALTER TABLE nutrition_research.assessment_method_approval ADD CONSTRAINT assessment_method_approval_method_version_id_fk FOREIGN KEY ("method_version_id") REFERENCES nutrition_research.assessment_method_version("method_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.assessment_method_approval ADD CONSTRAINT assessment_method_approval_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.assessment_method_approval("approval_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison ADD CONSTRAINT comparison_snapshot_id_fk FOREIGN KEY ("snapshot_id") REFERENCES nutrition_research.window_snapshot("snapshot_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison ADD CONSTRAINT comparison_nutrient_id_fk FOREIGN KEY ("nutrient_id") REFERENCES nutrition_research.nutrient("nutrient_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison ADD CONSTRAINT comparison_selected_profile_segment_id_fk FOREIGN KEY ("selected_profile_segment_id") REFERENCES nutrition_research.profile_segment("segment_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison ADD CONSTRAINT comparison_reference_id_fk FOREIGN KEY ("reference_id") REFERENCES nutrition_research.reference("reference_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison ADD CONSTRAINT comparison_calculation_artifact_id_fk FOREIGN KEY ("calculation_artifact_id") REFERENCES nutrition_research.calculation_artifact("calculation_artifact_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX comparison_u0 ON nutrition_research.comparison ("snapshot_id","nutrient_id","aggregation_basis","reference_id") NULLS NOT DISTINCT;
ALTER TABLE nutrition_research.comparison_contribution ADD CONSTRAINT comparison_contribution_comparison_id_fk FOREIGN KEY ("comparison_id") REFERENCES nutrition_research.comparison("comparison_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison_contribution ADD CONSTRAINT comparison_contribution_member_id_fk FOREIGN KEY ("member_id") REFERENCES nutrition_research.window_snapshot_member("member_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison_contribution ADD CONSTRAINT comparison_contribution_binding_id_fk FOREIGN KEY ("binding_id") REFERENCES nutrition_research.intake_binding("binding_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison_contribution ADD CONSTRAINT comparison_contribution_food_source_version_id_fk FOREIGN KEY ("food_source_version_id") REFERENCES nutrition_research.food_source_version("food_source_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison_contribution ADD CONSTRAINT comparison_contribution_nutrient_source_version_id_fk FOREIGN KEY ("nutrient_source_version_id") REFERENCES nutrition_research.nutrient_source_version("nutrient_source_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison_contribution ADD CONSTRAINT comparison_contribution_conversion_mapping_id_fk FOREIGN KEY ("conversion_mapping_id") REFERENCES nutrition_research.conversion_mapping("mapping_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison_contribution ADD CONSTRAINT comparison_contribution_conversion_rule_version_id_fk FOREIGN KEY ("conversion_rule_version_id") REFERENCES nutrition_research.calculation_rule_version("rule_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.comparison_contribution ADD CONSTRAINT comparison_contribution_retention_rule_version_id_fk FOREIGN KEY ("retention_rule_version_id") REFERENCES nutrition_research.calculation_rule_version("rule_version_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX comparison_contribution_u0 ON nutrition_research.comparison_contribution ("comparison_id","member_id","ingredient_path");
ALTER TABLE nutrition_research.contribution_retention_step ADD CONSTRAINT contribution_retention_step_contribution_id_fk FOREIGN KEY ("contribution_id") REFERENCES nutrition_research.comparison_contribution("contribution_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.contribution_retention_step ADD CONSTRAINT contribution_retention_step_recipe_version_id_fk FOREIGN KEY ("recipe_version_id") REFERENCES nutrition_research.recipe_version("recipe_version_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.contribution_retention_step ADD CONSTRAINT contribution_retention_step_recipe_ingredient_id_fk FOREIGN KEY ("recipe_ingredient_id") REFERENCES nutrition_research.recipe_ingredient("recipe_ingredient_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.contribution_retention_step ADD CONSTRAINT contribution_retention_step_retention_decision_id_fk FOREIGN KEY ("retention_decision_id") REFERENCES nutrition_research.retention_decision("retention_decision_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX contribution_retention_step_u0 ON nutrition_research.contribution_retention_step ("contribution_id","step_ordinal");
ALTER TABLE nutrition_research.calculation_artifact ADD CONSTRAINT calculation_artifact_comparison_id_fk FOREIGN KEY ("comparison_id") REFERENCES nutrition_research.comparison("comparison_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.calculation_artifact ADD CONSTRAINT calculation_artifact_manifest_id_fk FOREIGN KEY ("manifest_id") REFERENCES nutrition_research.version_manifest("manifest_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX calculation_artifact_u0 ON nutrition_research.calculation_artifact ("artifact_sha256");
CREATE UNIQUE INDEX calculation_artifact_u1 ON nutrition_research.calculation_artifact ("comparison_id");
ALTER TABLE nutrition_research.translation ADD CONSTRAINT translation_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.translation("translation_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX translation_u0 ON nutrition_research.translation ("entity_name","entity_id","field_key","target_language","source_string_sha256","translated_at");
ALTER TABLE nutrition_research.intervention ADD CONSTRAINT intervention_hypothesis_id_fk FOREIGN KEY ("hypothesis_id") REFERENCES nutrition_research.hypothesis("hypothesis_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.intervention ADD CONSTRAINT intervention_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.intervention("intervention_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.outcome ADD CONSTRAINT outcome_hypothesis_id_fk FOREIGN KEY ("hypothesis_id") REFERENCES nutrition_research.hypothesis("hypothesis_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.outcome ADD CONSTRAINT outcome_baseline_link_fk FOREIGN KEY ("baseline_link") REFERENCES nutrition_research.outcome("endpoint_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.evidence ADD CONSTRAINT evidence_hypothesis_id_fk FOREIGN KEY ("hypothesis_id") REFERENCES nutrition_research.hypothesis("hypothesis_id") DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE nutrition_research.evidence ADD CONSTRAINT evidence_supersedes_nullable_fk FOREIGN KEY ("supersedes_nullable") REFERENCES nutrition_research.evidence("record_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX amendment_u0 ON nutrition_research.amendment ("replacement_record_id");
ALTER TABLE nutrition_research.validation_result ADD CONSTRAINT validation_result_run_id_fk FOREIGN KEY ("run_id") REFERENCES nutrition_research.validation_run("run_id") DEFERRABLE INITIALLY DEFERRED;
CREATE UNIQUE INDEX validation_result_u0 ON nutrition_research.validation_result ("run_id","fixture_id");
CREATE UNIQUE INDEX profile_timeline_version_one_successor ON nutrition_research.profile_timeline_version(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX profile_timeline_version_one_root ON nutrition_research.profile_timeline_version(profile_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX hypothesis_one_successor ON nutrition_research.hypothesis(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX nutrient_one_successor ON nutrition_research.nutrient(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX conversion_mapping_one_successor ON nutrition_research.conversion_mapping(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX food_source_version_one_successor ON nutrition_research.food_source_version(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX food_source_version_one_root ON nutrition_research.food_source_version(food_source_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX nutrient_source_version_one_successor ON nutrition_research.nutrient_source_version(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX nutrient_source_version_one_root ON nutrition_research.nutrient_source_version(nutrient_source_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX recipe_version_one_successor ON nutrition_research.recipe_version(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX recipe_version_one_root ON nutrition_research.recipe_version(recipe_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX intake_version_one_successor ON nutrition_research.intake_version(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX intake_version_one_root ON nutrition_research.intake_version(intake_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX intake_binding_one_successor ON nutrition_research.intake_binding(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX intake_binding_one_root ON nutrition_research.intake_binding(intake_version_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX calculation_rule_version_one_successor ON nutrition_research.calculation_rule_version(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX calculation_rule_version_one_root ON nutrition_research.calculation_rule_version(rule_family) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX day_assessment_one_successor ON nutrition_research.day_assessment(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX day_assessment_one_root ON nutrition_research.day_assessment(profile_id,local_date,logging_timezone) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX window_snapshot_one_successor ON nutrition_research.window_snapshot(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX window_snapshot_one_root ON nutrition_research.window_snapshot(window_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX reference_set_version_one_successor ON nutrition_research.reference_set_version(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX reference_set_version_one_root ON nutrition_research.reference_set_version(reference_set_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX assessment_method_version_one_successor ON nutrition_research.assessment_method_version(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX assessment_method_version_one_root ON nutrition_research.assessment_method_version(assessment_method_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX assessment_method_approval_one_successor ON nutrition_research.assessment_method_approval(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX assessment_method_approval_one_root ON nutrition_research.assessment_method_approval(method_version_id) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX translation_one_successor ON nutrition_research.translation(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX translation_one_root ON nutrition_research.translation(entity_name,entity_id,field_key,target_language) WHERE supersedes_nullable IS NULL;
CREATE UNIQUE INDEX intervention_one_successor ON nutrition_research.intervention(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
CREATE UNIQUE INDEX evidence_one_successor ON nutrition_research.evidence(supersedes_nullable) WHERE supersedes_nullable IS NOT NULL;
-- Fail-closed calculation gate. Structural installation does not certify a calculation engine.
CREATE FUNCTION nutrition_research.require_calculation_engine() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM nutrition_research.implementation_release WHERE calculation_engine_enabled) THEN
  RAISE EXCEPTION 'calculation_engine_not_validated: snapshot/comparison publication disabled' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER engine_gate BEFORE INSERT ON nutrition_research.version_manifest FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_calculation_engine();
CREATE TRIGGER engine_gate BEFORE INSERT ON nutrition_research.window_snapshot FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_calculation_engine();
CREATE TRIGGER engine_gate BEFORE INSERT ON nutrition_research.comparison FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_calculation_engine();
CREATE TRIGGER engine_gate BEFORE INSERT ON nutrition_research.comparison_contribution FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_calculation_engine();
CREATE TRIGGER engine_gate BEFORE INSERT ON nutrition_research.contribution_retention_step FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_calculation_engine();
CREATE TRIGGER engine_gate BEFORE INSERT ON nutrition_research.calculation_artifact FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_calculation_engine();

CREATE FUNCTION nutrition_research.refuse_mutation() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='UPDATE' AND TG_TABLE_NAME='translation' THEN
  IF (to_jsonb(NEW)-ARRAY['reviewer_id','reviewed_at'])=(to_jsonb(OLD)-ARRAY['reviewer_id','reviewed_at']) THEN RETURN NEW; END IF;
 END IF;
 RAISE EXCEPTION 'immutable_record: % requires a successor and amendment',TG_TABLE_NAME USING ERRCODE='23514';
END $$;

CREATE FUNCTION nutrition_research.check_successor() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE cur jsonb:=to_jsonb(NEW); pred jsonb; pk text:=TG_ARGV[0]; chain text[]:=CASE WHEN TG_NARGS>1 AND TG_ARGV[1]<>'' THEN string_to_array(TG_ARGV[1],',') ELSE ARRAY[]::text[] END; k text;
BEGIN
 IF cur->>'supersedes_nullable' IS NULL THEN RETURN NEW; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(TG_TABLE_SCHEMA||'.'||TG_TABLE_NAME||':'||(cur->>'supersedes_nullable'),0));
 IF cur->>pk=cur->>'supersedes_nullable' THEN RAISE EXCEPTION 'version_cycle' USING ERRCODE='23514'; END IF;
 EXECUTE format('SELECT to_jsonb(p) FROM %I.%I p WHERE %I=$1',TG_TABLE_SCHEMA,TG_TABLE_NAME,pk) INTO pred USING (cur->>'supersedes_nullable')::uuid;
 IF pred IS NULL THEN RAISE EXCEPTION 'predecessor_missing' USING ERRCODE='23503'; END IF;
 FOREACH k IN ARRAY chain LOOP
  IF cur->k IS DISTINCT FROM pred->k THEN RAISE EXCEPTION 'cross_entity_supersedes: %',k USING ERRCODE='23514'; END IF;
 END LOOP;
 IF cur ? 'record_sha256' AND cur->>'record_sha256'=pred->>'record_sha256' THEN RAISE EXCEPTION 'identical_predecessor_hash' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;

-- Supplemental transaction provenance; not a canonical entity or participant record.
CREATE TABLE nutrition_research.amendment_transaction (
 event_id uuid PRIMARY KEY REFERENCES nutrition_research.amendment(event_id) DEFERRABLE INITIALLY DEFERRED,
 transaction_id xid8 NOT NULL);
CREATE FUNCTION nutrition_research.record_amendment_transaction() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 INSERT INTO nutrition_research.amendment_transaction VALUES (NEW.event_id,pg_current_xact_id());
 RETURN NEW;
END $$;
CREATE TRIGGER amendment_transaction_record AFTER INSERT ON nutrition_research.amendment FOR EACH ROW EXECUTE FUNCTION nutrition_research.record_amendment_transaction();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.amendment_transaction FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();

CREATE FUNCTION nutrition_research.require_amendment() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE cur jsonb:=to_jsonb(NEW);
BEGIN
 IF cur->>'supersedes_nullable' IS NOT NULL AND NOT EXISTS(
  SELECT 1 FROM nutrition_research.amendment a JOIN nutrition_research.amendment_transaction tx ON tx.event_id=a.event_id
  WHERE a.entity_name=TG_ARGV[1] AND a.previous_record_id=(cur->>'supersedes_nullable')::uuid
  AND a.replacement_record_id=(cur->>TG_ARGV[0])::uuid
  AND tx.transaction_id=pg_current_xact_id()
 ) THEN RAISE EXCEPTION 'amendment_required_in_same_transaction' USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $$;

CREATE FUNCTION nutrition_research.recipe_depth(rid uuid) RETURNS integer LANGUAGE sql STABLE AS $$
 WITH RECURSIVE walk(id,depth,path) AS (
 SELECT rid,1,ARRAY[rid] UNION ALL
 SELECT i.nested_recipe_version_id,w.depth+1,w.path||i.nested_recipe_version_id
 FROM walk w JOIN nutrition_research.recipe_ingredient i ON i.recipe_version_id=w.id
 WHERE i.nested_recipe_version_id IS NOT NULL AND NOT i.nested_recipe_version_id=ANY(w.path) AND w.depth<10
 ) SELECT max(depth) FROM walk
$$;
CREATE FUNCTION nutrition_research.recipe_is_sealed(rid uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 WITH RECURSIVE reachable(id,path) AS (
 SELECT b.recipe_version_id,ARRAY[b.recipe_version_id] FROM nutrition_research.intake_binding b WHERE b.recipe_version_id IS NOT NULL
 UNION ALL SELECT i.nested_recipe_version_id,r.path||i.nested_recipe_version_id FROM reachable r
 JOIN nutrition_research.recipe_ingredient i ON i.recipe_version_id=r.id
 WHERE i.nested_recipe_version_id IS NOT NULL AND NOT i.nested_recipe_version_id=ANY(r.path)
 ) SELECT EXISTS(SELECT 1 FROM reachable WHERE id=rid)
 OR EXISTS(SELECT 1 FROM nutrition_research.version_manifest m WHERE rid=ANY(m.recipe_version_ids))
$$;
CREATE FUNCTION nutrition_research.food_is_sealed(fid uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT EXISTS(SELECT 1 FROM nutrition_research.intake_binding b WHERE b.food_source_version_id=fid)
 OR EXISTS(SELECT 1 FROM nutrition_research.recipe_ingredient i WHERE i.food_source_version_id=fid AND nutrition_research.recipe_is_sealed(i.recipe_version_id))
 OR EXISTS(SELECT 1 FROM nutrition_research.version_manifest m WHERE fid=ANY(m.food_source_version_ids))
$$;
CREATE FUNCTION nutrition_research.check_ingredient() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE reaches boolean;
BEGIN
 -- Serialize graph writes, avoiding concurrent cycle/depth and seal races.
 PERFORM pg_advisory_xact_lock(hashtextextended('nutrition_research:recipe_graph',0));
 IF nutrition_research.recipe_is_sealed(NEW.recipe_version_id) THEN RAISE EXCEPTION 'sealed_recipe' USING ERRCODE='23514'; END IF;
 IF NEW.nested_recipe_version_id IS NOT NULL THEN
  WITH RECURSIVE walk(id,path) AS (SELECT NEW.nested_recipe_version_id,ARRAY[NEW.nested_recipe_version_id]
   UNION ALL SELECT i.nested_recipe_version_id,w.path||i.nested_recipe_version_id FROM walk w JOIN nutrition_research.recipe_ingredient i ON i.recipe_version_id=w.id
   WHERE i.nested_recipe_version_id IS NOT NULL AND NOT i.nested_recipe_version_id=ANY(w.path))
  SELECT EXISTS(SELECT 1 FROM walk WHERE id=NEW.recipe_version_id) INTO reaches;
  IF reaches THEN RAISE EXCEPTION 'recipe_cycle' USING ERRCODE='23514'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE FUNCTION nutrition_research.check_recipe_depth() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM nutrition_research.recipe_version r WHERE nutrition_research.recipe_depth(r.recipe_version_id)>8) THEN RAISE EXCEPTION 'recipe_depth_exceeded' USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $$;
CREATE TRIGGER ingredient_guard BEFORE INSERT ON nutrition_research.recipe_ingredient FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_ingredient();
CREATE TRIGGER ingredient_depth AFTER INSERT ON nutrition_research.recipe_ingredient FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_recipe_depth();
CREATE FUNCTION nutrition_research.check_retention() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE rid uuid;
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended('nutrition_research:recipe_graph',0));
 SELECT recipe_version_id INTO rid FROM nutrition_research.recipe_ingredient WHERE recipe_ingredient_id=NEW.recipe_ingredient_id;
 IF nutrition_research.recipe_is_sealed(rid) THEN RAISE EXCEPTION 'sealed_recipe' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER retention_guard BEFORE INSERT ON nutrition_research.retention_decision FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_retention();
CREATE FUNCTION nutrition_research.check_nutrient_child() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE fid uuid; source_food uuid; target_food uuid;
BEGIN
 fid:=NEW.food_source_version_id;
 PERFORM pg_advisory_xact_lock(hashtextextended('nutrition_research:recipe_graph',0));
 PERFORM pg_advisory_xact_lock(hashtextextended('nutrition_research:food:'||fid::text,0));
 IF nutrition_research.food_is_sealed(fid) THEN RAISE EXCEPTION 'sealed_food_source' USING ERRCODE='23514'; END IF;
 SELECT food_source_id INTO source_food FROM nutrition_research.food_source_version WHERE food_source_version_id=fid;
 SELECT food_source_id INTO target_food FROM nutrition_research.nutrient_source WHERE nutrient_source_id=NEW.nutrient_source_id;
 IF source_food IS DISTINCT FROM target_food THEN RAISE EXCEPTION 'nutrient_source_food_mismatch' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER nutrient_child_guard BEFORE INSERT ON nutrition_research.nutrient_source_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_nutrient_child();

CREATE FUNCTION nutrition_research.check_segment() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended('nutrition_research:timeline:'||NEW.timeline_version_id::text,0));
 IF EXISTS(SELECT 1 FROM nutrition_research.version_manifest m WHERE m.profile_timeline_version_id=NEW.timeline_version_id) THEN RAISE EXCEPTION 'sealed_timeline' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM nutrition_research.profile_segment p WHERE p.timeline_version_id=NEW.timeline_version_id AND daterange(p.effective_from,p.effective_to,'[)') && daterange(NEW.effective_from,NEW.effective_to,'[)')) THEN RAISE EXCEPTION 'segment_overlap' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER segment_guard BEFORE INSERT ON nutrition_research.profile_segment FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_segment();
CREATE UNIQUE INDEX one_open_segment ON nutrition_research.profile_segment(timeline_version_id) WHERE effective_to IS NULL;
CREATE FUNCTION nutrition_research.check_reference() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE clinical boolean;
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended('nutrition_research:reference:'||NEW.reference_set_version_id::text,0));
 SELECT is_clinical_set INTO clinical FROM nutrition_research.reference_set_version WHERE reference_set_version_id=NEW.reference_set_version_id;
 IF clinical IS DISTINCT FROM (NEW.reference_type='clinical_target') THEN RAISE EXCEPTION 'clinical_set_mismatch' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM nutrition_research.version_manifest WHERE reference_set_version_id=NEW.reference_set_version_id) THEN RAISE EXCEPTION 'sealed_reference_set' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER reference_guard BEFORE INSERT ON nutrition_research.reference FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_reference();
CREATE FUNCTION nutrition_research.check_mapping() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE from_system text; to_system text;
BEGIN
 SELECT equivalence_system INTO from_system FROM nutrition_research.nutrient WHERE nutrient_id=NEW.from_nutrient_id;
 SELECT equivalence_system INTO to_system FROM nutrition_research.nutrient WHERE nutrient_id=NEW.to_nutrient_id;
 IF from_system IS DISTINCT FROM to_system AND NOT NEW.is_bioactivity THEN RAISE EXCEPTION 'bioactivity_mapping_required' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER mapping_guard BEFORE INSERT ON nutrition_research.conversion_mapping FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_mapping();

CREATE FUNCTION nutrition_research.check_binding() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE target_yield numeric; grams numeric; multiplier numeric;
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended('nutrition_research:recipe_graph',0));
 IF NEW.food_source_version_id IS NOT NULL THEN PERFORM pg_advisory_xact_lock(hashtextextended('nutrition_research:food:'||NEW.food_source_version_id::text,0)); END IF;
 SELECT grams_consumed,batch_multiplier INTO grams,multiplier FROM nutrition_research.intake_version WHERE intake_version_id=NEW.intake_version_id;
 IF NEW.recipe_version_id IS NOT NULL THEN
  SELECT finished_edible_yield_g INTO target_yield FROM nutrition_research.recipe_version WHERE recipe_version_id=NEW.recipe_version_id;
  IF grams>target_yield*multiplier THEN RAISE EXCEPTION 'yield_exceeded' USING ERRCODE='23514'; END IF;
 END IF;
 IF NEW.supersedes_nullable IS NULL AND NEW.binding_reason<>'initial' THEN RAISE EXCEPTION 'initial_binding_reason_required' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER binding_guard BEFORE INSERT ON nutrition_research.intake_binding FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_binding();
CREATE FUNCTION nutrition_research.check_initial_binding() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM nutrition_research.intake_binding b WHERE b.intake_version_id=NEW.intake_version_id AND b.supersedes_nullable IS NULL) THEN RAISE EXCEPTION 'initial_binding_required' USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER initial_binding_required AFTER INSERT ON nutrition_research.intake_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_initial_binding();

-- Helpers are a reference implementation for accepted author decisions, not a validated clinical engine.
CREATE FUNCTION nutrition_research.resolved_age(age_at_anchor numeric,anchor date,member_date date) RETURNS numeric LANGUAGE sql IMMUTABLE STRICT AS $$ SELECT age_at_anchor+(member_date-anchor)::numeric/365.25 $$;
CREATE FUNCTION nutrition_research.applicability_result(status nutrition_research.tri_status,condition nutrition_research.applicability,basis nutrition_research.basis_source) RETURNS text LANGUAGE sql IMMUTABLE AS $$
 SELECT CASE WHEN condition='any' THEN 'satisfies'
 WHEN status IN ('unknown','declined') THEN 'unresolved_status'
 WHEN status='not_applicable' AND (basis IS NULL OR basis='self_report') THEN 'basis_insufficient'
 WHEN condition='required' AND status='yes' THEN 'satisfies'
 WHEN condition='excluded' AND (status='no' OR status='not_applicable' AND basis IN ('clinician','record')) THEN 'satisfies'
 ELSE 'fails' END
$$;

CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.profile FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.profile_timeline_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.profile_timeline_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('timeline_version_id','profile_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.profile_timeline_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('timeline_version_id','ProfileTimelineVersion');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.profile_segment FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.hypothesis FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.hypothesis FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('hypothesis_id','');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.hypothesis DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('hypothesis_id','Hypothesis');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.nutrient FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.nutrient FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('nutrient_id','');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.nutrient DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('nutrient_id','Nutrient');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.conversion_mapping FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.conversion_mapping FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('mapping_id','');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.conversion_mapping DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('mapping_id','ConversionMapping');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.food_source FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.food_source_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.food_source_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('food_source_version_id','food_source_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.food_source_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('food_source_version_id','FoodSourceVersion');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.source_payload FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.nutrient_source FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.nutrient_source_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.nutrient_source_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('nutrient_source_version_id','nutrient_source_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.nutrient_source_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('nutrient_source_version_id','NutrientSourceVersion');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.recipe FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.recipe_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.recipe_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('recipe_version_id','recipe_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.recipe_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('recipe_version_id','RecipeVersion');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.recipe_ingredient FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.retention_decision FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.intake FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.intake_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.intake_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('intake_version_id','intake_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.intake_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('intake_version_id','IntakeVersion');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.intake_binding FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.intake_binding FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('binding_id','intake_version_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.intake_binding DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('binding_id','IntakeBinding');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.calculation_rule_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.calculation_rule_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('rule_version_id','rule_family');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.calculation_rule_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('rule_version_id','CalculationRuleVersion');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.day_assessment FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.day_assessment FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('day_assessment_id','profile_id,local_date,logging_timezone');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.day_assessment DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('day_assessment_id','DayAssessment');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.observation_window FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.window_snapshot FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.window_snapshot FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('snapshot_id','window_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.window_snapshot DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('snapshot_id','WindowSnapshot');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.window_snapshot_member FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.window_snapshot_day FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.version_manifest FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.reference_set_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.reference_set_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('reference_set_version_id','reference_set_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.reference_set_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('reference_set_version_id','ReferenceSetVersion');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.reference FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.assessment_method FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.assessment_method_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.assessment_method_version FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('method_version_id','assessment_method_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.assessment_method_version DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('method_version_id','AssessmentMethodVersion');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.assessment_method_approval FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.assessment_method_approval FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('approval_id','method_version_id');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.assessment_method_approval DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('approval_id','AssessmentMethodApproval');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.comparison FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.comparison_contribution FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.contribution_retention_step FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.calculation_artifact FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.translation FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.translation FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('translation_id','entity_name,entity_id,field_key,target_language');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.translation DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('translation_id','Translation');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.intervention FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.intervention FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('intervention_id','');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.intervention DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('intervention_id','Intervention');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.outcome FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.evidence FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER successor_guard BEFORE INSERT ON nutrition_research.evidence FOR EACH ROW EXECUTE FUNCTION nutrition_research.check_successor('record_id','');
CREATE CONSTRAINT TRIGGER amendment_guard AFTER INSERT ON nutrition_research.evidence DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION nutrition_research.require_amendment('record_id','Evidence');
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.amendment FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.validation_run FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE TRIGGER immutable_record BEFORE UPDATE OR DELETE ON nutrition_research.validation_result FOR EACH ROW EXECUTE FUNCTION nutrition_research.refuse_mutation();
CREATE VIEW nutrition_research.profile_read AS SELECT t.* FROM nutrition_research.profile t;
INSERT INTO nutrition_research.entity_contract VALUES ('E01','Profile','profile','{"id": "E01", "name": "Profile", "fields": [{"name": "profile_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "Stable pseudonymous identity / Identidad seudónima"}, {"name": "pseudonymous_id", "type": "text", "nullable": false, "key": "U", "storage": "S*", "definition": "Governance-issued pseudonym; no PHI / Seudónimo sin datos identificables"}, {"name": "created_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}], "table": "profile", "pk": "profile_id"}'::jsonb);
CREATE VIEW nutrition_research.profile_timeline_version_read AS SELECT t.*, EXISTS(SELECT 1 FROM nutrition_research.profile_timeline_version n WHERE n.supersedes_nullable=t.timeline_version_id) AS is_superseded FROM nutrition_research.profile_timeline_version t;
INSERT INTO nutrition_research.entity_contract VALUES ('E02','ProfileTimelineVersion','profile_timeline_version','{"id": "E02", "name": "ProfileTimelineVersion", "fields": [{"name": "timeline_version_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "Immutable complete set of segments asserted at one instant / Conjunto completo e inmutable"}, {"name": "profile_id", "type": "uuid", "nullable": false, "key": "FK→Profile", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→ProfileTimelineVersion", "storage": "S*", "definition": "Same profile; one root; one successor / Misma cadena"}, {"name": "asserted_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "asserted_by", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "correction_reason", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "Required when supersedes set / Obligatorio si corrección"}, {"name": "is_superseded", "type": "bool", "nullable": false, "key": "—", "storage": "D", "definition": "Successor exists / Existe sucesora"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "U(profile_id,record_sha256)", "storage": "D", "definition": "Over this row and its ordered segments / Sobre fila y segmentos"}], "table": "profile_timeline_version", "pk": "timeline_version_id"}'::jsonb);
CREATE VIEW nutrition_research.profile_segment_read AS SELECT t.*, (t.pregnancy_status IN ('unknown','declined') OR t.lactation_status IN ('unknown','declined')) AS status_unresolved FROM nutrition_research.profile_segment t;
INSERT INTO nutrition_research.entity_contract VALUES ('E03','ProfileSegment','profile_segment','{"id": "E03", "name": "ProfileSegment", "fields": [{"name": "segment_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "timeline_version_id", "type": "uuid", "nullable": false, "key": "FK→E02; U(timeline_version_id,effective_from)", "storage": "S*", "definition": "—"}, {"name": "effective_from", "type": "date", "nullable": false, "key": "—", "storage": "S*", "definition": "Inclusive / Incluido"}, {"name": "effective_to", "type": "date", "nullable": true, "key": "—", "storage": "S*", "definition": "Exclusive; null = open; ≤ 1 open per version / Excluido; un abierto por versión"}, {"name": "age_reference", "type": "decimal(5,2)", "nullable": false, "key": "—", "storage": "S*", "definition": "Age in years at age_as_of / Edad en age_as_of"}, {"name": "age_as_of", "type": "date", "nullable": false, "key": "—", "storage": "S*", "definition": "Anchor date for age resolution (§5.2) / Fecha ancla"}, {"name": "reference_sex_category", "type": "enum:reference_sex_category", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "life_stage", "type": "enum:life_stage", "nullable": false, "key": "—", "storage": "S*", "definition": "Must agree with statuses (R13) / Debe concordar"}, {"name": "pregnancy_status", "type": "enum:tri_status", "nullable": false, "key": "—", "storage": "S*", "definition": "Never inferred / Nunca inferido"}, {"name": "lactation_status", "type": "enum:tri_status", "nullable": false, "key": "—", "storage": "S*", "definition": "Never inferred / Nunca inferido"}, {"name": "gestational_week", "type": "int", "nullable": true, "key": "—", "storage": "S*", "definition": "Only when pregnancy = yes"}, {"name": "postpartum_month", "type": "int", "nullable": true, "key": "—", "storage": "S*", "definition": "Only when lactation = yes"}, {"name": "status_basis", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "Required when either status = not_applicable / Obligatorio si not_applicable"}, {"name": "basis_source", "type": "enum:basis_source", "nullable": true, "key": "—", "storage": "S*", "definition": "Required with status_basis; governs §5.1 / Rige la tabla de aplicabilidad"}, {"name": "reference_set_version_id", "type": "uuid", "nullable": false, "key": "FK→E26", "storage": "S*", "definition": "—"}, {"name": "patient_goals", "type": "json", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "language", "type": "text (BCP 47)", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "status_unresolved", "type": "bool", "nullable": false, "key": "—", "storage": "D", "definition": "Either status ∈ {unknown, declined}"}], "table": "profile_segment", "pk": "segment_id"}'::jsonb);
CREATE VIEW nutrition_research.hypothesis_read AS SELECT t.* FROM nutrition_research.hypothesis t;
INSERT INTO nutrition_research.entity_contract VALUES ('E04','Hypothesis','hypothesis','{"id": "E04", "name": "Hypothesis", "fields": [{"name": "hypothesis_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "One MOHIM directional hypothesis / Hipótesis direccional"}, {"name": "statement", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "pathway_type", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "structural, relational, functional, agentic"}, {"name": "alternatives", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "boundaries", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "registered_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→Hypothesis", "storage": "S*", "definition": "—"}], "table": "hypothesis", "pk": "hypothesis_id"}'::jsonb);
CREATE VIEW nutrition_research.nutrient_read AS SELECT t.* FROM nutrition_research.nutrient t;
INSERT INTO nutrition_research.entity_contract VALUES ('E05','Nutrient','nutrient','{"id": "E05", "name": "Nutrient", "fields": [{"name": "nutrient_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "Immutable semantic identity; any change is a new row / Identidad inmutable"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→Nutrient", "storage": "S*", "definition": "Prior semantics / Semántica anterior"}, {"name": "usda_nutrient_number", "type": "text", "nullable": true, "key": "U", "storage": "S*", "definition": "—"}, {"name": "name_en", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "canonical_unit", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "Unit of all comparisons / Unidad canónica"}, {"name": "nutrient_form", "type": "text", "nullable": false, "key": "U(name_en,nutrient_form,supersedes_nullable)", "storage": "S*", "definition": "Mass or activity form / Forma"}, {"name": "equivalence_system", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "Named system for activity forms / Sistema de equivalencia"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "nutrient", "pk": "nutrient_id"}'::jsonb);
CREATE VIEW nutrition_research.conversion_mapping_read AS SELECT t.* FROM nutrition_research.conversion_mapping t;
INSERT INTO nutrition_research.entity_contract VALUES ('E06','ConversionMapping','conversion_mapping','{"id": "E06", "name": "ConversionMapping", "fields": [{"name": "mapping_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→ConversionMapping", "storage": "S*", "definition": "—"}, {"name": "from_nutrient_id", "type": "uuid", "nullable": false, "key": "FK→Nutrient; U(from_nutrient_id,to_nutrient_id,supersedes_nullable)", "storage": "S*", "definition": "Source form / Forma origen"}, {"name": "to_nutrient_id", "type": "uuid", "nullable": false, "key": "FK→Nutrient", "storage": "S*", "definition": "Target form / Forma destino"}, {"name": "factor", "type": "decimal(14,8)", "nullable": false, "key": "—", "storage": "S*", "definition": "Multiply from-amount (in from canonical_unit) to get to-amount / Factor"}, {"name": "applicability_conditions", "type": "json", "nullable": false, "key": "—", "storage": "S*", "definition": "Machine-checkable preconditions (e.g. source form, population); empty = unconditional / Precondiciones"}, {"name": "is_bioactivity", "type": "bool", "nullable": false, "key": "—", "storage": "S*", "definition": "True when the mapping is an equivalence, not a mass conversion; must be true to cross equivalence systems / Equivalencia, no masa"}, {"name": "source", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "license", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reviewed_by", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reviewed_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "conversion_mapping", "pk": "mapping_id"}'::jsonb);
CREATE VIEW nutrition_research.food_source_read AS SELECT t.* FROM nutrition_research.food_source t;
INSERT INTO nutrition_research.entity_contract VALUES ('E07','FoodSource','food_source','{"id": "E07", "name": "FoodSource", "fields": [{"name": "food_source_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "product_category", "type": "enum:product_category", "nullable": false, "key": "—", "storage": "S*", "definition": "Never mixed / Nunca mezclada"}, {"name": "created_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}], "table": "food_source", "pk": "food_source_id"}'::jsonb);
CREATE VIEW nutrition_research.food_source_version_read AS SELECT t.* FROM nutrition_research.food_source_version t;
INSERT INTO nutrition_research.entity_contract VALUES ('E08','FoodSourceVersion','food_source_version','{"id": "E08", "name": "FoodSourceVersion", "fields": [{"name": "food_source_version_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "food_source_id", "type": "uuid", "nullable": false, "key": "FK→E07", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E08", "storage": "S*", "definition": "—"}, {"name": "payload_sha256", "type": "sha256", "nullable": false, "key": "FK→E09; U(food_source_id,payload_sha256)", "storage": "S*", "definition": "Raw payload hash (domain: payload) / Hash de bytes crudos"}, {"name": "fdc_id", "type": "int", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "name_original", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "Verbatim / Textual"}, {"name": "data_type", "type": "enum:data_type", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "preparation_state", "type": "enum:preparation_state", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "preparation_detail", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "brand", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "species", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "concentration", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "basis_quantity", "type": "decimal(10,3)", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "basis_unit", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "g required for gram-dependent conversion / g obligatorio"}, {"name": "retrieved_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "Canonical record (domain: record) / Registro canónico"}], "table": "food_source_version", "pk": "food_source_version_id"}'::jsonb);
CREATE VIEW nutrition_research.source_payload_read AS SELECT t.* FROM nutrition_research.source_payload t;
INSERT INTO nutrition_research.entity_contract VALUES ('E09','SourcePayload','source_payload','{"id": "E09", "name": "SourcePayload", "fields": [{"name": "payload_sha256", "type": "sha256", "nullable": false, "key": "PK", "storage": "S*", "definition": "Content address of raw bytes / Dirección por contenido"}, {"name": "media_type", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "byte_length", "type": "int", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "storage_uri", "type": "url", "nullable": false, "key": "—", "storage": "S*", "definition": "Authoritative copy inside the governed boundary; retrievable / Copia autoritativa"}, {"name": "provenance_url", "type": "url", "nullable": true, "key": "—", "storage": "S*", "definition": "External origin; never used for retrieval / Solo procedencia"}, {"name": "retrieved_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}], "table": "source_payload", "pk": "payload_sha256"}'::jsonb);
CREATE VIEW nutrition_research.nutrient_source_read AS SELECT t.* FROM nutrition_research.nutrient_source t;
INSERT INTO nutrition_research.entity_contract VALUES ('E10','NutrientSource','nutrient_source','{"id": "E10", "name": "NutrientSource", "fields": [{"name": "nutrient_source_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "food_source_id", "type": "uuid", "nullable": false, "key": "FK→E07; U(food_source_id,nutrient_id)", "storage": "S*", "definition": "—"}, {"name": "nutrient_id", "type": "uuid", "nullable": false, "key": "FK→E05", "storage": "S*", "definition": "—"}], "table": "nutrient_source", "pk": "nutrient_source_id"}'::jsonb);
CREATE VIEW nutrition_research.nutrient_source_version_read AS SELECT t.* FROM nutrition_research.nutrient_source_version t;
INSERT INTO nutrition_research.entity_contract VALUES ('E11','NutrientSourceVersion','nutrient_source_version','{"id": "E11", "name": "NutrientSourceVersion", "fields": [{"name": "nutrient_source_version_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "nutrient_source_id", "type": "uuid", "nullable": false, "key": "FK→E10", "storage": "S*", "definition": "—"}, {"name": "food_source_version_id", "type": "uuid", "nullable": false, "key": "FK→E08; U(nutrient_source_id,food_source_version_id)", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E11", "storage": "S*", "definition": "—"}, {"name": "amount", "type": "decimal(14,6)", "nullable": true, "key": "—", "storage": "S*", "definition": "Null = not reported / Nulo = no informado"}, {"name": "unit", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "As reported / Informada"}, {"name": "nutrient_form", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "As reported; mapped via E06 or incompatible / Informada"}, {"name": "derivation", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "uncertainty", "type": "json", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "is_verified_zero", "type": "bool", "nullable": false, "key": "—", "storage": "S*", "definition": "True only when source explicitly reports 0 / Solo si la fuente informa 0"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "nutrient_source_version", "pk": "nutrient_source_version_id"}'::jsonb);
CREATE VIEW nutrition_research.recipe_read AS SELECT t.* FROM nutrition_research.recipe t;
INSERT INTO nutrition_research.entity_contract VALUES ('E12','Recipe','recipe','{"id": "E12", "name": "Recipe", "fields": [{"name": "recipe_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "profile_id", "type": "uuid", "nullable": true, "key": "FK→E01", "storage": "S*", "definition": "Null = shared / Nulo = compartida"}], "table": "recipe", "pk": "recipe_id"}'::jsonb);
CREATE VIEW nutrition_research.recipe_version_read AS SELECT t.*, nutrition_research.recipe_depth(t.recipe_version_id) AS nesting_depth, nutrition_research.recipe_is_sealed(t.recipe_version_id) AS sealed FROM nutrition_research.recipe_version t;
INSERT INTO nutrition_research.entity_contract VALUES ('E13','RecipeVersion','recipe_version','{"id": "E13", "name": "RecipeVersion", "fields": [{"name": "recipe_version_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "recipe_id", "type": "uuid", "nullable": false, "key": "FK→E12", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E13", "storage": "S*", "definition": "—"}, {"name": "name_original", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "finished_edible_yield_g", "type": "decimal(10,2)", "nullable": false, "key": "—", "storage": "S*", "definition": "Per batch; > 0 / Por lote"}, {"name": "yield_method", "type": "enum:estimation_method", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "nesting_depth", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "≤ 8"}, {"name": "sealed", "type": "bool", "nullable": false, "key": "—", "storage": "D", "definition": "Referenced by any binding, directly or transitively / Citada"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "U(recipe_id,record_sha256)", "storage": "D", "definition": "Over row, ingredients, decisions / Fila e hijos"}, {"name": "created_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}], "table": "recipe_version", "pk": "recipe_version_id"}'::jsonb);
CREATE VIEW nutrition_research.recipe_ingredient_read AS SELECT t.* FROM nutrition_research.recipe_ingredient t;
INSERT INTO nutrition_research.entity_contract VALUES ('E14','RecipeIngredient','recipe_ingredient','{"id": "E14", "name": "RecipeIngredient", "fields": [{"name": "recipe_ingredient_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "recipe_version_id", "type": "uuid", "nullable": false, "key": "FK→E13; U(recipe_version_id,ordinal)", "storage": "S*", "definition": "—"}, {"name": "ordinal", "type": "int", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "ingredient_kind", "type": "enum:ingredient_kind", "nullable": false, "key": "—", "storage": "S*", "definition": "XOR selector"}, {"name": "food_source_version_id", "type": "uuid", "nullable": true, "key": "FK→E08", "storage": "S*", "definition": "Iff food_source"}, {"name": "nested_recipe_version_id", "type": "uuid", "nullable": true, "key": "FK→E13", "storage": "S*", "definition": "Iff nested_recipe; acyclic"}, {"name": "input_grams", "type": "decimal(10,2)", "nullable": false, "key": "—", "storage": "S*", "definition": "Per batch, edible / Por lote"}, {"name": "input_state", "type": "enum:preparation_state", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}], "table": "recipe_ingredient", "pk": "recipe_ingredient_id"}'::jsonb);
CREATE VIEW nutrition_research.retention_decision_read AS SELECT t.* FROM nutrition_research.retention_decision t;
INSERT INTO nutrition_research.entity_contract VALUES ('E15','RetentionDecision','retention_decision','{"id": "E15", "name": "RetentionDecision", "fields": [{"name": "retention_decision_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "recipe_ingredient_id", "type": "uuid", "nullable": false, "key": "FK→E14; U(recipe_ingredient_id,nutrient_id)", "storage": "S*", "definition": "—"}, {"name": "nutrient_id", "type": "uuid", "nullable": false, "key": "FK→E05", "storage": "S*", "definition": "—"}, {"name": "decision_kind", "type": "enum:retention_decision_kind", "nullable": false, "key": "—", "storage": "S*", "definition": "factor: sourced measured/estimated retention, 0–1 inclusive (1.0000 = measured full retention); no_adjustment: documented decision to apply none / Factor (incluye 1.0000 medido) o sin ajuste"}, {"name": "factor", "type": "decimal(6,4)", "nullable": true, "key": "—", "storage": "S*", "definition": "Required iff factor; 0 ≤ f ≤ 1"}, {"name": "reason", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "Required iff no_adjustment"}, {"name": "source", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "license", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reuse_rights_verified_at", "type": "timestamptz", "nullable": true, "key": "—", "storage": "S*", "definition": "Null ⇒ unusable in production (R41)"}, {"name": "synthetic", "type": "bool", "nullable": false, "key": "—", "storage": "S*", "definition": "True ⇒ never usable in production (R42) / Nunca en producción"}, {"name": "assumption_note", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}], "table": "retention_decision", "pk": "retention_decision_id"}'::jsonb);
CREATE VIEW nutrition_research.intake_read AS SELECT t.* FROM nutrition_research.intake t;
INSERT INTO nutrition_research.entity_contract VALUES ('E16','Intake','intake','{"id": "E16", "name": "Intake", "fields": [{"name": "intake_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "profile_id", "type": "uuid", "nullable": false, "key": "FK→E01", "storage": "S*", "definition": "—"}, {"name": "created_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}], "table": "intake", "pk": "intake_id"}'::jsonb);
CREATE VIEW nutrition_research.intake_version_read AS SELECT t.* FROM nutrition_research.intake_version t;
INSERT INTO nutrition_research.entity_contract VALUES ('E17','IntakeVersion','intake_version','{"id": "E17", "name": "IntakeVersion", "fields": [{"name": "intake_version_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "intake_id", "type": "uuid", "nullable": false, "key": "FK→E16", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E17", "storage": "S*", "definition": "—"}, {"name": "observed_at_utc", "type": "timestamptz", "nullable": true, "key": "—", "storage": "D", "definition": "Null until resolved/corrected"}, {"name": "original_local_datetime", "type": "timestamp_local", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "original_utc_offset", "type": "interval", "nullable": true, "key": "—", "storage": "S*", "definition": "Required on an ambiguous hour / Obligatorio en hora ambigua"}, {"name": "original_timezone", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "IANA"}, {"name": "time_resolution_status", "type": "enum:time_resolution_status", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "entered_food_source_version_id", "type": "uuid", "nullable": true, "key": "FK→E08", "storage": "S*", "definition": "As matched at entry; calculation uses E18 / Al ingresar"}, {"name": "entered_recipe_version_id", "type": "uuid", "nullable": true, "key": "FK→E13", "storage": "S*", "definition": "XOR with food"}, {"name": "grams_consumed", "type": "decimal(10,2)", "nullable": false, "key": "—", "storage": "S*", "definition": "Edible grams / Gramos comestibles"}, {"name": "batch_multiplier", "type": "decimal(6,3)", "nullable": false, "key": "—", "storage": "S*", "definition": "Batches prepared; default 1; stock-fraction check only (R39) / Solo existencias"}, {"name": "estimation_method", "type": "enum:estimation_method", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "product_category", "type": "enum:product_category", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "completeness", "type": "enum:completeness", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "correction_reason", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "Required when supersedes set"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "U(intake_id,record_sha256)", "storage": "D", "definition": "—"}], "table": "intake_version", "pk": "intake_version_id"}'::jsonb);
CREATE VIEW nutrition_research.intake_binding_read AS SELECT t.* FROM nutrition_research.intake_binding t;
INSERT INTO nutrition_research.entity_contract VALUES ('E18','IntakeBinding','intake_binding','{"id": "E18", "name": "IntakeBinding", "fields": [{"name": "binding_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "intake_version_id", "type": "uuid", "nullable": false, "key": "FK→E17", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E18", "storage": "S*", "definition": "Same intake_version_id"}, {"name": "food_source_version_id", "type": "uuid", "nullable": true, "key": "FK→E08", "storage": "S*", "definition": "XOR"}, {"name": "recipe_version_id", "type": "uuid", "nullable": true, "key": "FK→E13", "storage": "S*", "definition": "XOR"}, {"name": "binding_reason", "type": "enum:binding_reason", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "bound_by", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "bound_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "U(intake_version_id,record_sha256)", "storage": "D", "definition": "—"}], "table": "intake_binding", "pk": "binding_id"}'::jsonb);
CREATE VIEW nutrition_research.calculation_rule_version_read AS SELECT t.* FROM nutrition_research.calculation_rule_version t;
INSERT INTO nutrition_research.entity_contract VALUES ('E19','CalculationRuleVersion','calculation_rule_version','{"id": "E19", "name": "CalculationRuleVersion", "fields": [{"name": "rule_version_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "rule_family", "type": "enum:rule_family", "nullable": false, "key": "U(rule_family,version_label)", "storage": "S*", "definition": "—"}, {"name": "version_label", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "Semantic version"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E19", "storage": "S*", "definition": "—"}, {"name": "specification", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "Human-readable rule / Texto de la regla"}, {"name": "implementation_uri", "type": "url", "nullable": false, "key": "—", "storage": "S*", "definition": "Executable retained inside the governed boundary / Ejecutable retenido"}, {"name": "executable_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "S*", "definition": "Hash of the executable bytes (domain: executable) / Hash del ejecutable"}, {"name": "reviewed_by", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reviewed_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "calculation_rule_version", "pk": "rule_version_id"}'::jsonb);
CREATE VIEW nutrition_research.day_assessment_read AS SELECT t.* FROM nutrition_research.day_assessment t;
INSERT INTO nutrition_research.entity_contract VALUES ('E20','DayAssessment','day_assessment','{"id": "E20", "name": "DayAssessment", "fields": [{"name": "day_assessment_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "profile_id", "type": "uuid", "nullable": false, "key": "FK→E01", "storage": "S*", "definition": "—"}, {"name": "local_date", "type": "date", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "logging_timezone", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "IANA; defines the assessed interval; part of chain identity / Define el intervalo"}, {"name": "status", "type": "enum:day_status", "nullable": false, "key": "—", "storage": "S*", "definition": "confirmed_zero_intake = declarant confirms nothing consumed on that interval (§5.3) / Cero confirmado"}, {"name": "declarant", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "declarant_role", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "logger, clinician, device"}, {"name": "assessed_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "basis", "type": "enum:day_basis", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "note", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E20", "storage": "S*", "definition": "Same (profile_id, local_date, logging_timezone)"}], "table": "day_assessment", "pk": "day_assessment_id"}'::jsonb);
CREATE VIEW nutrition_research.observation_window_read AS SELECT t.* FROM nutrition_research.observation_window t;
INSERT INTO nutrition_research.entity_contract VALUES ('E21','ObservationWindow','observation_window','{"id": "E21", "name": "ObservationWindow", "fields": [{"name": "window_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "profile_id", "type": "uuid", "nullable": false, "key": "FK→E01", "storage": "S*", "definition": "—"}, {"name": "window_kind", "type": "enum:window_kind", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "analysis_timezone", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "IANA; never changed by travel / Nunca cambia por viaje"}, {"name": "start_local", "type": "timestamp_local", "nullable": false, "key": "—", "storage": "S*", "definition": "Inclusive"}, {"name": "end_local", "type": "timestamp_local", "nullable": false, "key": "—", "storage": "S*", "definition": "Exclusive"}, {"name": "start_utc", "type": "timestamptz", "nullable": false, "key": "—", "storage": "D", "definition": "Under manifest tzdata_version"}, {"name": "end_utc", "type": "timestamptz", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "duration_hours", "type": "decimal(8,4)", "nullable": false, "key": "—", "storage": "D", "definition": "23/24/25 for one local day"}, {"name": "expected_dates", "type": "array<date>", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "incomplete_day_policy", "type": "enum:incomplete_day_policy", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "window_inclusion_policy", "type": "enum:window_inclusion_policy", "nullable": false, "key": "—", "storage": "S*", "definition": "Governs in_window_total (R42) / Rige el total de ventana"}, {"name": "day_assignment_rule_version_id", "type": "uuid", "nullable": false, "key": "FK→E19", "storage": "S*", "definition": "—"}], "table": "observation_window", "pk": "window_id"}'::jsonb);
CREATE VIEW nutrition_research.window_snapshot_read AS SELECT t.* FROM nutrition_research.window_snapshot t;
INSERT INTO nutrition_research.entity_contract VALUES ('E22','WindowSnapshot','window_snapshot','{"id": "E22", "name": "WindowSnapshot", "fields": [{"name": "snapshot_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "window_id", "type": "uuid", "nullable": false, "key": "FK→E21", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E22", "storage": "S*", "definition": "—"}, {"name": "manifest_id", "type": "uuid", "nullable": false, "key": "FK→E25", "storage": "S*", "definition": "Shared; not unique / Compartible"}, {"name": "frozen_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "snapshot_reason", "type": "enum:snapshot_reason", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "member_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "observed_date_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "Distinct assigned dates with ≥ 1 member"}, {"name": "complete_date_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "partial_date_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "confirmed_zero_date_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "unobserved_date_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "denominator_dates", "type": "array<date>", "nullable": false, "key": "—", "storage": "D", "definition": "complete ∪ confirmed_zero ∪ (partial iff include_flagged); never unobserved"}, {"name": "stratum_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "Distinct (segment, age stratum) across eligible members (§5.4) / Estratos"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "U(window_id,record_sha256)", "storage": "D", "definition": "Over members, days, manifest_id"}], "table": "window_snapshot", "pk": "snapshot_id"}'::jsonb);
CREATE VIEW nutrition_research.window_snapshot_member_read AS SELECT t.* FROM nutrition_research.window_snapshot_member t;
INSERT INTO nutrition_research.entity_contract VALUES ('E23','WindowSnapshotMember','window_snapshot_member','{"id": "E23", "name": "WindowSnapshotMember", "fields": [{"name": "member_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "Addressable key / Clave direccionable"}, {"name": "snapshot_id", "type": "uuid", "nullable": false, "key": "FK→E22; U(snapshot_id,intake_version_id)", "storage": "S*", "definition": "—"}, {"name": "intake_version_id", "type": "uuid", "nullable": false, "key": "FK→E17", "storage": "S*", "definition": "One version per intake_id per snapshot"}, {"name": "binding_id", "type": "uuid", "nullable": false, "key": "FK→E18", "storage": "S*", "definition": "Current at frozen_at"}, {"name": "profile_segment_id", "type": "uuid", "nullable": true, "key": "FK→E03", "storage": "D", "definition": "Pinned timeline’s segment containing assigned_local_date; null ⇒ timeline_conflict"}, {"name": "resolved_age", "type": "decimal(6,3)", "nullable": true, "key": "—", "storage": "D", "definition": "Age on assigned_local_date per §5.2"}, {"name": "assigned_local_date", "type": "date", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "in_daily_mean", "type": "bool", "nullable": false, "key": "—", "storage": "D", "definition": "assigned_local_date ∈ denominator_dates"}, {"name": "in_window_total", "type": "bool", "nullable": false, "key": "—", "storage": "D", "definition": "Per window_inclusion_policy"}], "table": "window_snapshot_member", "pk": "member_id"}'::jsonb);
CREATE VIEW nutrition_research.window_snapshot_day_read AS SELECT t.* FROM nutrition_research.window_snapshot_day t;
INSERT INTO nutrition_research.entity_contract VALUES ('E24','WindowSnapshotDay','window_snapshot_day','{"id": "E24", "name": "WindowSnapshotDay", "fields": [{"name": "snapshot_day_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "snapshot_id", "type": "uuid", "nullable": false, "key": "FK→E22; U(snapshot_id,local_date)", "storage": "S*", "definition": "—"}, {"name": "local_date", "type": "date", "nullable": false, "key": "—", "storage": "S*", "definition": "In analysis_timezone"}, {"name": "day_start_utc", "type": "timestamptz", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "day_end_utc", "type": "timestamptz", "nullable": false, "key": "—", "storage": "D", "definition": "Exclusive"}, {"name": "day_assessment_id", "type": "uuid", "nullable": true, "key": "FK→E20", "storage": "S*", "definition": "Pinned only when interval_match"}, {"name": "interval_match", "type": "bool", "nullable": false, "key": "—", "storage": "D", "definition": "Assessment interval under logging_timezone equals [day_start_utc, day_end_utc)"}, {"name": "status", "type": "enum:day_status", "nullable": false, "key": "—", "storage": "D", "definition": "Assessment status when matched, else unobserved"}, {"name": "in_denominator", "type": "bool", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "window_snapshot_day", "pk": "snapshot_day_id"}'::jsonb);
CREATE VIEW nutrition_research.version_manifest_read AS SELECT t.* FROM nutrition_research.version_manifest t;
INSERT INTO nutrition_research.entity_contract VALUES ('E25','VersionManifest','version_manifest','{"id": "E25", "name": "VersionManifest", "fields": [{"name": "manifest_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "timeline_as_of", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "tzdata_version", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "IANA release"}, {"name": "run_mode", "type": "enum:run_mode", "nullable": false, "key": "—", "storage": "S*", "definition": "production or validation (R41, R42)"}, {"name": "profile_timeline_version_id", "type": "uuid", "nullable": false, "key": "FK→E02", "storage": "S*", "definition": "—"}, {"name": "binding_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "S*", "definition": "Ordered by member"}, {"name": "food_source_version_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "D", "definition": "Transitive closure"}, {"name": "nutrient_source_version_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "recipe_version_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "retention_decision_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "conversion_mapping_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "D", "definition": "Mappings reachable for nutrients in scope"}, {"name": "day_assessments", "type": "json", "nullable": false, "key": "—", "storage": "S*", "definition": "Ordered [{date, day_assessment_id or null}]"}, {"name": "reference_set_version_id", "type": "uuid", "nullable": false, "key": "FK→E26", "storage": "S*", "definition": "—"}, {"name": "rule_version_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "S*", "definition": "Exactly one per rule_family (seven)"}, {"name": "assessment_method_approval_id", "type": "uuid", "nullable": true, "key": "FK→E30", "storage": "S*", "definition": "—"}, {"name": "stratified_rule_version_id", "type": "uuid", "nullable": true, "key": "FK→E19", "storage": "S*", "definition": "Declared stratified calculation for multi-stratum windows (§5.4); null ⇒ blocked"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "U", "storage": "D", "definition": "Canonical record; equal hash ⇒ same row reused"}], "table": "version_manifest", "pk": "manifest_id"}'::jsonb);
CREATE VIEW nutrition_research.reference_set_version_read AS SELECT t.* FROM nutrition_research.reference_set_version t;
INSERT INTO nutrition_research.entity_contract VALUES ('E26','ReferenceSetVersion','reference_set_version','{"id": "E26", "name": "ReferenceSetVersion", "fields": [{"name": "reference_set_version_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "reference_set_id", "type": "uuid", "nullable": false, "key": "—", "storage": "S*", "definition": "Series identity"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E26", "storage": "S*", "definition": "—"}, {"name": "name", "type": "text", "nullable": false, "key": "U(reference_set_id,publication_version)", "storage": "S*", "definition": "—"}, {"name": "publisher", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "publication_version", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "source_url", "type": "url", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "is_clinical_set", "type": "bool", "nullable": false, "key": "—", "storage": "S*", "definition": "Only clinical_target rows, and vice versa"}, {"name": "reviewer", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reviewed_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "U", "storage": "D", "definition": "Over all child Reference rows"}], "table": "reference_set_version", "pk": "reference_set_version_id"}'::jsonb);
CREATE VIEW nutrition_research.reference_read AS SELECT t.* FROM nutrition_research.reference t;
INSERT INTO nutrition_research.entity_contract VALUES ('E27','Reference','reference','{"id": "E27", "name": "Reference", "fields": [{"name": "reference_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "reference_set_version_id", "type": "uuid", "nullable": false, "key": "FK→E26", "storage": "S*", "definition": "—"}, {"name": "nutrient_id", "type": "uuid", "nullable": false, "key": "FK→E05", "storage": "S*", "definition": "—"}, {"name": "reference_type", "type": "enum:reference_type", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "value", "type": "decimal(14,6)", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "unit", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "Convertible to canonical_unit"}, {"name": "life_stage", "type": "enum:life_stage", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reference_sex_category", "type": "enum:reference_sex_category", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "age_min", "type": "decimal(5,2)", "nullable": false, "key": "—", "storage": "S*", "definition": "Inclusive, years"}, {"name": "age_max", "type": "decimal(5,2)", "nullable": false, "key": "—", "storage": "S*", "definition": "Exclusive, years"}, {"name": "pregnancy_applicability", "type": "enum:applicability", "nullable": false, "key": "—", "storage": "S*", "definition": "§5.1"}, {"name": "lactation_applicability", "type": "enum:applicability", "nullable": false, "key": "—", "storage": "S*", "definition": "§5.1"}, {"name": "applicable_sources", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "UL scope"}, {"name": "applicable_forms", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "clinical_indication", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "Iff clinical_target"}, {"name": "clinical_reviewer", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "Iff clinical_target"}, {"name": "clinical_profile_id", "type": "uuid", "nullable": true, "key": "FK→E01", "storage": "S*", "definition": "Iff clinical_target"}, {"name": "effective_from", "type": "date", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "effective_to", "type": "date", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "reference", "pk": "reference_id"}'::jsonb);
CREATE VIEW nutrition_research.assessment_method_read AS SELECT t.*, (SELECT a.outcome FROM nutrition_research.assessment_method_approval a JOIN nutrition_research.assessment_method_version v ON v.method_version_id=a.method_version_id WHERE v.assessment_method_id=t.assessment_method_id AND NOT EXISTS(SELECT 1 FROM nutrition_research.assessment_method_version nv WHERE nv.supersedes_nullable=v.method_version_id) AND NOT EXISTS(SELECT 1 FROM nutrition_research.assessment_method_approval na WHERE na.supersedes_nullable=a.approval_id) ORDER BY a.reviewed_at DESC LIMIT 1) AS current_approval_outcome FROM nutrition_research.assessment_method t;
INSERT INTO nutrition_research.entity_contract VALUES ('E28','AssessmentMethod','assessment_method','{"id": "E28", "name": "AssessmentMethod", "fields": [{"name": "assessment_method_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "Stable identity / Identidad"}, {"name": "name", "type": "text", "nullable": false, "key": "U", "storage": "S*", "definition": "—"}, {"name": "current_approval_outcome", "type": "enum:review_outcome", "nullable": true, "key": "—", "storage": "D", "definition": "From latest E30 on the latest E29"}], "table": "assessment_method", "pk": "assessment_method_id"}'::jsonb);
CREATE VIEW nutrition_research.assessment_method_version_read AS SELECT t.* FROM nutrition_research.assessment_method_version t;
INSERT INTO nutrition_research.entity_contract VALUES ('E29','AssessmentMethodVersion','assessment_method_version','{"id": "E29", "name": "AssessmentMethodVersion", "fields": [{"name": "method_version_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "assessment_method_id", "type": "uuid", "nullable": false, "key": "FK→E28", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E29", "storage": "S*", "definition": "A change is a new version / Cambio = versión nueva"}, {"name": "version_label", "type": "text", "nullable": false, "key": "U(assessment_method_id,version_label)", "storage": "S*", "definition": "—"}, {"name": "population_scope", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "individual or group"}, {"name": "nutrient_scope", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "source", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "usual_intake_method", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "min_observed_days", "type": "int", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "within_person_variability_method", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "requirement_uncertainty_method", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "assumptions", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "applicability_checks", "type": "json", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "uncertainty_output", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "Specification fields only; no review state / Solo especificación"}], "table": "assessment_method_version", "pk": "method_version_id"}'::jsonb);
CREATE VIEW nutrition_research.assessment_method_approval_read AS SELECT t.* FROM nutrition_research.assessment_method_approval t;
INSERT INTO nutrition_research.entity_contract VALUES ('E30','AssessmentMethodApproval','assessment_method_approval','{"id": "E30", "name": "AssessmentMethodApproval", "fields": [{"name": "approval_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "method_version_id", "type": "uuid", "nullable": false, "key": "FK→E29", "storage": "S*", "definition": "Approves one immutable version"}, {"name": "outcome", "type": "enum:review_outcome", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reviewer", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reviewed_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E30", "storage": "S*", "definition": "Same method_version_id"}], "table": "assessment_method_approval", "pk": "approval_id"}'::jsonb);
CREATE VIEW nutrition_research.comparison_read AS SELECT t.* FROM nutrition_research.comparison t;
INSERT INTO nutrition_research.entity_contract VALUES ('E31','Comparison','comparison','{"id": "E31", "name": "Comparison", "fields": [{"name": "comparison_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "snapshot_id", "type": "uuid", "nullable": false, "key": "FK→E22; U(snapshot_id,nutrient_id,aggregation_basis,reference_id)", "storage": "S*", "definition": "—"}, {"name": "nutrient_id", "type": "uuid", "nullable": false, "key": "FK→E05", "storage": "S*", "definition": "—"}, {"name": "aggregation_basis", "type": "enum:aggregation_basis", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "eligible_member_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "D", "definition": "E23.member_id with in_daily_mean (daily_mean) or in_window_total (window_total); each must belong to snapshot_id"}, {"name": "selected_profile_segment_id", "type": "uuid", "nullable": true, "key": "FK→E03", "storage": "D", "definition": "Null when multi_stratum or timeline_conflict"}, {"name": "selected_age_stratum", "type": "json", "nullable": true, "key": "—", "storage": "D", "definition": "{age_min, age_max} of the matched reference; null when blocked"}, {"name": "expected_contribution_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "Leaves across eligible members"}, {"name": "known_contribution_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "known_total", "type": "decimal(14,6)", "nullable": true, "key": "—", "storage": "D", "definition": "Σ known amounts; 0 when all eligible dates are confirmed_zero and no contributions exist (§5.3); null when no known value and no confirmed-zero basis"}, {"name": "denominator_date_count", "type": "int", "nullable": true, "key": "—", "storage": "D", "definition": "daily_mean only"}, {"name": "daily_mean", "type": "decimal(14,6)", "nullable": true, "key": "—", "storage": "D", "definition": "known_total ÷ denominator_date_count; null on 0"}, {"name": "coverage_status", "type": "enum:coverage_status", "nullable": false, "key": "—", "storage": "D", "definition": "§5.3 definition"}, {"name": "missing_item_count", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "missing_contribution_ids", "type": "array<uuid>", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "reference_id", "type": "uuid", "nullable": true, "key": "FK→E27", "storage": "D", "definition": "Null when blocked"}, {"name": "selection_block_reason", "type": "enum:selection_block_reason", "nullable": true, "key": "—", "storage": "D", "definition": "—"}, {"name": "reference_percent", "type": "decimal(8,3)", "nullable": true, "key": "—", "storage": "D", "definition": "Only when coverage complete, reference set, basis compatible"}, {"name": "partial_subtotal_ratio", "type": "decimal(8,3)", "nullable": true, "key": "—", "storage": "D", "definition": "Never implies adequacy or absence of excess"}, {"name": "adequacy_inference", "type": "json", "nullable": true, "key": "—", "storage": "D", "definition": "Null unless manifest approval outcome = reviewed and method applicable"}, {"name": "calculation_artifact_id", "type": "uuid", "nullable": false, "key": "FK→E34", "storage": "D", "definition": "—"}, {"name": "interpretation", "type": "text", "nullable": false, "key": "—", "storage": "D", "definition": "Canonical token"}], "table": "comparison", "pk": "comparison_id"}'::jsonb);
CREATE VIEW nutrition_research.comparison_contribution_read AS SELECT t.* FROM nutrition_research.comparison_contribution t;
INSERT INTO nutrition_research.entity_contract VALUES ('E32','ComparisonContribution','comparison_contribution','{"id": "E32", "name": "ComparisonContribution", "fields": [{"name": "contribution_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "comparison_id", "type": "uuid", "nullable": false, "key": "FK→E31", "storage": "S*", "definition": "—"}, {"name": "member_id", "type": "uuid", "nullable": false, "key": "FK→E23", "storage": "D", "definition": "Must be in eligible_member_ids"}, {"name": "binding_id", "type": "uuid", "nullable": false, "key": "FK→E18", "storage": "D", "definition": "= member’s binding"}, {"name": "ingredient_path", "type": "array<uuid>", "nullable": false, "key": "U(comparison_id,member_id,ingredient_path)", "storage": "D", "definition": "E14 ids from binding root; empty for simple food"}, {"name": "food_source_version_id", "type": "uuid", "nullable": true, "key": "FK→E08", "storage": "D", "definition": "Leaf"}, {"name": "nutrient_source_version_id", "type": "uuid", "nullable": true, "key": "FK→E11", "storage": "D", "definition": "—"}, {"name": "conversion_mapping_id", "type": "uuid", "nullable": true, "key": "FK→E06", "storage": "D", "definition": "When a form mapping was applied"}, {"name": "leaf_grams", "type": "decimal(10,3)", "nullable": false, "key": "—", "storage": "D", "definition": "After per-batch share scaling (R39)"}, {"name": "retention_steps_applied", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "cumulative_retention", "type": "decimal(8,6)", "nullable": false, "key": "—", "storage": "D", "definition": "Π factor_applied"}, {"name": "amount", "type": "decimal(14,6)", "nullable": true, "key": "—", "storage": "D", "definition": "Canonical unit"}, {"name": "status", "type": "enum:contribution_status", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "missing_reason", "type": "enum:missing_reason", "nullable": true, "key": "—", "storage": "D", "definition": "Iff status ≠ known"}, {"name": "conversion_rule_version_id", "type": "uuid", "nullable": false, "key": "FK→E19", "storage": "D", "definition": "—"}, {"name": "retention_rule_version_id", "type": "uuid", "nullable": true, "key": "FK→E19", "storage": "D", "definition": "—"}], "table": "comparison_contribution", "pk": "contribution_id"}'::jsonb);
CREATE VIEW nutrition_research.contribution_retention_step_read AS SELECT t.* FROM nutrition_research.contribution_retention_step t;
INSERT INTO nutrition_research.entity_contract VALUES ('E33','ContributionRetentionStep','contribution_retention_step','{"id": "E33", "name": "ContributionRetentionStep", "fields": [{"name": "step_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "contribution_id", "type": "uuid", "nullable": false, "key": "FK→E32; U(contribution_id,step_ordinal)", "storage": "D", "definition": "—"}, {"name": "step_ordinal", "type": "int", "nullable": false, "key": "—", "storage": "D", "definition": "1 = outermost"}, {"name": "recipe_version_id", "type": "uuid", "nullable": false, "key": "FK→E13", "storage": "D", "definition": "—"}, {"name": "recipe_ingredient_id", "type": "uuid", "nullable": false, "key": "FK→E14", "storage": "D", "definition": "—"}, {"name": "retention_decision_id", "type": "uuid", "nullable": false, "key": "FK→E15", "storage": "D", "definition": "Never null"}, {"name": "concentration_share", "type": "decimal(10,6)", "nullable": false, "key": "—", "storage": "D", "definition": "w_k ÷ Y_k per batch"}, {"name": "leaf_grams_through", "type": "decimal(10,3)", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "amount_before", "type": "decimal(14,6)", "nullable": false, "key": "—", "storage": "D", "definition": "Canonical unit"}, {"name": "factor_applied", "type": "decimal(6,4)", "nullable": false, "key": "—", "storage": "D", "definition": "Decision factor, or 1 for no_adjustment"}, {"name": "amount_after", "type": "decimal(14,6)", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "contribution_retention_step", "pk": "step_id"}'::jsonb);
CREATE VIEW nutrition_research.calculation_artifact_read AS SELECT t.* FROM nutrition_research.calculation_artifact t;
INSERT INTO nutrition_research.entity_contract VALUES ('E34','CalculationArtifact','calculation_artifact','{"id": "E34", "name": "CalculationArtifact", "fields": [{"name": "calculation_artifact_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "comparison_id", "type": "uuid", "nullable": false, "key": "FK→E31; U", "storage": "D", "definition": "—"}, {"name": "manifest_id", "type": "uuid", "nullable": false, "key": "FK→E25", "storage": "D", "definition": "—"}, {"name": "serialized_tree", "type": "json", "nullable": false, "key": "—", "storage": "D", "definition": "—"}, {"name": "artifact_sha256", "type": "sha256", "nullable": false, "key": "U", "storage": "D", "definition": "Domain: artifact"}, {"name": "executable_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "Engine that produced it"}, {"name": "produced_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "calculation_artifact", "pk": "calculation_artifact_id"}'::jsonb);
CREATE VIEW nutrition_research.translation_read AS SELECT t.* FROM nutrition_research.translation t;
INSERT INTO nutrition_research.entity_contract VALUES ('E35','Translation','translation','{"id": "E35", "name": "Translation", "fields": [{"name": "translation_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "entity_name", "type": "text", "nullable": false, "key": "U(entity_name,entity_id,field_key,target_language,source_string_sha256,translated_at)", "storage": "S*", "definition": "—"}, {"name": "entity_id", "type": "uuid", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "field_key", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "Text columns only"}, {"name": "source_language", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "target_language", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "source_string", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "source_string_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "Domain: string"}, {"name": "translated_string", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "translator_type", "type": "enum:translator_type", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "translator_id", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "tool_model_version", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "Iff automated"}, {"name": "translated_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "status", "type": "enum:translation_status", "nullable": false, "key": "—", "storage": "D", "definition": "stale when live source hash differs"}, {"name": "reviewer_id", "type": "text", "nullable": true, "key": "—", "storage": "S", "definition": "—"}, {"name": "reviewed_at", "type": "timestamptz", "nullable": true, "key": "—", "storage": "S", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E35", "storage": "S*", "definition": "—"}, {"name": "safety_relevant", "type": "bool", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "translation", "pk": "translation_id"}'::jsonb);
CREATE VIEW nutrition_research.intervention_read AS SELECT t.* FROM nutrition_research.intervention t;
INSERT INTO nutrition_research.entity_contract VALUES ('E36','Intervention','intervention','{"id": "E36", "name": "Intervention", "fields": [{"name": "intervention_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "hypothesis_id", "type": "uuid", "nullable": false, "key": "FK→E04", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E36", "storage": "S*", "definition": "—"}, {"name": "components", "type": "json", "nullable": false, "key": "—", "storage": "S*", "definition": "[{binding_id or recipe_version_id or food_source_version_id, grams, frequency}]"}, {"name": "dose", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "duration_days", "type": "int", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "adherence_definition", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "co_interventions", "type": "json", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "authorization_ref", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "intervention", "pk": "intervention_id"}'::jsonb);
CREATE VIEW nutrition_research.outcome_read AS SELECT t.* FROM nutrition_research.outcome t;
INSERT INTO nutrition_research.entity_contract VALUES ('E37','Outcome','outcome','{"id": "E37", "name": "Outcome", "fields": [{"name": "endpoint_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "hypothesis_id", "type": "uuid", "nullable": false, "key": "FK→E04", "storage": "S*", "definition": "—"}, {"name": "definition", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "unit", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "denominator", "type": "int", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "timepoint", "type": "date", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "procedure", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "assessor", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "missingness", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "baseline_link", "type": "uuid", "nullable": true, "key": "FK→E37", "storage": "S*", "definition": "—"}, {"name": "value", "type": "decimal(14,6)", "nullable": true, "key": "—", "storage": "S*", "definition": "Null = unmeasured"}], "table": "outcome", "pk": "endpoint_id"}'::jsonb);
CREATE VIEW nutrition_research.evidence_read AS SELECT t.* FROM nutrition_research.evidence t;
INSERT INTO nutrition_research.entity_contract VALUES ('E38','Evidence','evidence','{"id": "E38", "name": "Evidence", "fields": [{"name": "record_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "hypothesis_id", "type": "uuid", "nullable": false, "key": "FK→E04", "storage": "S*", "definition": "—"}, {"name": "supersedes_nullable", "type": "uuid", "nullable": true, "key": "FK→E38", "storage": "S*", "definition": "—"}, {"name": "date_logged", "type": "date", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "evidence_family", "type": "enum:evidence_family", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "claim", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "source", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "population", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "design", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "counterevidence", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "limitations", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "competing_explanations", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "falsification_threshold", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "disposition", "type": "enum:disposition", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "next_test", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "record_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "D", "definition": "—"}], "table": "evidence", "pk": "record_id"}'::jsonb);
CREATE VIEW nutrition_research.amendment_read AS SELECT t.* FROM nutrition_research.amendment t;
INSERT INTO nutrition_research.entity_contract VALUES ('E39','Amendment','amendment','{"id": "E39", "name": "Amendment", "fields": [{"name": "event_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "actor", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "timestamp", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "reason", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "entity_name", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "previous_record_id", "type": "uuid", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "replacement_record_id", "type": "uuid", "nullable": false, "key": "U", "storage": "S*", "definition": "—"}], "table": "amendment", "pk": "event_id"}'::jsonb);
CREATE VIEW nutrition_research.validation_run_read AS SELECT t.* FROM nutrition_research.validation_run t;
INSERT INTO nutrition_research.entity_contract VALUES ('E40','ValidationRun','validation_run','{"id": "E40", "name": "ValidationRun", "fields": [{"name": "run_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "spec_version", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "e.g. 0.3.3"}, {"name": "schema_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "S*", "definition": "Domain: executable (schema DDL bytes)"}, {"name": "executable_sha256", "type": "sha256", "nullable": false, "key": "—", "storage": "S*", "definition": "Engine"}, {"name": "tzdata_version", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "run_at", "type": "timestamptz", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "runner", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}], "table": "validation_run", "pk": "run_id"}'::jsonb);
CREATE VIEW nutrition_research.validation_result_read AS SELECT t.* FROM nutrition_research.validation_result t;
INSERT INTO nutrition_research.entity_contract VALUES ('E41','ValidationResult','validation_result','{"id": "E41", "name": "ValidationResult", "fields": [{"name": "result_id", "type": "uuid", "nullable": false, "key": "PK", "storage": "S*", "definition": "—"}, {"name": "run_id", "type": "uuid", "nullable": false, "key": "FK→E40; U(run_id,fixture_id)", "storage": "S*", "definition": "—"}, {"name": "fixture_id", "type": "text", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "rule_ids", "type": "array<text>", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "outcome", "type": "enum:validation_outcome", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "expected", "type": "json", "nullable": false, "key": "—", "storage": "S*", "definition": "—"}, {"name": "observed", "type": "json", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}, {"name": "detail", "type": "text", "nullable": true, "key": "—", "storage": "S*", "definition": "—"}], "table": "validation_result", "pk": "result_id"}'::jsonb);
INSERT INTO nutrition_research.rule_contract VALUES ('R01','{"id": "R01", "check": "Calculations (E23, E25, E31–E34) reference version rows or write-once children only; an FK to an identity row is refused", "when": "insert", "fixtures": "V01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R02','{"id": "R02", "check": "A version whose record_sha256 equals its predecessor’s is refused", "when": "insert", "fixtures": "V02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R03','{"id": "R03", "check": "A superseding insert without an E39 Amendment in the same transaction is refused", "when": "insert", "fixtures": "V03"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R04','{"id": "R04", "check": "Version-chain integrity: same entity, one root, one successor, no cycles; superseded state derived from successor", "when": "insert", "fixtures": "V04, P07"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R05','{"id": "R05", "check": "Transitive sealing (§2.4.4): child insert/update/delete under a sealed parent refused", "when": "insert", "fixtures": "V05, V06"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R06','{"id": "R06", "check": "E14 has exactly one of food_source_version_id / nested_recipe_version_id; acyclic; depth ≤ 8", "when": "insert", "fixtures": "R01"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R07','{"id": "R07", "check": "finished_edible_yield_g > 0; stock fraction grams_consumed ÷ (Y₁ × m₁) ≤ 1 else yield_exceeded", "when": "insert", "fixtures": "R02"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R08','{"id": "R08", "check": "Nutrient scaling at every level uses w_k ÷ Y_k per batch; batch_multiplier never enters scaling", "when": "snapshot", "fixtures": "R04, R02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R09','{"id": "R09", "check": "Every relevant (ingredient, nutrient) stage on a path has exactly one E15; absent ⇒ contribution missing retention_missing; one step per declaring level", "when": "snapshot", "fixtures": "R05, R03"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R10','{"id": "R10", "check": "factor_applied = E15.factor when decision_kind = factor (1.0000 allowed when sourced); = 1 when no_adjustment", "when": "snapshot", "fixtures": "R06"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R11','{"id": "R11", "check": "basis_unit ≠ g blocks gram-dependent conversion: gram_basis_missing", "when": "snapshot", "fixtures": "C01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R12','{"id": "R12", "check": "Form or unit not mapped by E06 to canonical_unit ⇒ incompatible; crossing equivalence systems requires is_bioactivity = true", "when": "snapshot", "fixtures": "C02, L02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R13','{"id": "R13", "check": "life_stage ∈ {pregnancy, lactation} requires matching status = yes; conflict refused", "when": "insert", "fixtures": "P01"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R14','{"id": "R14", "check": "Snapshots may span segments and age strata; personalized comparison requires one stratum or stratified_rule_version_id else multi_stratum (§5.4)", "when": "snapshot", "fixtures": "P08, A01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R15','{"id": "R15", "check": "adequacy_inference non-null only when manifest E30.outcome = reviewed for the pinned E29, population_scope matches, nutrient in scope, complete_date_count ≥ min_observed_days", "when": "snapshot", "fixtures": "E01, X02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R16','{"id": "R16", "check": "Ambiguous local hour with null offset ⇒ ambiguous_unresolved, excluded from snapshots; nonexistent local time ⇒ insert refused", "when": "insert", "fixtures": "T02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R17','{"id": "R17", "check": "Membership: start_utc ≤ observed_at_utc < end_utc; assigned_local_date by pinned day-assignment rule", "when": "snapshot", "fixtures": "T01, T02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R18','{"id": "R18", "check": "observed_date_count counts distinct assigned dates, not rows", "when": "snapshot", "fixtures": "T01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R19','{"id": "R19", "check": "denominator_dates per E22 definition; unobserved never included", "when": "snapshot", "fixtures": "T03, D01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R20','{"id": "R20", "check": "A snapshot’s members, days, totals, and record_sha256 are identical on re-read after any later change elsewhere", "when": "re-read", "fixtures": "T04a–f"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R21','{"id": "R21", "check": "Translation status = stale when live string hash ≠ source_string_sha256; release blocked while any safety_relevant translation is not reviewed", "when": "read, release", "fixtures": "L01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R22','{"id": "R22", "check": "EN/ES views render identical canonical tokens, numbers, units, statuses from one E31 row", "when": "render", "fixtures": "L02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R23','{"id": "R23", "check": "Segments of one E02 do not overlap; ≤ 1 open; a correction is a whole new E02; predecessor never written", "when": "insert", "fixtures": "P03, P04"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R24','{"id": "R24", "check": "E32.binding_id = member’s binding; ingredient_path resolves through that binding’s tree; else binding_mismatch", "when": "snapshot", "fixtures": "B01"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R25','{"id": "R25", "check": "A new E08/E13 never alters an E17; it may create an E18 with reason source_refresh/recipe_edit", "when": "insert", "fixtures": "B02, T04d, T04e"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R26','{"id": "R26", "check": "Exactly one E24 per expected date; status from pinned assessment or unobserved", "when": "snapshot", "fixtures": "D01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R27','{"id": "R27", "check": "A member assigned to a confirmed_zero_intake date ⇒ zero_day_conflict", "when": "snapshot", "fixtures": "D02"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R28','{"id": "R28", "check": "known_total = Σ known amounts; = 0 when eligible dates are all confirmed-zero and no contributions; null when nothing known and no confirmed-zero basis (§5.3)", "when": "snapshot", "fixtures": "M01, M02, W01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R29','{"id": "R29", "check": "coverage_status per §5.3 over eligible dates and contributions together", "when": "snapshot", "fixtures": "M01, M02, W01, W02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R30','{"id": "R30", "check": "reference_percent null unless coverage complete, reference_id set, basis compatible", "when": "snapshot", "fixtures": "M01, T03"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R31','{"id": "R31", "check": "Applicability per §5.1 truth table; block reasons unresolved_status, basis_insufficient, concurrent_status_unspecified", "when": "snapshot", "fixtures": "P01, P02, P05, P09"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R32','{"id": "R32", "check": "not_applicable requires status_basis and basis_source; basis never derived from sex", "when": "insert", "fixtures": "P02"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R33','{"id": "R33", "check": "Clinical target uniqueness; is_clinical_set sets hold only clinical rows", "when": "insert", "fixtures": "P06"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R34','{"id": "R34", "check": "manifest record_sha256 over canonical content (§2.3); equal hash ⇒ same E25 row reused by many snapshots", "when": "insert", "fixtures": "S01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R35','{"id": "R35", "check": "Hash domains: payload/executable/string/record/artifact computed only from their declared inputs; a domain mix is a defect", "when": "insert, read", "fixtures": "H02"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R36','{"id": "R36", "check": "Empty eligible set ⇒ unavailable; denominator_date_count = 0 ⇒ daily_mean null; no division", "when": "snapshot", "fixtures": "W01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R37','{"id": "R37", "check": "tzdata_version required; E09 exists for every E08 in closure; E34 exists before an E31 is readable", "when": "snapshot, read", "fixtures": "X01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R38','{"id": "R38", "check": "E36, E37, E38.hypothesis_id → E04", "when": "insert", "fixtures": "H01"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R39','{"id": "R39", "check": "Stock fraction computed with m₁ only at the top level; shares below use per-batch concentration", "when": "snapshot", "fixtures": "R04"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R40','{"id": "R40", "check": "AssessmentMethod change = new E29; E30 approves one E29; record_sha256 of E29 excludes review state", "when": "insert", "fixtures": "X02"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R41','{"id": "R41", "check": "run_mode = production refuses any reachable E15 with reuse_rights_verified_at null", "when": "snapshot", "fixtures": "R07"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R42','{"id": "R42", "check": "run_mode = production refuses any reachable E15 with synthetic = true, regardless of licensing; validation runs accept them", "when": "snapshot", "fixtures": "R07"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R43','{"id": "R43", "check": "E24 pins an E20 only when its interval under logging_timezone equals [day_start_utc, day_end_utc) under manifest tzdata_version", "when": "snapshot", "fixtures": "D04"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R44','{"id": "R44", "check": "daily_mean contributions only from in_daily_mean members; window_total only from in_window_total; else date_ineligible", "when": "snapshot", "fixtures": "D03"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R45','{"id": "R45", "check": "E35 uniqueness includes translated_at; correction chains via supersedes", "when": "insert", "fixtures": "L03"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R46','{"id": "R46", "check": "E19.implementation_uri and E09.storage_uri resolve inside the governed boundary; provenance_url never used for retrieval", "when": "insert", "fixtures": "X01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R47','{"id": "R47", "check": "E06 mapping applied only when applicability_conditions pass; result recorded in E32.conversion_mapping_id", "when": "snapshot", "fixtures": "C03"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R48','{"id": "R48", "check": "Every id in E31.eligible_member_ids is an E23.member_id with the same snapshot_id; every E32.member_id ∈ eligible_member_ids", "when": "insert", "fixtures": "B03"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.rule_contract VALUES ('R49','{"id": "R49", "check": "resolved_age per §5.2; reference stratum age_min ≤ resolved_age < age_max; threshold crossing inside a window ⇒ multi-stratum", "when": "snapshot", "fixtures": "A01"}'::jsonb,'calculation_or_release_engine_required; gated');
INSERT INTO nutrition_research.rule_contract VALUES ('R50','{"id": "R50", "check": "Every required field declared in §3–§4 exists in the schema; a rule or fixture referencing an undeclared field fails schema generation", "when": "generate", "fixtures": "—"}'::jsonb,'database_constraints_plus_runtime_gate');
INSERT INTO nutrition_research.fixture_contract VALUES ('M01','{"id": "M01", "definition": "Item A: X = 30 mg, Y = null; B: X = null, Y = 5 mg → X known_total 30, Y 5; both partial; missing_contribution_ids name B/X and A/Y; reference_percent null", "rule_ids": "R28–R30"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('M02','{"id": "M02", "definition": "All X null → known_total null, unavailable. One item with is_verified_zero as the only X → 0, complete. Recipe leaf lacking an E15 → missing, retention_missing, path retained", "rule_ids": "R09, R28, R29"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('C01','{"id": "C01", "definition": "basis_unit = serving → gram_basis_missing", "rule_ids": "R11"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('C02','{"id": "C02", "definition": "Nutrient form with no E06 mapping to canonical form → incompatible; mapping across equivalence systems with is_bioactivity = false → refused", "rule_ids": "R12"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('C03','{"id": "C03", "definition": "Mapping with applicability_conditions failing for the source → not applied, contribution incompatible; passing → applied, conversion_mapping_id set", "rule_ids": "R47"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('E01','{"id": "E01", "definition": "One day, no reviewed approval → adequacy_inference null; group analysis without usual-intake method → null; reviewed approval of pinned E29 with complete_date_count ≥ min_observed_days → uncertainty-qualified result only", "rule_ids": "R15"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P01','{"id": "P01", "definition": "pregnancy unknown; candidates differ (required vs excluded) → reference_id null, unresolved_status; intake insert succeeds. All candidates any → selection proceeds. life_stage = pregnancy with status no → refused", "rule_ids": "R13, R31"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P02','{"id": "P02", "definition": "not_applicable with null basis → refused. not_applicable + basis + basis_source = clinician → satisfies excluded. not_applicable + self_report with differing candidates → basis_insufficient; with all-any candidates → proceeds", "rule_ids": "R31, R32"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P03','{"id": "P03", "definition": "TV1 = S1 [2026-09-01, open). Snapshot X1 pins TV1. Insert TV2 ⊃ {S2 [2026-09-01, 2026-10-20), S3 [2026-10-20, open)} superseding TV1; TV1.is_superseded derives true, no write to TV1/S1. X1 re-read resolves S1. New snapshot pins TV2; member dated 2026-10-25 → S3", "rule_ids": "R23, R04"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P04','{"id": "P04", "definition": "TV3 with overlapping segments → refused segment_overlap; two open segments → refused", "rule_ids": "R23"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P05','{"id": "P05", "definition": "pregnancy yes, lactation yes: a (required, any) row applies; only (required, excluded) and (excluded, required) → concurrent_status_unspecified", "rule_ids": "R31"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P06','{"id": "P06", "definition": "Duplicate clinical target (profile, nutrient, type, effective_from) → refused; clinical row in a general set → refused", "rule_ids": "R33"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P07','{"id": "P07", "definition": "Two successors of TV2 → second refused; supersedes to another profile’s version → refused", "rule_ids": "R04"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P08','{"id": "P08", "definition": "Window spans S2/S3 with different reference strata; no stratified rule → totals and daily_mean available; reference_id null, multi_stratum. With stratified_rule_version_id declared → per-date references combined by that rule; reference_id reported as the rule’s output stratum", "rule_ids": "R14"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('P09','{"id": "P09", "definition": "declined behaves exactly as unknown under §5.1", "rule_ids": "R31"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('A01','{"id": "A01", "definition": "Segment age_reference 50.9 at age_as_of 2026-10-01; strata [31,51) and [51,71). Window 2026-10-20 → 2026-12-10. Members on 2026-10-25 → resolved_age 50.966, stratum [31,51); on 2026-12-05 → 51.078, stratum [51,71) → multi_stratum unless stratified rule; each member’s resolved_age stored", "rule_ids": "R49, R14"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T01','{"id": "T01", "definition": "Event at start_utc included; at end_utc excluded; two meals one date → observed_date_count 1", "rule_ids": "R17, R18"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T02','{"id": "T02", "definition": "America/Los_Angeles 2026-11-01 → 25 h, one date; 2026-03-08 → 23 h. 01:30 on 2026-11-01 null offset → ambiguous_unresolved; 02:30 on 2026-03-08 → refused", "rule_ids": "R16, R17"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T03','{"id": "T03", "definition": "Two complete days 30 and 50 mg → window_total 80; daily_mean 40, denominator 2; vs daily 60 mg → 66.7 % on daily_mean; window_total row has reference_percent null", "rule_ids": "R30, R19"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T04a','{"id": "T04a", "definition": "Later intake entered in another timezone → frozen snapshot unchanged", "rule_ids": "R20"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T04b','{"id": "T04b", "definition": "Display language change → snapshot and E31 unchanged", "rule_ids": "R20, R22"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T04c','{"id": "T04c", "definition": "Member intake corrected 150 → 120 g → original snapshot byte-identical; new snapshot supersedes, reason intake_correction, new intake_version_id, E39 written", "rule_ids": "R03, R20"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T04d','{"id": "T04d", "definition": "E08 F1 refreshed to F2 (new payload_sha256) → E17 unchanged; new E18 (source_refresh) supersedes; new snapshot (binding_change) lists F2; old manifest unchanged", "rule_ids": "R25, R20"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T04e','{"id": "T04e", "definition": "E13 R1 edited to R2 (R1 sealed, untouched) → new E18 (recipe_edit); new snapshot; paths re-resolve through R2", "rule_ids": "R25, R05"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('T04f','{"id": "T04f", "definition": "New E02 timeline version inserted → original snapshot unchanged; new snapshot pins the new version (timeline_change); members resolve new segments; no split", "rule_ids": "R20, R14"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('L01','{"id": "L01", "definition": "Source string edited → translation stale; missing translator_id or translated_at → refused; predecessor readable", "rule_ids": "R21"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('L02','{"id": "L02", "definition": "EN/ES for one E31 show identical known_total, coverage_status, reference_type, disposition; AI and EAR tokens never swap", "rule_ids": "R22, R12"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('L03','{"id": "L03", "definition": "Unchanged source; corrected translation with later translated_at and supersedes → accepted; identical translated_at → refused", "rule_ids": "R45"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('V01','{"id": "V01", "definition": "E32 citing food_source_id instead of food_source_version_id → refused", "rule_ids": "R01"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('V02','{"id": "V02", "definition": "Second E08 with identical record_sha256 → refused", "rule_ids": "R02"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('V03','{"id": "V03", "definition": "Superseding E17 without E39 → refused; with E39 → accepted, correction_reason required", "rule_ids": "R03"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('V04','{"id": "V04", "definition": "Cross-entity supersedes, second root, two successors, cycle → each refused", "rule_ids": "R04"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('V05','{"id": "V05", "definition": "E15 inserted under sealed E13 → refused; before sealing → accepted", "rule_ids": "R05"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('V06','{"id": "V06", "definition": "Outer recipe bound, inner not directly bound: E15 under inner → refused (transitive). Update E05.canonical_unit on a referenced nutrient → refused; new nutrient_id with supersedes → accepted", "rule_ids": "R05"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('B01','{"id": "B01", "definition": "E32 citing a binding other than the member’s → binding_mismatch; path outside the binding’s tree → refused", "rule_ids": "R24"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('B02','{"id": "B02", "definition": "As T04d: I1 record_sha256 identical before and after; b2 (I1 → F2) supersedes b1; old snapshot cites b1", "rule_ids": "R25"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('B03','{"id": "B03", "definition": "eligible_member_ids containing a member_id from another snapshot → refused; E32 with member_id not in eligible_member_ids → refused", "rule_ids": "R48"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('D01','{"id": "D01", "definition": "3 expected dates: d1 complete, d2 confirmed_zero_intake, d3 none → statuses complete/confirmed_zero/unobserved; denominator_date_count 2", "rule_ids": "R19, R26"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('D02','{"id": "D02", "definition": "Member assigned to d2 → zero_day_conflict. Two meals on d1 with no E20 → d1 unobserved, excluded from denominator", "rule_ids": "R26, R27"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('D03','{"id": "D03", "definition": "d1 complete (30 mg), d3 unobserved (50 mg member). daily_mean: eligible = d1; known_total 30, denominator 1, mean 30. window_total: denominator_dates_only → 30; all_observed_dates → 80, labeled. d3 contribution in the daily_mean E31 → date_ineligible", "rule_ids": "R44"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('D04','{"id": "D04", "definition": "E20 for 2026-11-01 in Asia/Tokyo vs window day in America/Los_Angeles (25 h) → interval_match false, unobserved despite equal date string; reassessment in America/Los_Angeles → pinned", "rule_ids": "R43"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('R01','{"id": "R01", "definition": "A nests B nests A → cycle refused; depth 9 → refused; both references set → refused", "rule_ids": "R06"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('R02','{"id": "R02", "definition": "Y 400 g, m 1, consumed 100 g → stock fraction 0.25, accepted. 500 g, m 1 → yield_exceeded. 500 g, m 2 → stock fraction 0.625, accepted; scaling uses 500 × (w ÷ 400). Yield null → refused", "rule_ids": "R07, R08"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('R03','{"id": "R03", "definition": "Outer O: Y 800 g, 1 batch, ingredient 400 g of inner N, E15 factor 0.90 for X. Inner N: Y 500 g, ingredient 200 g of F (X = 10 mg/100 g), E15 factor 0.80. Intake 200 g of O. Steps: O share 400/800 = 0.5 → N grams 100; N share 200/500 = 0.4 → F grams 40; amount_before 4.00 mg → ×0.90 = 3.60 → ×0.80 = 2.88 mg. Applying 0.80 again at O → refused", "rule_ids": "R08, R09"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('R04','{"id": "R04", "definition": "Y 400 g, ingredient 100 g of F (10 mg/100 g), no_adjustment. Consumed 100 g, m 1 → leaf 25 g → 2.5 mg. Same 100 g, m 2 → 25 g → 2.5 mg, identical. 500 g, m 2 → leaf 125 g → 12.5 mg", "rule_ids": "R08, R39"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('R05','{"id": "R05", "definition": "R03 with N’s (F, X) E15 absent → missing, retention_missing, no step. With no_adjustment at N (reason, source) → steps 0.90, 1.00; 3.60 mg", "rule_ids": "R09, R10"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('R06','{"id": "R06", "definition": "E15 decision_kind factor, factor 1.0000, source “measured full retention” → step factor_applied 1.0000, recorded as factor (distinct from no_adjustment)", "rule_ids": "R10"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('R07','{"id": "R07", "definition": "Manifest run_mode production: reachable E15 with synthetic = true and reuse_rights_verified_at set → refused synthetic_in_production; synthetic = false, rights null → refused; run_mode validation → both accepted", "rule_ids": "R41, R42"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('S01','{"id": "S01", "definition": "Two windows with identical pinned content → identical record_sha256; second snapshot reuses E25 row. day_assessments order differs → different hash. Serialization including manifest_id or own hash → mismatch, refused", "rule_ids": "R34"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('W01','{"id": "W01", "definition": "Window, 0 members, 0 denominator dates → unavailable, known_total null, daily_mean null. 0 members, 2 confirmed_zero dates → known_total 0, coverage complete, daily_mean 0, denominator 2 (§5.3)", "rule_ids": "R28, R29, R36"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('W02','{"id": "W02", "definition": "1 confirmed_zero date + 1 complete date with known 30 mg → known_total 30, complete, daily_mean 15", "rule_ids": "R29"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('X01','{"id": "X01", "definition": "Manifest without tzdata_version → refused. E08 without E09 → snapshot refused. E31 read before E34 exists → refused. storage_uri outside boundary → refused", "rule_ids": "R37, R46"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('X02','{"id": "X02", "definition": "E29 v1 approved; new E29 v2 inserted (v1 untouched) → snapshots pinning v1’s approval reproduce unchanged; a manifest pinning v2 without an E30 for v2 → adequacy_inference null; after approval of v2 → non-null", "rule_ids": "R40, R15"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('H01','{"id": "H01", "definition": "E36 with hypothesis_id not in E04 → refused; valid → accepted; two E38 rows sharing one hypothesis_id → accepted", "rule_ids": "R38"}'::jsonb);
INSERT INTO nutrition_research.fixture_contract VALUES ('H02','{"id": "H02", "definition": "E08.payload_sha256 ≠ sha256 of E09 bytes → refused; E19.executable_sha256 ≠ sha256 of bytes at implementation_uri → refused; E35.source_string_sha256 computed over non-NFC bytes → mismatch", "rule_ids": "R35"}'::jsonb);
INSERT INTO nutrition_research.implementation_release(release_id,spec_version,source_sha256,source_library_id,decisions,notes) VALUES ('schema-v033-20261104','0.3.3','2aeec7e4bb9024a3dfdd0fade5493f2fdfee8a74faad592f66e9e867c7dcb558','libfile_cca662711bb081918ae38778b076d8a1','{"confirmed_by": "user", "confirmation": "Use proposed choices (Recommended)", "decisions_1_to_4": "confirmed as proposed", "decision_5": "undefined; multi-stratum personalized comparisons disabled; no stratified rule invented"}'::jsonb,'41-entity relational implementation. All comparison/snapshot writes remain blocked until full calculation and release engines are validated. Decisions 1–4 confirmed; decision 5 deferred and stratified personalization disabled.');
REVOKE ALL ON ALL TABLES IN SCHEMA nutrition_research FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA nutrition_research FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA nutrition_research FROM PUBLIC;
