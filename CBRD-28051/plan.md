# CBRD-28051 plan — reject user tables whose fixed-length part alone exceeds one page

Base: origin/develop 7bfcaf7c8c (OOS merged via #7990). Worktree: ~/gh/cb/CBRD-28051.

## A. Schema lower-bound check (CREATE / ADD / MODIFY / CHANGE / UNDER / LIKE)
- Where: `update_class` (src/object/schema_manager.c), after `flatten_template` + `flatten_subclasses`
  and before `install_new_representation` (which flushes instances / transfers disk structures).
  Check the class's flat template and every subclass's `new_` template.
- Lower bound (MVCC user class, all variable values NULL), same formula as heap write check:
  `OR_MVCC_MAX_HEADER_SIZE + OR_VAR_TABLE_SIZE_INTERNAL(n_var, OR_SHORT_SIZE) + OR_BOUND_BIT_BYTES(n_fixed)
   + Σ tp_domain_disk_size(fixed)` (no DB_ATT_ALIGN rounding → no false reject at boundary).
- Reject only when `new_min > limit && new_min > old_min` (old_min from the installed class attributes)
  so ADD INDEX / DROP COLUMN on an already-oversized legacy table stay allowed.
- Skip: non-SM_CLASS_CT (VCLASS) and system classes (`sm_check_system_class_by_name`).
- Limit: `heap_get_maxslotted_reclength` (client API; cached once per process).
- Error: new `ER_SM_FIXED_PART_EXCEEDS_MAX_RECORD_SIZE` (-1425) with DDL wording.

## B. Existing-row check on ADD COLUMN (FORCE_INLINE)
- Where: execute_schema.c `PT_ADD_ATTR_MTHD`, after `dbt_finish_class`.
- If the class or any class under it has an instance attribute with `SM_ATTFLAG_OOS_FORCE_INLINE`,
  run `do_check_rows_fit_in_hierarchy` (server check-only relayout, PR #8416). On failure roll back to
  `UNIQUE_SAVEPOINT_ADD_ATTR_MTHD`. Error is the existing write-time -1397.

## Tests
- SQL TC (cubrid-testcases tc/pr-<N>): CREATE, ADD, MODIFY, CHANGE, UNDER, LIKE, boundary (16236 accepted /
  16240 rejected), many BIGINT columns, legacy-oversized table (can't create without old build → covered
  by "new_min <= old_min" logic via DROP COLUMN/ADD INDEX on table at bound), FORCE_INLINE ADD COLUMN (rows
  big, default big, fixed add), non-FORCE_INLINE control.

## Reviewer decisions (defaults chosen without waiting)
1. New error code -1425 for DDL-time rejection.
2. ADD COLUMN row check reports the existing write-time -1397 (same as MODIFY/CHANGE FORCE_INLINE).
3. Relax rule "reject only if new min grows past the limit" for legacy oversized tables.
4. ADD COLUMN row scan only when the hierarchy has a FORCE_INLINE column (no cost otherwise).
