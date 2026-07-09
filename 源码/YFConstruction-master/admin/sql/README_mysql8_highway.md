# MySQL 8 初始化顺序

数据库账号按本机配置使用 `root/root`。

```powershell
mysql -uroot -proot < .\00_mysql8_create_databases.sql
mysql -uroot -proot zhgd_build < .\zhgd_build.sql
mysql -uroot -proot zhgd_nacos < .\zhgd_nacos.sql
mysql -uroot -proot zhgd_job < .\zhgd_job.sql
mysql -uroot -proot zhgd_seata < .\zhgd_seata.sql
mysql -uroot -proot < .\20_highway_maintenance_increment.sql
mysql -uroot -proot < .\30_highway_frontend_menu.sql
```

`20_highway_maintenance_increment.sql` 新增公路养护核心链路表和演示数据：

- 视频组和监控位：`b_video_group*`
- AIBOX设备、算法、原始消息：`b_aibox*`
- 报警事件和归档：`b_alarm_event*`
- 养护工单、日志、逾期告警：`b_workorder*`
- 大屏汇总数据：`b_dashboard_metric_snapshot`、`b_command_screen_event`
- 道路病害、养护设备、人员安全、环境监测、隐患排查等支撑表

仓库原始目录为 `admin/sql`；若文档或沟通中写作 `admin/aql`，以本目录为准。

`30_highway_frontend_menu.sql` 新增前端动态菜单和角色授权：

- 一级菜单：`公路养护管控`
- 页面：`指挥大屏`、`视频组管理`、`报警中心`、`养护工单中心`
- 按管理、养护处理、监管监督、只读演示四类角色划分按钮权限
