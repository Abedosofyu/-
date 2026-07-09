# 公路养护智慧综合管控平台

本项目基于原智慧工地基座二次开发，当前业务聚焦“AIBox报警接入 -> 报警中心 -> 养护工单流转 -> 首页/大屏实时展示”的最后一公里闭环。

## 技术栈

- 后端：Java 17、Spring Boot/Spring Cloud、Nacos、MyBatis-Plus
- 数据库：MySQL 8.x，默认本机账号 `root/root`
- 缓存/中间件：Redis、RabbitMQ、XXL-JOB、Seata，按本机现有环境适配
- 前端：Vue2、Element UI、ECharts

## 目录说明

```text
admin/               后端微服务工程
  gateway/           统一网关，默认 8443
  authorization/     登录鉴权
  admin/             用户、部门、角色权限
  build/             公路养护业务后台
  datarecept/        AIBox HTTP/WebSocket 数据接收
  sql/               MySQL8 初始化与增量脚本
  aql/               兼容说明，实际脚本仍在 sql/
front/               Vue2 管理端
文档/                改造方案、业务逻辑、AIBox接入与部署说明
```

## 数据库初始化

进入 `admin/sql` 后按顺序执行：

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

`31` 必须最后执行，用于屏蔽原基座无关功能，仅保留公路养护管控和精简系统管理。

## AIBox 接入

AIBox 侧主动访问平台地址，推荐走网关或 Nginx 统一入口：

```text
HTTP报警:   http://服务器IP或域名:端口/datarecept/aibox/alarm
HTTP心跳:   http://服务器IP或域名:端口/datarecept/aibox/heartbeat
WebSocket: ws://服务器IP或域名:端口/datarecept/aibox/ws?device_id=AOX-H01-001
```

使用 HTTPS 时 WebSocket 需改为 `wss://`。Nginx 代理 WebSocket 时必须透传 `Upgrade`、`Connection` 头，并设置较长超时时间。

## 工单与权限

工单流转：

```text
AIBox报警/监管手动提单 -> 自动/手动形成工单 -> 养护端接单 -> 整改提交 -> 监管端审核 -> 闭环归档
```

权限分级：

- 管理端：公路养护全部页面、配置和按钮权限。
- 监管/监督端：报警误报、手动提单、工单审核、工单关闭、AIBox配置、首页管理。
- 养护处理端：工单接单、整改提交、报警误报，不具备手动提单和审核关闭权限。
- 只读/演示端：仅查看页面。

后端已对关键动作做按钮权限校验，并对工单租户、项目、养护部门范围做校验，避免仅靠前端隐藏按钮。

## 启动与构建

后端编译：

```powershell
cd admin
mvn -pl build -am -DskipTests compile
mvn -pl datarecept -am -DskipTests compile
```

前端构建：

```powershell
cd front
npm install
npm run build
```

常用本地端口：

- 前端：`http://127.0.0.1:8449`
- 网关：`http://127.0.0.1:8443`
- AIBox接收服务：通过网关访问 `/datarecept/aibox/**`

## 当前交付范围

- 首页改造为公路养护指挥大屏，展示历史 AIBox 报警、实时报警、实时上线视频组和快捷视频组转播。
- 公路养护管控包含视频组管理、报警中心、养护工单中心、接入链接配置、首页管理。
- 系统管理已收敛为员工部门、角色权限、AIBOX接入设置、首页大屏设置。
- 前端屏蔽通用网络错误弹框，避免大屏轮询或 AIBox链路短暂波动影响值守界面。
