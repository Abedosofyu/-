/*
 公路养护平台前端功能收敛脚本

 目标:
 - Vue2 后台仅保留“公路养护管控”和“系统管理”两棵菜单树
 - 其他菜单隐藏并禁用，同时从角色菜单授权中移除

 使用:
 - 先执行 30_highway_frontend_menu.sql，确保公路养护菜单已写入
 - 再执行本脚本
*/

SET NAMES utf8mb4;
USE `zhgd_build`;

SET @tenant_id := 15190;

DROP TEMPORARY TABLE IF EXISTS `tmp_allowed_highway_menu`;
CREATE TEMPORARY TABLE `tmp_allowed_highway_menu` (
  `menu_id` int unsigned NOT NULL PRIMARY KEY
) ENGINE=Memory;

INSERT INTO `tmp_allowed_highway_menu` (`menu_id`)
WITH RECURSIVE `allowed` AS (
  SELECT `menu_id`
  FROM `wk_admin_menu`
  WHERE `tenant_id` = @tenant_id
    AND `parent_id` = 0
    AND (`realm` IN ('highway','manage') OR `menu_name` IN ('公路养护管控','系统管理'))
  UNION ALL
  SELECT m.`menu_id`
  FROM `wk_admin_menu` m
  INNER JOIN `allowed` a ON m.`parent_id` = a.`menu_id`
  WHERE m.`tenant_id` = @tenant_id
)
SELECT DISTINCT `menu_id`
FROM `allowed`;

-- 首页已经承载指挥大屏，公路养护管控下不再保留独立“指挥大屏”子菜单入口。
DELETE FROM `tmp_allowed_highway_menu`
WHERE `menu_id` = 30990001;

UPDATE `wk_admin_menu`
SET `is_hide` = '1', `status` = 0
WHERE `tenant_id` = @tenant_id
  AND `menu_id` NOT IN (SELECT `menu_id` FROM `tmp_allowed_highway_menu`);

UPDATE `wk_admin_menu`
SET `is_hide` = '0', `status` = 1
WHERE `tenant_id` = @tenant_id
  AND `menu_id` IN (SELECT `menu_id` FROM `tmp_allowed_highway_menu`);

DELETE FROM `wk_admin_role_menu`
WHERE `tenant_id` = @tenant_id
  AND `menu_id` NOT IN (SELECT `menu_id` FROM `tmp_allowed_highway_menu`);

DROP TEMPORARY TABLE IF EXISTS `tmp_allowed_highway_menu`;
