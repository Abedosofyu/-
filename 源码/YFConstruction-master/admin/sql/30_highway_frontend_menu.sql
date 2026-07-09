/*
 公路养护智慧综合管控平台 - 前端菜单与角色权限

 依赖:
 - 先执行 00_mysql8_create_databases.sql、zhgd_build.sql、20_highway_maintenance_increment.sql
 - 业务租户: 15190

 授权分级:
 - 管理/租户管理员/项目端管理员: 全部页面与处置按钮
 - 编辑: 页面 + 报警误报 + 工单接单/整改
 - 监管平台角色/监督管理人员/监督人员: 页面 + 报警误报 + 手动提单 + 工单审核/关闭
 - 只读/演示/项目管理/项目手机端: 页面只读
*/

SET NAMES utf8mb4;
USE `zhgd_build`;

SET @tenant_id := 15190;

INSERT INTO `wk_admin_menu`
  (`menu_id`,`parent_id`,`icon`,`menu_name`,`sort`,`realm`,`realm_url`,`realm_module`,`path`,`active_path`,`component`,`is_disabled`,`menu_type`,`is_hide`,`status`,`remarks`,`tenant_id`,`copy_id`)
VALUES
  (30990000, 0, 'wk wk-workbench', '公路养护管控', 5, 'highway', NULL, NULL, '/highway', NULL, 'layout/CommonLayou', '0', 1, '0', 1, '公路养护智慧综合管控平台', @tenant_id, NULL),
  (30990001, 30990000, 'wk wk-dashboard', '指挥大屏', 1, 'highwayDashboard', NULL, NULL, 'dashboard', NULL, 'build/dashboard/CommandDashboard', '0', 2, '0', 1, '大屏信息展示', @tenant_id, NULL),
  (30990002, 30990000, 'wk wk-monitor', '视频组管理', 2, 'highwayVideoGroup', NULL, NULL, 'videogrp', NULL, 'build/videogrp/index', '0', 2, '0', 1, '视频组、监控位、AIBOX与养护部门关系', @tenant_id, NULL),
  (30990003, 30990000, 'wk wk-bell', '报警中心', 3, 'highwayAlarmCenter', NULL, NULL, 'alarmcenter', NULL, 'build/alarmcenter/index', '0', 2, '0', 1, 'AI报警事件集中处置', @tenant_id, NULL),
  (30990004, 30990000, 'wk wk-task', '养护工单中心', 4, 'highwayWorkorder', NULL, NULL, 'workorder', NULL, 'build/workorder/index', '0', 2, '0', 1, '工单流转一站式处理', @tenant_id, NULL),
  (30990011, 30990004, '', '工单接单', 1, 'highway:workorder:accept', '/build/workorder/accept,/build/workorder/workorderAccept', NULL, '', NULL, '', '0', 3, '0', 1, '养护班组接单确认', @tenant_id, NULL),
  (30990012, 30990004, '', '整改提交', 2, 'highway:workorder:rectify', '/build/workorder/rectify,/build/workorder/workorderRectify', NULL, '', NULL, '', '0', 3, '0', 1, '养护班组提交整改结果', @tenant_id, NULL),
  (30990013, 30990004, '', '工单审核', 3, 'highway:workorder:audit', '/build/workorder/audit,/build/workorder/workorderAudit', NULL, '', NULL, '', '0', 3, '0', 1, '监管部门审核整改结果', @tenant_id, NULL),
  (30990014, 30990004, '', '工单关闭', 4, 'highway:workorder:close', '/build/workorder/close,/build/workorder/workorderClose', NULL, '', NULL, '', '0', 3, '0', 1, '监管部门关闭工单', @tenant_id, NULL),
  (30990015, 30990003, '', '报警误报', 1, 'highway:alarm:false', '/build/alarmcenter/falseAlarm', NULL, '', NULL, '', '0', 3, '0', 1, '报警事件误报归档', @tenant_id, NULL),
  (30990016, 30990004, '', '手动提单', 5, 'highway:workorder:manual', '/build/workorder/manualCreate,/build/workorder/manual,/build/workorder/workorderManualCreate', NULL, '', NULL, '', '0', 3, '0', 1, '监管端手动提起养护工单', @tenant_id, NULL)
ON DUPLICATE KEY UPDATE
  `parent_id`=VALUES(`parent_id`),
  `icon`=VALUES(`icon`),
  `menu_name`=VALUES(`menu_name`),
  `sort`=VALUES(`sort`),
  `realm`=VALUES(`realm`),
  `realm_url`=VALUES(`realm_url`),
  `path`=VALUES(`path`),
  `active_path`=VALUES(`active_path`),
  `component`=VALUES(`component`),
  `is_disabled`=VALUES(`is_disabled`),
  `menu_type`=VALUES(`menu_type`),
  `is_hide`=VALUES(`is_hide`),
  `status`=VALUES(`status`),
  `remarks`=VALUES(`remarks`),
  `tenant_id`=VALUES(`tenant_id`);

DELETE FROM `wk_admin_role_menu`
WHERE `tenant_id` = @tenant_id
  AND `menu_id` IN (30990000,30990001,30990002,30990003,30990004,30990011,30990012,30990013,30990014,30990015,30990016);

-- 管理端: 全部权限
INSERT INTO `wk_admin_role_menu` (`role_id`,`menu_id`,`tenant_id`)
SELECT r.role_id, m.menu_id, @tenant_id
FROM (
  SELECT 180280 AS role_id UNION ALL
  SELECT 180283 UNION ALL
  SELECT 180284
) r
JOIN (
  SELECT 30990000 AS menu_id UNION ALL SELECT 30990001 UNION ALL SELECT 30990002 UNION ALL SELECT 30990003 UNION ALL SELECT 30990004 UNION ALL
  SELECT 30990011 UNION ALL SELECT 30990012 UNION ALL SELECT 30990013 UNION ALL SELECT 30990014 UNION ALL SELECT 30990015 UNION ALL SELECT 30990016
) m;

-- 养护处理端: 可看页面，可确认接单与提交整改，可标记误报
INSERT INTO `wk_admin_role_menu` (`role_id`,`menu_id`,`tenant_id`)
SELECT r.role_id, m.menu_id, @tenant_id
FROM (
  SELECT 180281 AS role_id
) r
JOIN (
  SELECT 30990000 AS menu_id UNION ALL SELECT 30990001 UNION ALL SELECT 30990002 UNION ALL SELECT 30990003 UNION ALL SELECT 30990004 UNION ALL
  SELECT 30990011 UNION ALL SELECT 30990012 UNION ALL SELECT 30990015
) m;

-- 监管/监督端: 可看页面，可手动提单，可审核、关闭工单，可标记误报
INSERT INTO `wk_admin_role_menu` (`role_id`,`menu_id`,`tenant_id`)
SELECT r.role_id, m.menu_id, @tenant_id
FROM (
  SELECT 180285 AS role_id UNION ALL
  SELECT 180305 UNION ALL
  SELECT 180306
) r
JOIN (
  SELECT 30990000 AS menu_id UNION ALL SELECT 30990001 UNION ALL SELECT 30990002 UNION ALL SELECT 30990003 UNION ALL SELECT 30990004 UNION ALL
  SELECT 30990013 UNION ALL SELECT 30990014 UNION ALL SELECT 30990015 UNION ALL SELECT 30990016
) m;

-- 只读/演示端: 仅页面查看
INSERT INTO `wk_admin_role_menu` (`role_id`,`menu_id`,`tenant_id`)
SELECT r.role_id, m.menu_id, @tenant_id
FROM (
  SELECT 180282 AS role_id UNION ALL
  SELECT 180314 UNION ALL
  SELECT 180315 UNION ALL
  SELECT 180316
) r
JOIN (
  SELECT 30990000 AS menu_id UNION ALL SELECT 30990001 UNION ALL SELECT 30990002 UNION ALL SELECT 30990003 UNION ALL SELECT 30990004
) m;
