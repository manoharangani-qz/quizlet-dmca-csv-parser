-- Source of set IDs to check
WITH set_ids AS (
  SELECT set_id
  FROM `compact-sylph-785.manohar.ascend_dmca_reported_set_ids`
),

-- Check presence in quizzes_latest (source of truth from Spanner)
in_quizzes_latest AS (
  SELECT id AS set_id
  FROM `compact-sylph-785.sets_and_terms.quizzes_latest`
  WHERE id IN (SELECT set_id FROM set_ids)
),

-- Check presence in set_attributes (explicitly excludes deleted sets)
in_set_attributes AS (
  SELECT set_id
  FROM `compact-sylph-785.q.set_attributes`
  WHERE set_id IN (SELECT set_id FROM set_ids)
)

SELECT
  s.set_id,
  CASE WHEN ql.set_id IS NOT NULL THEN 'YES' ELSE 'NO' END AS in_quizzes_latest,
  CASE WHEN sa.set_id IS NOT NULL THEN 'YES' ELSE 'NO' END AS in_set_attributes,
  CASE
    WHEN ql.set_id IS NULL THEN 'DELETED (not in quizzes_latest)'
    WHEN sa.set_id IS NULL AND ql.set_id IS NOT NULL THEN 'POSSIBLY DELETED or pre-9/22/2015 or custom MCQ'
    ELSE 'ACTIVE'
  END AS status
FROM set_ids s
LEFT JOIN in_quizzes_latest ql USING (set_id)
LEFT JOIN in_set_attributes sa USING (set_id)
ORDER BY status, s.set_id
