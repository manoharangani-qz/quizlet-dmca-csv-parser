-- Replace the set IDs in the array below with your actual IDs
WITH set_ids AS (
    SELECT set_id FROM `compact-sylph-785.manohar.ascend_learning_reported_sets`
),

-- Check presence in quizzes_latest (source of truth from Spanner)
in_quizzes_latest AS (
  SELECT id AS set_id, creatorID AS user_id, last_modified
  FROM `compact-sylph-785.sets_and_terms.quizzes_latest`
  WHERE id IN (SELECT set_id FROM `compact-sylph-785.manohar.ascend_learning_reported_sets`)
),

-- Check presence in set_attributes (explicitly excludes deleted sets)
in_set_attributes AS (
  SELECT set_id, creator_id AS user_id
  FROM `compact-sylph-785.q.set_attributes`
  WHERE set_id IN (SELECT set_id FROM `compact-sylph-785.manohar.ascend_learning_reported_sets`)
),

-- DMCA strike count per user, computed from admin_actions
strikes_per_user AS (
  SELECT
    a.model_owner_id AS user_id,
    COUNT(DISTINCT DATE(a.timestamp)) AS strike_count
  FROM `compact-sylph-785.mysql.admin_actions` a
  JOIN `compact-sylph-785.mysql.users` u
    ON a.model_owner_id = u.id
    AND u.is_deleted = 0
  JOIN `compact-sylph-785.sets_and_terms.quizzes_latest` q
    ON a.model_id = q.id
    AND q.is_deleted IS TRUE -- set is deleted
  WHERE a.model_type = 1 -- sets only
    AND a.action = 'delete'
    AND a.category = 'dmca'
  GROUP BY 1
)

SELECT
  r.*,
  CASE
    WHEN ql.set_id IS NULL THEN 'DELETED (not in quizzes_latest)'
    WHEN sa.set_id IS NULL AND ql.set_id IS NOT NULL THEN 'POSSIBLY DELETED or pre-9/22/2015 or custom MCQ'
    ELSE 'ACTIVE'
  END AS status,
  ql.last_modified,
  u.id AS user_id,
  u.username,
  u.is_deleted,          -- user deleted status (soft-delete flag)
  sp.strike_count,
  sn.total_strikes,
  sn.strikes_before_deletion
FROM set_ids s
JOIN `compact-sylph-785.manohar.ascend_learning_reported_sets` r USING (set_id)
LEFT JOIN in_quizzes_latest ql USING (set_id)
LEFT JOIN in_set_attributes sa USING (set_id)
LEFT JOIN `compact-sylph-785.mysql_ext.users` u ON u.id = COALESCE(ql.user_id, sa.user_id)
LEFT JOIN `compact-sylph-785.snapshots.repeat_dmca_offenders_snapshot` as sn ON sn.user_id = u.id
LEFT JOIN strikes_per_user sp ON sp.user_id = u.id
ORDER BY status, s.set_id;
