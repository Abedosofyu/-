# MySQL 8 初始化顺序

数据库账号按本机配置使用 `root/root`。

```powershell
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot < 00_mysql8_create_databases.sql"
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot zhgd_build < zhgd_build.sql"
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot zhgd_nacos < zhgd_nacos.sql"
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot zhgd_job < zhgd_job.sql"
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot zhgd_seata < zhgd_seata.sql"
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot < 20_highway_maintenance_increment.sql"
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot < 30_highway_frontend_menu.sql"
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot < 32_highway_real_config_and_home_menu.sql"
cmd /c "mysql --default-character-set=utf8mb4 -uroot -proot < 31_highway_frontend_scope_only.sql"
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
- 手动提单按钮：`highway:workorder:manual`，仅管理端与监管/监督端授权

`31_highway_frontend_scope_only.sql` 将 Vue2 后台功能收敛为：

- `公路养护管控`
- 精简后的 `系统管理`

系统管理仅保留：

- 员工与部门管理
- 角色权限管理
- AIBOX接入设置
- 首页大屏设置

首页已经承载指挥大屏，独立的“指挥大屏”子菜单入口会被隐藏。

`32_highway_real_config_and_home_menu.sql` 补齐服务器部署和真实接入所需配置：

- `b_aibox_integration_config`：AIBOX HTTP/WebSocket/心跳/视频流配置
- `b_highway_home_config`：首页大屏标题、刷新频率、算法展示范围
- 公路养护菜单：`接入链接配置`、`首页管理`
- 系统管理菜单：`AIBOX接入设置`、`首页大屏设置`
- 网关路由：`/datarecept/aibox/**`，`intercept=0`，用于 AIBOX 免 `Admin-Token` 主动上报

服务器部署时，AIBOX 侧应主动访问公网 Gateway 或 Nginx 地址：

```text
HTTP报警: http://服务器IP或域名:端口/datarecept/aibox/alarm
HTTP心跳: http://服务器IP或域名:端口/datarecept/aibox/heartbeat
WebSocket: ws://服务器IP或域名:端口/datarecept/aibox/ws?device_id=AOX-H01-001
```

如果使用 HTTPS，WebSocket 地址必须改为 `wss://`。Nginx 代理 `/datarecept/aibox/` 时必须保留 `Upgrade`、`Connection` 头并设置较长超时时间。
