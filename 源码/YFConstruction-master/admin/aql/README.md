# 数据库脚本位置说明

当前仓库原始数据库目录是 `admin/sql`，不是 `admin/aql`。

本目录仅作为路径兼容说明，实际可执行脚本请使用：

- `../sql/00_mysql8_create_databases.sql`
- `../sql/zhgd_build.sql`
- `../sql/zhgd_nacos.sql`
- `../sql/zhgd_job.sql`
- `../sql/zhgd_seata.sql`
- `../sql/20_highway_maintenance_increment.sql`
- `../sql/30_highway_frontend_menu.sql`
- `../sql/32_highway_real_config_and_home_menu.sql`
- `../sql/31_highway_frontend_scope_only.sql`

`31_highway_frontend_scope_only.sql` 必须在 `32_highway_real_config_and_home_menu.sql` 之后执行，这样精简后的系统管理可以保留 AIBOX 接入设置和首页大屏设置。
