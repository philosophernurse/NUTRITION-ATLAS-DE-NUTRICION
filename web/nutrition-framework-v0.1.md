# MOHIM–MIEHIP–RDE–InATA: Nutrition Operationalization
# Operacionalización de nutrición

Version / Versión: 0.1 — PROVISIONAL / PROVISIONAL  
Date / Fecha: November 2, 2026 / 2 de noviembre de 2026  
Purpose / Propósito: Bilingual specification for a nutrition application and research module / Especificación bilingüe para una aplicación y módulo de investigación nutricional.

## 1. Status and scope / Estado y alcance

EN: This proposed addendum organizes the nutrition extension accepted in the present conversation. It does not amend canonical MOHIM, MIEHIP, RDE, MSM–OBT, or InATA specifications. Their combined empirical validity remains to be tested. This document specifies requirements; it does not establish that an application has implemented them. No prior files or chats have been exhaustively compiled for this deliverable.

ES: Este anexo propuesto organiza la extensión nutricional aceptada en esta conversación. No modifica las especificaciones canónicas de MOHIM, MIEHIP, RDE, MSM–OBT o InATA. La validez empírica de su integración requiere evaluación. Este documento define requisitos; no confirma su implementación en una aplicación. Para este entregable no se han recopilado exhaustivamente los archivos o conversaciones anteriores.

## 2. Meta-framework / Metamarco

RDE governs all layers; it is not a single sequential stage. / RDE gobierna todas las capas; no constituye una sola etapa secuencial.

| Component / Componente | Nutrition function / Función nutricional | Required output / Producto requerido |
|---|---|---|
| Ethics and governance / Ética y gobernanza | Patient/community priorities, consent, culture, affordability / Prioridades, consentimiento, cultura y asequibilidad | Decision rights and authorized goals / Autoridad decisoria y metas autorizadas |
| MOHIM | Candidate structural, relational, functional, and agentic pathways / Vías estructurales, relacionales, funcionales y de agencia propuestas | Directional hypothesis, alternatives, boundaries / Hipótesis direccional, alternativas y límites |
| MIEHIP | Reproducible nutrition intervention / Intervención nutricional reproducible | Foods, portions, preparation, frequency, duration, delivery, co-interventions / Alimentos, porciones, preparación, frecuencia, duración, entrega y cointervenciones |
| Measurement / Medición | Intake, access, capability, exposure, outcomes / Ingesta, acceso, capacidad, exposición y resultados | Measurement contract / Contrato de medición |
| RDE | Provenance, evidence state, inference limits, amendments / Procedencia, estado de evidencia, límites inferenciales y enmiendas | Append-only evidence ledger / Registro de evidencia con nuevas filas para correcciones |
| MSM–OBT | Narrowest supported mechanism and outcome linkage / Mecanismo y vínculo con resultados más específicos respaldados | Supported, unsupported, or indeterminate claim / Afirmación respaldada, no respaldada o indeterminada |
| InATA | Individualized assessment, action, teaching, reassessment / Valoración, acción, enseñanza y reevaluación individualizadas | Care plan and observed task performance / Plan de cuidado y ejecución observada |
| Learning / Aprendizaje | Feedback, authorized adaptation, evaluation, retained revision / Retroalimentación, adaptación autorizada, evaluación y revisión conservada | Versioned learning record / Registro de aprendizaje versionado |

## 3. Measurement contract / Contrato de medición

For every construct record / Para cada constructo registrar:

`construct_id → definition → unit_of_analysis → indicator → procedure → time_window → denominator → missingness → decision_rule → permitted_claim → revision_trigger`

| Construct / Constructo | Indicator and procedure / Indicador y procedimiento | Claim boundary / Límite de interpretación |
|---|---|---|
| Intake / Ingesta | Weighed or estimated edible grams actually consumed; identify method / Gramos comestibles realmente consumidos, pesados o estimados; identificar método | Recorded intake is an estimate / La ingesta registrada es una estimación |
| Reference comparison / Comparación de referencia | Nutrient total against a sourced, versioned, applicable reference / Total de nutriente frente a una referencia aplicable, documentada y versionada | Target comparison does not diagnose deficiency / La comparación no diagnostica deficiencia |
| Access / Acceso | Instrument-defined affordability, availability, transport, storage, cooking resources / Asequibilidad, disponibilidad, transporte, almacenamiento y recursos de cocina según instrumento | Access is distinct from consumption / Acceso e ingesta son mediciones distintas |
| Functional capability / Capacidad funcional | Observed selection, preparation, portioning, or care task; record help and prompts / Selección, preparación, porcionado o tarea observada; registrar ayuda e indicaciones | Generalize only within tested conditions / Generalizar solo dentro de las condiciones evaluadas |
| Clinical response / Respuesta clínica | Prespecified endpoint, baseline, follow-up, measurement procedure / Desenlace preespecificado, basal, seguimiento y procedimiento | Change alone does not establish causation / El cambio aislado no establece causalidad |

## 4. Intake and calculation rules / Reglas de ingesta y cálculo

1. Match food identity, raw/cooked state, preparation, edible portion, and brand when applicable. Store the original USDA description alongside translated labels. / Vincular identidad, estado crudo/cocido, preparación, porción comestible y marca cuando corresponda. Conservar la descripción original del USDA junto a las traducciones.
2. Retain `fdc_id`, data type, retrieval date, nutrient identifier, unit, and source basis. USDA data types have different origins; preserve those distinctions [1]. / Conservar identificador, tipo de datos, fecha de consulta, identificador del nutriente, unidad y base de cálculo. Los tipos de datos del USDA tienen orígenes diferentes [1].
3. For a verified per-100-g value: consumed nutrient = source value × edible grams consumed ÷ 100 [2]. Do not apply this formula to a serving-based value without first establishing its gram basis. / Para valores verificados por 100 g: nutriente consumido = valor fuente × gramos comestibles consumidos ÷ 100 [2]. No aplicar directamente a datos por porción sin establecer su base en gramos.
4. Missing values remain null, never zero. If any contributing item lacks a nutrient, show a partial total and disclose incomplete coverage. / Los valores ausentes permanecen nulos, nunca cero. Si falta un nutriente en algún alimento, mostrar un total parcial e indicar cobertura incompleta.
5. Convert only compatible units. Record nutrient forms and equivalence systems explicitly; do not treat mass conversion as a bioactivity conversion. / Convertir solo unidades compatibles. Registrar formas y sistemas de equivalencia; una conversión de masa no equivale a una conversión de actividad biológica.
6. Recipes require ingredient weights, finished edible yield, consumed share, and documented retention assumptions. / Las recetas requieren pesos de ingredientes, rendimiento comestible final, fracción consumida y supuestos documentados de retención.
7. Separate food, beverage, supplement, mushroom extract, herb, and other product records. Botanical species, preparation, and concentration must be explicit when relevant. / Separar alimentos, bebidas, suplementos, extractos de hongos, hierbas y otros productos. Especificar especie, preparación y concentración cuando corresponda.

## 5. Reference interpretation / Interpretación de referencias

DRIs concern generally healthy populations. RDA and AI serve as planning references; EAR supports appropriately designed adequacy assessment; UL concerns potential excess [3]. / Las DRI se refieren a poblaciones generalmente sanas. RDA e AI sirven como referencias de planificación; EAR permite evaluaciones de adecuación con métodos apropiados; UL aborda el exceso potencial [3].

| Reference / Referencia | Application behavior / Comportamiento de la aplicación |
|---|---|
| RDA | Display percent of planning target; never label intake below RDA as deficiency / Mostrar porcentaje de la meta; no etiquetar ingesta inferior como deficiencia |
| AI | Display comparison; intake below AI cannot determine inadequacy [4] / Mostrar comparación; estar por debajo no permite determinar insuficiencia [4] |
| EAR | Require explicit method and usual-intake assumptions; no automatic diagnosis / Exigir método y supuestos sobre ingesta habitual; sin diagnóstico automático |
| UL | Store whether the limit applies to total intake or specified sources/forms; flag for review rather than diagnosing toxicity / Registrar fuentes y formas a las que aplica; señalar para revisión, sin diagnosticar toxicidad |
| Daily Value / Valor diario | Separate label reference from personalized DRI / Separar referencia de etiqueta y DRI individualizada |
| Clinical target / Meta clínica | Separate clinician-approved target with source, indication, date, and reviewer / Meta clínica separada, con fuente, indicación, fecha y revisor |

One day is a recorded day, not established usual intake. Preserve observation count, completeness, and day-to-day variability [4]. / Un día registrado no establece la ingesta habitual. Conservar número de observaciones, integridad y variabilidad entre días [4].

Do not hardcode universal kidney, diabetes, or cancer prescriptions. Condition modules require a sourced protocol, applicability criteria, exclusions, and qualified review. / No fijar prescripciones universales para enfermedad renal, diabetes o cáncer. Cada módulo requiere protocolo documentado, criterios de aplicabilidad, exclusiones y revisión profesional.

## 6. Logical data model / Modelo lógico de datos

| Entity / Entidad | Minimum fields / Campos mínimos |
|---|---|
| Profile / Perfil | pseudonymous_id, age_reference, reference_sex_category_if_required, life_stage, reference_version, patient_goals, language |
| Food source / Fuente alimentaria | food_source_id, fdc_id_nullable, name_original, name_en, name_es, species_nullable, data_type, preparation, basis_quantity, basis_unit, retrieved_at, source_url |
| Nutrient source / Fuente de nutriente | nutrient_id, food_source_id, amount_nullable, unit, nutrient_form, derivation, uncertainty |
| Intake / Ingesta | intake_id, pseudonymous_id, observed_at, timezone, food_source_id, grams_consumed, estimation_method, product_category, completeness |
| Reference / Referencia | reference_id, nutrient_id, type, value, unit, applicable_population, applicable_sources, source_url, publication_version, reviewed_at |
| Comparison / Comparación | comparison_id, intake_window, nutrient_id, total_or_partial, reference_id, reference_percent_nullable, missing_item_count, interpretation |
| Intervention / Intervención | intervention_id, hypothesis_id, components, dose, duration, adherence_definition, co_interventions, authorization |
| Outcome / Resultado | endpoint_id, definition, unit, denominator, timepoint, procedure, assessor, missingness, baseline_link |
| Evidence / Evidencia | record_id, date_logged, hypothesis_id, claim, source, population, design, counterevidence, limitations, competing_explanations, falsification_threshold, disposition, next_test, supersedes |
| Amendment / Enmienda | event_id, actor, timestamp, reason, previous_record_id, replacement_record_id, version |

Translations share identifiers and numeric values; they do not create duplicate nutrient entries. / Las traducciones comparten identificadores y valores; no generan nutrientes duplicados.

## 7. Evidence boundaries / Límites de evidencia

Maintain distinct evidence families: composition; dietary observation; human intervention; laboratory/animal mechanism; traditional practice; implementation/function. / Mantener familias separadas: composición; observación dietética; intervención humana; mecanismo experimental/animal; práctica tradicional; implementación/función.

Proposed permitted claims: estimated nutrient intake; documented intake change; observed task performance; study-specific outcomes within its population and design. / Afirmaciones propuestas permitidas: ingesta estimada; cambio documentado de ingesta; ejecución observada; resultados específicos de un estudio dentro de su población y diseño.

Prohibited inference rules: composition → clinical efficacy; laboratory concentration → recommended oral dose; observational association → proven causation; symptom change → cancer cure. These are governance requirements of this proposed module. / Reglas inferenciales prohibidas: composición → eficacia clínica; concentración experimental → dosis oral recomendada; asociación observacional → causalidad demostrada; cambio de síntomas → curación del cáncer. Son requisitos de gobernanza de este módulo propuesto.

No universal superfood score is defined. Any future ranking must disclose its nutrient basis, serving basis, objective, and condition-specific constraints. / No se define una puntuación universal de superalimentos. Toda clasificación futura debe revelar su base nutricional, porción, objetivo y restricciones clínicas.

## 8. Demonstration and acceptance checks / Demostración y criterios de aceptación

Synthetic arithmetic only: a fictitious nutrient value of 20 mg/100 g with 150 g consumed gives 30 mg. If an applicable fictitious planning target is 60 mg, display 50% of target, not 50% deficient. No real food or clinical recommendation is represented. / Ejemplo exclusivamente sintético: 20 mg/100 g y consumo de 150 g producen 30 mg. Con una meta ficticia aplicable de 60 mg, mostrar 50% de la meta, no 50% de deficiencia. No representa un alimento real ni una recomendación clínica.

Acceptance criteria / Criterios:

- The synthetic calculation returns 30 mg; missing nutrients produce a partial total. / El cálculo sintético devuelve 30 mg; los ausentes producen un total parcial.
- A missing serving weight blocks gram-dependent conversion. / La ausencia del peso bloquea la conversión dependiente de gramos.
- Raw and cooked foods remain distinct source matches. / Alimentos crudos y cocidos conservan vínculos separados.
- Incompatible nutrient forms or units block comparison. / Formas o unidades incompatibles bloquean la comparación.
- Below-AI intake displays indeterminate adequacy; no deficiency diagnosis. / Ingesta inferior a AI muestra adecuación indeterminada, sin diagnóstico.
- Clinical targets never silently overwrite general references. / Las metas clínicas no sobrescriben silenciosamente referencias generales.
- English/Spanish views retain identical calculations and evidence status. / Ambas vistas conservan cálculos y estados de evidencia idénticos.
- Corrections append a superseding record; originals remain available. / Las correcciones agregan registros; los originales permanecen disponibles.

These checks are specified, not executed against an application. / Estos criterios están especificados; no se han ejecutado en una aplicación.

## 9. Testing the integration / Evaluación de la integración

EN: Preregister a bounded comparison between the integrated module and a simpler intake logger. Define a primary outcome, timeframe, burden, fidelity, missingness rules, confounding controls, and a decision threshold before observation. Evaluate nutrient-calculation accuracy separately from patient benefit. Preserve endpoint identity and denominators. Lack of incremental benefit should trigger simplification or revision of the tested integration, not rejection of every component.

ES: Prerregistrar una comparación delimitada entre el módulo integrado y un registro de ingesta más sencillo. Definir desenlace principal, plazo, carga, fidelidad, reglas de datos ausentes, control de confusión y umbral decisorio antes de observar resultados. Evaluar precisión de cálculos separadamente del beneficio al paciente. Conservar identidad de desenlaces y denominadores. La falta de beneficio incremental debe activar simplificación o revisión de la integración evaluada, no rechazo de todos sus componentes.

## 10. Sources and provenance / Fuentes y procedencia

Framework mapping: user-developed project context and the present conversation; this is an assistant-drafted proposed specification, not evidence of external validation. / Mapeo del marco: contexto del proyecto del usuario y esta conversación; especificación propuesta redactada por el asistente, sin validación externa implícita.

[1] U.S. Department of Agriculture. FoodData Central: Data documentation. https://fdc.nal.usda.gov/data-documentation/

[2] U.S. Department of Agriculture. FoodData Central: Foundation Foods documentation. https://fdc.nal.usda.gov/Foundation_Foods_Documentation/

[3] National Institutes of Health, Office of Dietary Supplements. Nutrient recommendations and databases. https://ods.od.nih.gov/HealthInformation/nutrientrecommendations/

[4] Institute of Medicine. (2000). Dietary Reference Intakes: Applications in Dietary Assessment. Chapter 3: Using Dietary Reference Intakes for nutrient assessment of individuals. National Academies Press. https://www.nationalacademies.org/read/9956/chapter/8

Sources checked November 2, 2026. Historical examples in older DRI publications must not supply current numeric reference tables. No numeric DRI table or verified USDA food dataset is bundled here. / Fuentes consultadas el 2 de noviembre de 2026. Los ejemplos históricos de publicaciones antiguas no deben utilizarse como tablas numéricas actuales. Este documento no incluye tablas numéricas DRI ni un conjunto de alimentos USDA verificado.
