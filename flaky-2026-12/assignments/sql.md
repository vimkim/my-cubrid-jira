# Assignment: sql

Read ../BRIEF.md first. Your TCs (13):

- `sql` `sql/_14_mysql_compatibility_2/_01_string_functions/cases/_016_insert.sql` (fails=11, prs=7, flaky_groups=1)
- `sql` `sql/_05_plcsql/_01_testspec/_06_authorization/cases/07_permission_with_recursive.sql` (fails=6, prs=6, flaky_groups=3)
- `sql` `sql/_05_plcsql/_01_testspec/_06_authorization/cases/12_db_stored_procedure_view_permission.sql` (fails=6, prs=6, flaky_groups=3)
- `sql` `sql/_06_manipulation/_01_select/_001_inner_join/cases/1061.sql` (fails=6, prs=6, flaky_groups=3)
- `sql` `sql/_06_manipulation/_01_select/_002_outer_join/cases/1009.sql` (fails=6, prs=6, flaky_groups=3)
- `sql` `sql/_14_mysql_compatibility_2/_01_string_functions/cases/_017_md5.sql` (fails=7, prs=5, flaky_groups=1)
- `sql` `sql/_05_plcsql/_01_testspec/_05_bug_fix/cbrd-27927/cases/cbrd_27927.sql` (fails=5, prs=5, flaky_groups=2)
- `sql` `sql/_14_mysql_compatibility_2/_01_string_functions/cases/_018_space.sql` (fails=5, prs=4, flaky_groups=1)
- `sql` `sql/_14_mysql_compatibility_2/_01_string_functions/cases/_019_elt.sql` (fails=5, prs=4, flaky_groups=1)
- `sql` `sql/_36_guava/cbrd_26401/cases/invisible_plcsql.sql` (fails=3, prs=3, flaky_groups=2)
- `sql` `sql/_05_plcsql/_01_testspec/_02_declaration/_09_percent_type/cases/24_error_viewtable_percent_type_parameter.sql` (fails=2, prs=2, flaky_groups=1)
- `sql` `sql/_05_plcsql/_01_testspec/_06_authorization/cases/01_normal_grant_revoke.sql` (fails=2, prs=2, flaky_groups=2)
- `sql` `sql/_36_guava/cbrd_26431/cases/cbrd_26431.sql` (fails=2, prs=2, flaky_groups=1)

Hints (from the snapshot, unverified):
- 07_permission_with_recursive, 12_db_stored_procedure_view_permission, 1061, 1009, cbrd_27927, 01_normal_grant_revoke failed on the same PR set (8860/8785/8754/8707/8514/7374). Check whether one CI-run-level cause explains all.
- _016_insert, _017_md5, _018_space, _019_elt failed on the same PR set. Same check.
- invisible_plcsql and cbrd_26431 share PRs 8755/7374.
Still one draft per TC; record shared cause in relates_with.
