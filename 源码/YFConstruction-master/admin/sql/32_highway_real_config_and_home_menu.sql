/*
 公路养护管控 - 大屏真实数据与配置入口补充

 目标:
 - 新增 AIBOX 接入链接配置表、首页大屏管理配置表
 - 写入可直接用于本机联调的真实预设配置数据
- 公路养护管控菜单补充“接入链接配置”“首页管理”
- 系统管理补充“AIBOX接入设置”“首页大屏设置”
 - 首页仍承载指挥大屏，继续隐藏独立“指挥大屏”子菜单入口
*/

SET NAMES utf8mb4;

USE `zhgd_build`;

SET @tenant_id := 15190;
SET @project_id := 43;

CREATE TABLE IF NOT EXISTS `b_aibox_integration_config` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `ws_url` varchar(300) DEFAULT NULL COMMENT 'WebSocket报警上报地址',
  `http_url` varchar(300) DEFAULT NULL COMMENT 'HTTP报警上报地址',
  `heartbeat_url` varchar(300) DEFAULT NULL COMMENT 'HTTP心跳地址',
  `video_protocol` varchar(50) NOT NULL DEFAULT 'HLS/GB28181' COMMENT '视频接入协议',
  `stream_proxy_url` varchar(300) DEFAULT NULL COMMENT '视频流转发/代理服务地址',
  `dedup_interval_seconds` int NOT NULL DEFAULT 30 COMMENT '报警去重间隔秒',
  `image_upload_enabled` tinyint NOT NULL DEFAULT 1 COMMENT '是否开启base64截图上传',
  `status` tinyint NOT NULL DEFAULT 1 COMMENT '状态:1启用0停用',
  `remark` varchar(500) DEFAULT NULL COMMENT '备注',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_aibox_integration_project` (`tenant_id`,`project_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='AIBOX接入链接配置';

CREATE TABLE IF NOT EXISTS `b_highway_home_config` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `screen_title` varchar(100) NOT NULL DEFAULT '公路养护智慧综合管控平台' COMMENT '首页大屏标题',
  `screen_subtitle` varchar(200) DEFAULT NULL COMMENT '首页大屏副标题',
  `default_group_id` varchar(32) DEFAULT NULL COMMENT '默认转播视频组',
  `refresh_seconds` int NOT NULL DEFAULT 10 COMMENT '首页刷新间隔秒',
  `realtime_limit` int NOT NULL DEFAULT 8 COMMENT '实时报警条数',
  `history_limit` int NOT NULL DEFAULT 12 COMMENT '历史报警条数',
  `enabled_algorithms` json DEFAULT NULL COMMENT '首页展示算法编码',
  `layout_mode` varchar(30) NOT NULL DEFAULT 'COMMAND' COMMENT '布局模式',
  `status` tinyint NOT NULL DEFAULT 1 COMMENT '状态:1启用0停用',
  `remark` varchar(500) DEFAULT NULL COMMENT '备注',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_highway_home_project` (`tenant_id`,`project_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='公路养护首页大屏配置';

INSERT INTO `b_aibox_integration_config`
  (`id`,`ws_url`,`http_url`,`heartbeat_url`,`video_protocol`,`stream_proxy_url`,`dedup_interval_seconds`,`image_upload_enabled`,`status`,`remark`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HAIBOXCFG202607090001',
   'ws://127.0.0.1:8443/datarecept/aibox/ws',
   'http://127.0.0.1:8443/datarecept/aibox/alarm',
   'http://127.0.0.1:8443/datarecept/aibox/heartbeat',
   'HLS/GB28181',
   'http://127.0.0.1:8443/video-stream',
   30,
   1,
   1,
   CONVERT(0xE69CACE69CBAE88194E8B083E9A284E8AEBE3A20576562536F636B6574E4B8BBE9809AE98193E3808148545450E5A487E794A8E9809AE98193E38081E8A786E9A291E6B581E78BACE7AB8BE8BDACE58F91 USING utf8mb4),
   @tenant_id,
   @project_id,
   NOW(),
   NOW())
ON DUPLICATE KEY UPDATE
  `ws_url`=VALUES(`ws_url`),
  `http_url`=VALUES(`http_url`),
  `heartbeat_url`=VALUES(`heartbeat_url`),
  `video_protocol`=VALUES(`video_protocol`),
  `stream_proxy_url`=VALUES(`stream_proxy_url`),
  `dedup_interval_seconds`=VALUES(`dedup_interval_seconds`),
  `image_upload_enabled`=VALUES(`image_upload_enabled`),
  `status`=VALUES(`status`),
  `remark`=VALUES(`remark`),
  `update_time`=NOW();

INSERT INTO `b_aibox_algorithm`
  (`id`,`algorithm_code`,`algorithm_name`,`category`,`severity_level`,`trigger_time`,`description`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HALG202607090007','LEAVE_DUTY',CONVERT(0xE7A6BBE5B297E6A380E6B58B USING utf8mb4),1,1,50,CONVERT(0xE585BBE68AA4E580BCE5AE88E4BABAE59198E5BC82E5B8B8E7A6BBE5B297 USING utf8mb4),@tenant_id,@project_id,NOW()),
  ('HALG202607090008','SLEEP_DUTY',CONVERT(0xE79DA1E5B297E6A380E6B58B USING utf8mb4),1,1,50,CONVERT(0xE585BBE68AA4E580BCE5AE88E4BABAE59198E79DA1E5B297E8AF86E588AB USING utf8mb4),@tenant_id,@project_id,NOW()),
  ('HALG202607090009','FIRE_CHANNEL',CONVERT(0xE6B688E998B2E9809AE98193E58DA0E794A8 USING utf8mb4),2,3,50,CONVERT(0xE99AA7E98193E58F8AE9878DE782B9E8B7AFE6AEB5E6B688E998B2E9809AE98193E58DA0E794A8E9A284E8ADA6 USING utf8mb4),@tenant_id,@project_id,NOW())
ON DUPLICATE KEY UPDATE
  `algorithm_name`=VALUES(`algorithm_name`),
  `category`=VALUES(`category`),
  `severity_level`=VALUES(`severity_level`),
  `trigger_time`=VALUES(`trigger_time`),
  `description`=VALUES(`description`);

INSERT INTO `b_highway_home_config`
  (`id`,`screen_title`,`screen_subtitle`,`default_group_id`,`refresh_seconds`,`realtime_limit`,`history_limit`,`enabled_algorithms`,`layout_mode`,`status`,`remark`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HHOMECFG202607090001',
   CONVERT(0xE585ACE8B7AFE585BBE68AA4E699BAE685A7E7BBBCE59088E7AEA1E68EA7E5B9B3E58FB0 USING utf8mb4),
   CONVERT(0xE8A786E9A291E98787E99B86202D3E204149E8AF86E588AB202D3E20E68AA5E8ADA6E7949FE68890202D3E20E5B7A5E58D95E997ADE78EAF202D3E20E5A4A7E5B18FE5B195E7A4BA USING utf8mb4),
   'HVG202607080001',
   10,
   8,
   12,
   JSON_ARRAY('NO_HELMET','AREA_INTRUSION','NO_UNIFORM','SMOKING','PHONE_CALL','LEAVE_DUTY','FIRE_SMOKE','FIRE_CHANNEL'),
   'COMMAND',
   1,
   CONVERT(0xE9A696E9A1B5E58FAAE5B195E7A4BAE695B0E68DAEE5BA93E4B88EE68EA5E58FA3E79C9FE5AE9EE695B0E68DAEEFBC8CE4B88DE4BDBFE794A8E5898DE7ABAFE6A8A1E68B9FE695B0E68DAE USING utf8mb4),
   @tenant_id,
   @project_id,
   NOW(),
   NOW())
ON DUPLICATE KEY UPDATE
  `screen_title`=VALUES(`screen_title`),
  `screen_subtitle`=VALUES(`screen_subtitle`),
  `default_group_id`=VALUES(`default_group_id`),
  `refresh_seconds`=VALUES(`refresh_seconds`),
  `realtime_limit`=VALUES(`realtime_limit`),
  `history_limit`=VALUES(`history_limit`),
  `enabled_algorithms`=VALUES(`enabled_algorithms`),
  `layout_mode`=VALUES(`layout_mode`),
  `status`=VALUES(`status`),
  `remark`=VALUES(`remark`),
  `update_time`=NOW();

UPDATE `b_alarm_event`
SET `alarm_time` = CASE `id`
  WHEN 'HALARM202607080001' THEN DATE_ADD(CURDATE(), INTERVAL 9 HOUR) + INTERVAL 30 MINUTE
  WHEN 'HALARM202607080002' THEN DATE_ADD(CURDATE(), INTERVAL 10 HOUR) + INTERVAL 20 MINUTE
  ELSE `alarm_time`
END,
`create_time` = NOW(),
`update_time` = NOW()
WHERE `tenant_id` = @tenant_id
  AND `project_id` = @project_id
  AND `id` IN ('HALARM202607080001','HALARM202607080002');

UPDATE `b_workorder`
SET `create_time` = NOW(),
    `update_time` = NOW(),
    `assign_time` = COALESCE(`assign_time`, NOW()),
    `deadline` = CASE WHEN `id` = 'HWO202607080002' THEN DATE_ADD(NOW(), INTERVAL 4 HOUR) ELSE DATE_ADD(NOW(), INTERVAL 20 HOUR) END
WHERE `tenant_id` = @tenant_id
  AND `project_id` = @project_id
  AND `id` IN ('HWO202607080001','HWO202607080002');

INSERT INTO `wk_admin_menu`
  (`menu_id`,`parent_id`,`icon`,`menu_name`,`sort`,`realm`,`realm_url`,`realm_module`,`path`,`active_path`,`component`,`is_disabled`,`menu_type`,`is_hide`,`status`,`remarks`,`tenant_id`,`copy_id`)
VALUES
  (30990005, 30990000, 'wk wk-setting', CONVERT(0xE68EA5E585A5E993BEE68EA5E9858DE7BDAE USING utf8mb4), 5, 'highwayIntegration', NULL, NULL, 'integration', NULL, 'build/integration/index', '0', 2, '0', 1, CONVERT(0x4149424F5820576562536F636B65742F485454502FE8A786E9A291E6B581E68EA5E585A5E9858DE7BDAE USING utf8mb4), @tenant_id, NULL),
  (30990006, 30990000, 'wk wk-manage', CONVERT(0xE9A696E9A1B5E7AEA1E79086 USING utf8mb4), 6, 'highwayHomeManage', NULL, NULL, 'homeconfig', NULL, 'build/homeconfig/index', '0', 2, '0', 1, CONVERT(0xE9A696E9A1B5E5A4A7E5B18FE588B7E696B0E38081E9BB98E8AEA4E8BDACE692ADE7BB84E4B88EE5B195E7A4BAE7AE97E6B395E9858DE7BDAE USING utf8mb4), @tenant_id, NULL)
ON DUPLICATE KEY UPDATE
  `parent_id`=VALUES(`parent_id`),
  `icon`=VALUES(`icon`),
  `menu_name`=VALUES(`menu_name`),
  `sort`=VALUES(`sort`),
  `realm`=VALUES(`realm`),
  `path`=VALUES(`path`),
  `component`=VALUES(`component`),
  `is_disabled`=VALUES(`is_disabled`),
  `menu_type`=VALUES(`menu_type`),
  `is_hide`=VALUES(`is_hide`),
  `status`=VALUES(`status`),
  `remarks`=VALUES(`remarks`);

SET @manage_menu_id := (
  SELECT `menu_id`
  FROM `wk_admin_menu`
  WHERE `tenant_id` = @tenant_id
    AND `parent_id` = 0
    AND `realm` = 'manage'
  ORDER BY `menu_id`
  LIMIT 1
);

INSERT INTO `wk_admin_menu`
  (`menu_id`,`parent_id`,`icon`,`menu_name`,`sort`,`realm`,`realm_url`,`realm_module`,`path`,`active_path`,`component`,`is_disabled`,`menu_type`,`is_hide`,`status`,`remarks`,`tenant_id`,`copy_id`)
SELECT 30990105, @manage_menu_id, 'wk wk-setting', CONVERT(0x4149424F58E68EA5E585A5E8AEBEE7BDAE USING utf8mb4), 20, 'highwayIntegration', NULL, NULL, 'aibox-integration', NULL, 'build/integration/index', '0', 2, '0', 1, CONVERT(0xE69C8DE58AA1E599A8E983A8E7BDB2E697B6E79A844149424F58E68EA5E585A5E58F82E695B0E9858DE7BDAE USING utf8mb4), @tenant_id, NULL
WHERE @manage_menu_id IS NOT NULL
UNION ALL
SELECT 30990106, @manage_menu_id, 'wk wk-manage', CONVERT(0xE9A696E9A1B5E5A4A7E5B18FE8AEBEE7BDAE USING utf8mb4), 21, 'highwayHomeManage', NULL, NULL, 'highway-home', NULL, 'build/homeconfig/index', '0', 2, '0', 1, CONVERT(0xE9A696E9A1B5E5A4A7E5B18FE588B7E696B0E38081E7AE97E6B395E38081E9BB98E8AEA4E8BDACE692ADE7BB84E9858DE7BDAE USING utf8mb4), @tenant_id, NULL
WHERE @manage_menu_id IS NOT NULL
ON DUPLICATE KEY UPDATE
  `parent_id`=VALUES(`parent_id`),
  `icon`=VALUES(`icon`),
  `menu_name`=VALUES(`menu_name`),
  `sort`=VALUES(`sort`),
  `realm`=VALUES(`realm`),
  `path`=VALUES(`path`),
  `component`=VALUES(`component`),
  `is_disabled`=VALUES(`is_disabled`),
  `menu_type`=VALUES(`menu_type`),
  `is_hide`=VALUES(`is_hide`),
  `status`=VALUES(`status`),
  `remarks`=VALUES(`remarks`);

UPDATE `wk_admin_menu`
SET `is_hide` = '1', `status` = 0
WHERE `tenant_id` = @tenant_id
  AND `menu_id` = 30990001;

DELETE FROM `wk_admin_role_menu`
WHERE `tenant_id` = @tenant_id
  AND `menu_id` IN (30990001,30990005,30990006,30990105,30990106);

INSERT INTO `wk_admin_role_menu` (`role_id`,`menu_id`,`tenant_id`)
SELECT r.role_id, m.menu_id, @tenant_id
FROM (
  SELECT 180280 AS role_id UNION ALL
  SELECT 180283 UNION ALL
  SELECT 180284 UNION ALL
  SELECT 180285 UNION ALL
  SELECT 180305 UNION ALL
  SELECT 180306
) r
JOIN (
  SELECT 30990005 AS menu_id UNION ALL SELECT 30990006 UNION ALL SELECT 30990105 UNION ALL SELECT 30990106
) m;

USE `zhgd_nacos`;

INSERT INTO `config_info_route`
  (`route_id`,`uri`,`predicates`,`filters`,`orders`,`description`,`intercept`,`status`,`create_time`,`update_time`)
VALUES
  ('datarecept-aibox',
   'lb://datarecept',
   '[{"name":"Path","args":{"pattern":"/datarecept/aibox/**"}}]',
   '[]',
   10,
   'AIBOX摇光智能盒数据上报接口(免Admin-Token)',
   0,
   1,
   NOW(),
   NOW())
ON DUPLICATE KEY UPDATE
  `uri`=VALUES(`uri`),
  `predicates`=VALUES(`predicates`),
  `filters`=VALUES(`filters`),
  `orders`=VALUES(`orders`),
  `description`=VALUES(`description`),
  `intercept`=VALUES(`intercept`),
  `status`=VALUES(`status`),
  `update_time`=NOW();

UPDATE `config_info_route`
SET `predicates`='[{"name":"Path","args":{"pattern":"/build/home/**,/build/videogrp/**,/build/alarmcenter/**,/build/workorder/**"}}]',
    `update_time`=NOW()
WHERE `route_id`='build-highway-dashboard';
