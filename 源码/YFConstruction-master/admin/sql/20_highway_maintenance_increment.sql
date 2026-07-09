/*
 公路养护智慧综合管控平台 - MySQL 8.x 增量库表与演示数据

 核心链路:
 视频组 -> AIBOX识别 -> 报警事件 -> 养护工单 -> 大屏汇总展示

 约定:
 - 业务主库: zhgd_build
 - 网关/Nacos库: zhgd_nacos
 - 定时任务库: zhgd_job
 - 新业务表统一 b_ 前缀，并包含 tenant_id / project_id，适配基座项目级数据隔离
*/

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

USE `zhgd_build`;

CREATE TABLE IF NOT EXISTS `b_video_group_config` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `total_groups` int NOT NULL DEFAULT 30 COMMENT '监控组总数',
  `group_size` int NOT NULL DEFAULT 3 COMMENT '每组监控位数量',
  `effective_date` date NOT NULL COMMENT '生效日期',
  `description` varchar(500) DEFAULT NULL COMMENT '配置说明',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_project_effective` (`tenant_id`,`project_id`,`effective_date`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='视频组动态配置';

CREATE TABLE IF NOT EXISTS `b_video_group` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `group_name` varchar(100) NOT NULL COMMENT '视频组名称',
  `group_no` int NOT NULL COMMENT '视频组编号',
  `group_size` int NOT NULL DEFAULT 3 COMMENT '每组监控位数量',
  `road_section` varchar(100) DEFAULT NULL COMMENT '养护路段',
  `stake_start` varchar(50) DEFAULT NULL COMMENT '起点桩号',
  `stake_end` varchar(50) DEFAULT NULL COMMENT '终点桩号',
  `dept_id` int NOT NULL COMMENT '关联养护部门ID',
  `dept_name` varchar(100) DEFAULT NULL COMMENT '关联养护部门名称',
  `status` int NOT NULL DEFAULT 1 COMMENT '状态: 1启用/0禁用',
  `description` varchar(500) DEFAULT NULL COMMENT '描述',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_user_id` bigint DEFAULT NULL COMMENT '创建人',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_group_no_tenant_project` (`group_no`,`tenant_id`,`project_id`),
  KEY `idx_group_project` (`tenant_id`,`project_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='视频监控组定义';

CREATE TABLE IF NOT EXISTS `b_video_group_camera` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `group_id` varchar(32) NOT NULL COMMENT '视频组ID',
  `camera_id` varchar(64) NOT NULL COMMENT '监控位ID',
  `camera_name` varchar(100) DEFAULT NULL COMMENT '监控位名称',
  `camera_type` int NOT NULL DEFAULT 1 COMMENT '类型: 1固定/2移动/3车载',
  `position_desc` varchar(200) DEFAULT NULL COMMENT '位置描述',
  `stream_url` varchar(500) DEFAULT NULL COMMENT '视频流URL',
  `sort_order` int NOT NULL DEFAULT 0 COMMENT '组内排序',
  `status` int NOT NULL DEFAULT 1 COMMENT '状态: 1在线/0离线/2故障',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  KEY `idx_group_id` (`group_id`),
  KEY `idx_camera_id` (`camera_id`),
  KEY `idx_camera_project` (`tenant_id`,`project_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='视频组与监控位关联';

CREATE TABLE IF NOT EXISTS `b_video_group_dept` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `group_id` varchar(32) NOT NULL COMMENT '视频组ID',
  `group_no` int NOT NULL COMMENT '视频组编号',
  `dept_id` int NOT NULL COMMENT '工单派发部门ID',
  `dept_name` varchar(100) DEFAULT NULL COMMENT '工单派发部门名称',
  `audit_dept_id` int NOT NULL COMMENT '审核监管部门ID',
  `audit_dept_name` varchar(100) DEFAULT NULL COMMENT '审核监管部门名称',
  `priority` int NOT NULL DEFAULT 2 COMMENT '默认优先级',
  `deadline_hours` int NOT NULL DEFAULT 24 COMMENT '默认整改时限(小时)',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_group_dept` (`group_id`,`dept_id`,`tenant_id`,`project_id`),
  KEY `idx_dept_project` (`tenant_id`,`project_id`,`dept_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='视频组与养护部门关联';

CREATE TABLE IF NOT EXISTS `b_aibox_device` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `device_name` varchar(100) NOT NULL COMMENT '设备名称',
  `device_model` varchar(50) NOT NULL DEFAULT 'AOX-H01' COMMENT '设备型号',
  `serial_no` varchar(50) DEFAULT NULL COMMENT '序列号',
  `ip_address` varchar(50) NOT NULL COMMENT '设备IP',
  `port` int NOT NULL DEFAULT 80 COMMENT '端口',
  `report_mode` int NOT NULL DEFAULT 1 COMMENT '上报方式: 1WebSocket/2HTTP',
  `report_url` varchar(200) DEFAULT NULL COMMENT '上报URL',
  `algorithm_mode` int NOT NULL DEFAULT 2 COMMENT '算法模式: 1消防应急/2安全生产',
  `status` int NOT NULL DEFAULT 1 COMMENT '状态: 1在线/0离线/2维护',
  `group_id` varchar(32) DEFAULT NULL COMMENT '关联视频组ID',
  `last_heartbeat_time` datetime DEFAULT NULL COMMENT '最后心跳时间',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_aibox_serial_project` (`serial_no`,`tenant_id`,`project_id`),
  KEY `idx_group_id` (`group_id`),
  KEY `idx_aibox_project` (`tenant_id`,`project_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='AIBOX摇光智能盒设备';

CREATE TABLE IF NOT EXISTS `b_aibox_algorithm` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `algorithm_code` varchar(50) NOT NULL COMMENT '算法编码',
  `algorithm_name` varchar(100) NOT NULL COMMENT '算法名称',
  `category` int NOT NULL COMMENT '类别: 1安全生产/2消防应急',
  `severity_level` int NOT NULL DEFAULT 2 COMMENT '默认严重等级',
  `trigger_time` int NOT NULL DEFAULT 50 COMMENT '触发时间(秒)',
  `description` varchar(500) DEFAULT NULL COMMENT '算法描述',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_algorithm_code` (`algorithm_code`,`tenant_id`,`project_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='AI违规识别算法配置';

CREATE TABLE IF NOT EXISTS `b_aibox_raw_message` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `device_id` varchar(32) NOT NULL COMMENT 'AIBOX设备ID',
  `message_type` varchar(30) NOT NULL COMMENT '消息类型: alarm/heartbeat/video',
  `payload` json DEFAULT NULL COMMENT '原始JSON',
  `receive_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '接收时间',
  `process_status` int NOT NULL DEFAULT 0 COMMENT '处理状态: 0待处理/1成功/2失败',
  `error_message` varchar(500) DEFAULT NULL COMMENT '错误信息',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  PRIMARY KEY (`id`),
  KEY `idx_raw_device_time` (`device_id`,`receive_time`),
  KEY `idx_raw_project` (`tenant_id`,`project_id`,`process_status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='AIBOX原始上报消息';

CREATE TABLE IF NOT EXISTS `b_alarm_event` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `event_code` varchar(50) NOT NULL COMMENT '事件编码',
  `group_id` varchar(32) NOT NULL COMMENT '视频组ID',
  `group_no` int NOT NULL COMMENT '视频组编号',
  `camera_id` varchar(64) NOT NULL COMMENT '监控位ID',
  `aibox_id` varchar(32) NOT NULL COMMENT 'AIBOX设备ID',
  `algorithm_code` varchar(50) NOT NULL COMMENT '算法编码',
  `algorithm_name` varchar(100) DEFAULT NULL COMMENT '算法名称',
  `severity_level` int NOT NULL COMMENT '严重等级',
  `alarm_time` datetime NOT NULL COMMENT '报警时间',
  `alarm_image` varchar(1000) DEFAULT NULL COMMENT '报警截图',
  `alarm_video` varchar(1000) DEFAULT NULL COMMENT '报警视频片段',
  `location_desc` varchar(200) DEFAULT NULL COMMENT '位置描述',
  `detect_area` varchar(500) DEFAULT NULL COMMENT '检测区域',
  `confidence` decimal(5,2) DEFAULT NULL COMMENT '置信度',
  `status` int NOT NULL DEFAULT 0 COMMENT '状态: 0待处理/1已生成工单/2整改中/3待审核/4已关闭/5误报',
  `workorder_id` varchar(32) DEFAULT NULL COMMENT '关联工单ID',
  `dept_id` int DEFAULT NULL COMMENT '推送部门ID',
  `handle_result` varchar(500) DEFAULT NULL COMMENT '处理结果',
  `handle_time` datetime DEFAULT NULL COMMENT '处理时间',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_event_code_project` (`event_code`,`tenant_id`,`project_id`),
  KEY `idx_group_id` (`group_id`),
  KEY `idx_status` (`status`),
  KEY `idx_alarm_time` (`alarm_time`),
  KEY `idx_algorithm` (`algorithm_code`),
  KEY `idx_event_project` (`tenant_id`,`project_id`,`severity_level`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='AI违规识别报警事件';

CREATE TABLE IF NOT EXISTS `b_alarm_event_history` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `event_id` varchar(32) NOT NULL COMMENT '原事件ID',
  `event_code` varchar(50) NOT NULL COMMENT '事件编码',
  `workorder_id` varchar(32) DEFAULT NULL COMMENT '关联工单ID',
  `algorithm_code` varchar(50) NOT NULL COMMENT '算法编码',
  `severity_level` int NOT NULL COMMENT '严重等级',
  `alarm_time` datetime NOT NULL COMMENT '报警时间',
  `status` int NOT NULL COMMENT '归档前状态',
  `archive_reason` varchar(200) DEFAULT NULL COMMENT '归档原因',
  `archive_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '归档时间',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  PRIMARY KEY (`id`),
  KEY `idx_event_id` (`event_id`),
  KEY `idx_archive_project` (`tenant_id`,`project_id`,`archive_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='报警事件历史归档';

CREATE TABLE IF NOT EXISTS `b_workorder` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `order_code` varchar(50) NOT NULL COMMENT '工单编号',
  `order_type` int NOT NULL DEFAULT 1 COMMENT '工单类型',
  `source_type` int NOT NULL DEFAULT 1 COMMENT '来源',
  `alarm_event_id` varchar(32) DEFAULT NULL COMMENT '关联报警事件ID',
  `group_id` varchar(32) NOT NULL COMMENT '视频组ID',
  `group_no` int NOT NULL COMMENT '视频组编号',
  `title` varchar(200) NOT NULL COMMENT '标题',
  `description` varchar(2000) DEFAULT NULL COMMENT '描述',
  `severity_level` int NOT NULL COMMENT '严重等级',
  `images` varchar(2000) DEFAULT NULL COMMENT '证据图片',
  `video_url` varchar(500) DEFAULT NULL COMMENT '证据视频',
  `location_desc` varchar(200) DEFAULT NULL COMMENT '位置描述',
  `algorithm_name` varchar(100) DEFAULT NULL COMMENT '触发算法名称',
  `status` int NOT NULL DEFAULT 0 COMMENT '状态: 0待派发/1已派发/2整改中/3待审核/4审核通过/5审核驳回/6已关闭',
  `assign_dept_id` int NOT NULL COMMENT '派发部门ID',
  `assign_dept_name` varchar(100) DEFAULT NULL COMMENT '派发部门名称',
  `assign_user_id` bigint DEFAULT NULL COMMENT '责任人ID',
  `assign_user_name` varchar(50) DEFAULT NULL COMMENT '责任人名称',
  `assign_time` datetime DEFAULT NULL COMMENT '派发时间',
  `rectify_dept_id` int DEFAULT NULL COMMENT '整改部门ID',
  `rectify_user_id` bigint DEFAULT NULL COMMENT '整改人ID',
  `rectify_user_name` varchar(50) DEFAULT NULL COMMENT '整改人',
  `rectify_desc` varchar(2000) DEFAULT NULL COMMENT '整改说明',
  `rectify_images` varchar(2000) DEFAULT NULL COMMENT '整改图片',
  `rectify_time` datetime DEFAULT NULL COMMENT '整改提交时间',
  `audit_dept_id` int DEFAULT NULL COMMENT '审核部门ID',
  `audit_user_id` bigint DEFAULT NULL COMMENT '审核人ID',
  `audit_user_name` varchar(50) DEFAULT NULL COMMENT '审核人',
  `audit_result` int DEFAULT NULL COMMENT '审核结果',
  `audit_opinion` varchar(500) DEFAULT NULL COMMENT '审核意见',
  `audit_time` datetime DEFAULT NULL COMMENT '审核时间',
  `close_time` datetime DEFAULT NULL COMMENT '关闭时间',
  `deadline` datetime DEFAULT NULL COMMENT '整改期限',
  `is_overdue` int NOT NULL DEFAULT 0 COMMENT '是否逾期',
  `overdue_days` int DEFAULT NULL COMMENT '逾期天数',
  `priority` int NOT NULL DEFAULT 2 COMMENT '优先级',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_order_code` (`order_code`,`tenant_id`),
  KEY `idx_status` (`status`),
  KEY `idx_assign_dept` (`assign_dept_id`),
  KEY `idx_group` (`group_id`),
  KEY `idx_alarm_event` (`alarm_event_id`),
  KEY `idx_create_time` (`create_time`),
  KEY `idx_workorder_project` (`tenant_id`,`project_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='养护工单主表';

CREATE TABLE IF NOT EXISTS `b_workorder_log` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `order_id` varchar(32) NOT NULL COMMENT '工单ID',
  `action_type` int NOT NULL COMMENT '操作类型',
  `action_desc` varchar(500) DEFAULT NULL COMMENT '操作描述',
  `operator_id` bigint NOT NULL COMMENT '操作人ID',
  `operator_name` varchar(50) DEFAULT NULL COMMENT '操作人',
  `operator_dept` varchar(100) DEFAULT NULL COMMENT '操作部门',
  `operate_time` datetime NOT NULL COMMENT '操作时间',
  `remark` varchar(500) DEFAULT NULL COMMENT '备注',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  PRIMARY KEY (`id`),
  KEY `idx_order_id` (`order_id`),
  KEY `idx_log_project` (`tenant_id`,`project_id`,`operate_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='工单流转日志';

CREATE TABLE IF NOT EXISTS `b_workorder_overdue_alarm` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `order_id` varchar(32) NOT NULL COMMENT '工单ID',
  `alarm_type` int NOT NULL COMMENT '告警类型',
  `alarm_level` int NOT NULL COMMENT '告警等级',
  `notify_type` int NOT NULL DEFAULT 1 COMMENT '通知方式',
  `notify_target` varchar(200) DEFAULT NULL COMMENT '通知目标',
  `notify_status` int NOT NULL DEFAULT 0 COMMENT '通知状态',
  `notify_time` datetime DEFAULT NULL COMMENT '通知时间',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_order_id` (`order_id`),
  KEY `idx_overdue_project` (`tenant_id`,`project_id`,`alarm_level`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='工单逾期告警';

CREATE TABLE IF NOT EXISTS `b_road_defect` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `defect_code` varchar(50) NOT NULL COMMENT '病害编号',
  `defect_type` int NOT NULL COMMENT '病害类型',
  `severity_level` int NOT NULL COMMENT '等级',
  `source_type` int NOT NULL COMMENT '来源: 1AI巡检车/2无人机/3人工上报',
  `road_section` varchar(100) DEFAULT NULL COMMENT '路段',
  `stake_no` varchar(50) DEFAULT NULL COMMENT '桩号',
  `direction` varchar(50) DEFAULT NULL COMMENT '方位',
  `longitude` decimal(10,6) DEFAULT NULL COMMENT '经度',
  `latitude` decimal(10,6) DEFAULT NULL COMMENT '纬度',
  `length_m` decimal(10,2) DEFAULT NULL COMMENT '长度',
  `area_m2` decimal(10,2) DEFAULT NULL COMMENT '面积',
  `images` varchar(2000) DEFAULT NULL COMMENT '图片',
  `suggestion` varchar(500) DEFAULT NULL COMMENT '处置建议',
  `status` int NOT NULL DEFAULT 0 COMMENT '状态',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_defect_code_project` (`defect_code`,`tenant_id`,`project_id`),
  KEY `idx_defect_project` (`tenant_id`,`project_id`,`status`,`severity_level`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='道路病害数据';

CREATE TABLE IF NOT EXISTS `b_equipment_archive` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `assets_id` varchar(32) DEFAULT NULL COMMENT '关联设备资产ID',
  `equipment_name` varchar(100) NOT NULL COMMENT '设备名称',
  `equipment_model` varchar(50) NOT NULL COMMENT '型号',
  `serial_no` varchar(50) NOT NULL COMMENT '编号',
  `category` int NOT NULL COMMENT '类别',
  `purchase_date` date DEFAULT NULL COMMENT '采购日期',
  `manufacturer` varchar(100) DEFAULT NULL COMMENT '制造厂商',
  `operator_id` bigint DEFAULT NULL COMMENT '操作人ID',
  `operator_name` varchar(50) DEFAULT NULL COMMENT '操作人',
  `status` int NOT NULL DEFAULT 0 COMMENT '状态',
  `current_position` varchar(200) DEFAULT NULL COMMENT '当前位置',
  `gps_device_id` varchar(64) DEFAULT NULL COMMENT '定位设备ID',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_equipment_serial_project` (`serial_no`,`tenant_id`,`project_id`),
  KEY `idx_equipment_project` (`tenant_id`,`project_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='养护设备电子档案';

CREATE TABLE IF NOT EXISTS `b_equipment_fuel` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `equipment_id` varchar(32) NOT NULL COMMENT '设备ID',
  `fuel_time` datetime NOT NULL COMMENT '采集时间',
  `instant_fuel_lh` decimal(10,2) DEFAULT NULL COMMENT '瞬时油耗',
  `total_fuel_l` decimal(12,2) DEFAULT NULL COMMENT '累计油耗',
  `remaining_fuel_l` decimal(12,2) DEFAULT NULL COMMENT '剩余油量',
  `is_abnormal` int NOT NULL DEFAULT 0 COMMENT '是否异常',
  `abnormal_type` int DEFAULT NULL COMMENT '异常类型',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_fuel_equipment_time` (`equipment_id`,`fuel_time`),
  KEY `idx_fuel_project` (`tenant_id`,`project_id`,`is_abnormal`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='设备油耗数据';

CREATE TABLE IF NOT EXISTS `b_equipment_workhour` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `equipment_id` varchar(32) NOT NULL COMMENT '设备ID',
  `work_date` date NOT NULL COMMENT '作业日期',
  `effective_hours` decimal(8,2) NOT NULL DEFAULT 0 COMMENT '有效工时',
  `idle_hours` decimal(8,2) NOT NULL DEFAULT 0 COMMENT '怠速时长',
  `standby_hours` decimal(8,2) NOT NULL DEFAULT 0 COMMENT '闲置时长',
  `shift_count` decimal(8,2) NOT NULL DEFAULT 0 COMMENT '台班数',
  `utilization_rate` decimal(5,2) DEFAULT NULL COMMENT '利用率',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_equipment_work_date` (`equipment_id`,`work_date`,`tenant_id`,`project_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='设备工时台班';

CREATE TABLE IF NOT EXISTS `b_equipment_maintenance` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `equipment_id` varchar(32) NOT NULL COMMENT '设备ID',
  `maintenance_type` int NOT NULL COMMENT '维保类型',
  `trigger_type` int NOT NULL COMMENT '触发类型',
  `plan_time` datetime DEFAULT NULL COMMENT '计划时间',
  `finish_time` datetime DEFAULT NULL COMMENT '完成时间',
  `status` int NOT NULL DEFAULT 0 COMMENT '状态',
  `description` varchar(500) DEFAULT NULL COMMENT '说明',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_maintenance_project` (`tenant_id`,`project_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='设备维保记录';

CREATE TABLE IF NOT EXISTS `b_worker_profile` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `worker_name` varchar(50) NOT NULL COMMENT '姓名',
  `worker_no` varchar(50) NOT NULL COMMENT '人员编号',
  `team_name` varchar(100) DEFAULT NULL COMMENT '班组',
  `work_type` varchar(50) DEFAULT NULL COMMENT '工种',
  `phone` varchar(30) DEFAULT NULL COMMENT '电话',
  `face_image` varchar(500) DEFAULT NULL COMMENT '人脸照片',
  `certificate_no` varchar(100) DEFAULT NULL COMMENT '证件号',
  `certificate_expire_date` date DEFAULT NULL COMMENT '证件有效期',
  `status` int NOT NULL DEFAULT 1 COMMENT '状态',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_worker_no_project` (`worker_no`,`tenant_id`,`project_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='养护人员档案';

CREATE TABLE IF NOT EXISTS `b_worker_location` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `worker_id` varchar(32) NOT NULL COMMENT '人员ID',
  `device_id` varchar(64) DEFAULT NULL COMMENT '定位设备ID',
  `longitude` decimal(10,6) NOT NULL COMMENT '经度',
  `latitude` decimal(10,6) NOT NULL COMMENT '纬度',
  `location_desc` varchar(200) DEFAULT NULL COMMENT '位置描述',
  `online_status` int NOT NULL DEFAULT 1 COMMENT '在线状态',
  `report_time` datetime NOT NULL COMMENT '上报时间',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  PRIMARY KEY (`id`),
  KEY `idx_worker_location` (`worker_id`,`report_time`),
  KEY `idx_worker_project` (`tenant_id`,`project_id`,`online_status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='养护人员定位';

CREATE TABLE IF NOT EXISTS `b_worker_violation` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `worker_id` varchar(32) DEFAULT NULL COMMENT '人员ID',
  `alarm_event_id` varchar(32) DEFAULT NULL COMMENT '报警事件ID',
  `violation_type` varchar(50) NOT NULL COMMENT '违规类型',
  `violation_name` varchar(100) NOT NULL COMMENT '违规名称',
  `severity_level` int NOT NULL COMMENT '严重等级',
  `evidence_image` varchar(1000) DEFAULT NULL COMMENT '证据图片',
  `occur_time` datetime NOT NULL COMMENT '发生时间',
  `status` int NOT NULL DEFAULT 0 COMMENT '状态',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_violation_project` (`tenant_id`,`project_id`,`occur_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='人员安全行为违规记录';

CREATE TABLE IF NOT EXISTS `b_sos_alarm` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `worker_id` varchar(32) NOT NULL COMMENT '人员ID',
  `device_id` varchar(64) DEFAULT NULL COMMENT '设备ID',
  `longitude` decimal(10,6) DEFAULT NULL COMMENT '经度',
  `latitude` decimal(10,6) DEFAULT NULL COMMENT '纬度',
  `location_desc` varchar(200) DEFAULT NULL COMMENT '位置描述',
  `alarm_time` datetime NOT NULL COMMENT '报警时间',
  `response_time` datetime DEFAULT NULL COMMENT '响应时间',
  `status` int NOT NULL DEFAULT 0 COMMENT '状态: 0待响应/1处理中/2已归档',
  `handle_result` varchar(500) DEFAULT NULL COMMENT '处置结果',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_sos_project` (`tenant_id`,`project_id`,`status`,`alarm_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='SOS一键报警';

CREATE TABLE IF NOT EXISTS `b_environment_station` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `station_name` varchar(100) NOT NULL COMMENT '站点名称',
  `station_no` varchar(50) NOT NULL COMMENT '站点编号',
  `longitude` decimal(10,6) DEFAULT NULL COMMENT '经度',
  `latitude` decimal(10,6) DEFAULT NULL COMMENT '纬度',
  `location_desc` varchar(200) DEFAULT NULL COMMENT '位置描述',
  `status` int NOT NULL DEFAULT 1 COMMENT '状态',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_env_station_no` (`station_no`,`tenant_id`,`project_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='环境监测站点';

CREATE TABLE IF NOT EXISTS `b_environment_data` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `station_id` varchar(32) NOT NULL COMMENT '站点ID',
  `pm25` decimal(10,2) DEFAULT NULL COMMENT 'PM2.5',
  `pm10` decimal(10,2) DEFAULT NULL COMMENT 'PM10',
  `tsp` decimal(10,2) DEFAULT NULL COMMENT 'TSP',
  `noise` decimal(10,2) DEFAULT NULL COMMENT '噪声',
  `temperature` decimal(10,2) DEFAULT NULL COMMENT '温度',
  `humidity` decimal(10,2) DEFAULT NULL COMMENT '湿度',
  `wind_speed` decimal(10,2) DEFAULT NULL COMMENT '风速',
  `wind_direction` varchar(20) DEFAULT NULL COMMENT '风向',
  `is_exceed` int NOT NULL DEFAULT 0 COMMENT '是否超标',
  `monitor_time` datetime NOT NULL COMMENT '监测时间',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  PRIMARY KEY (`id`),
  KEY `idx_env_station_time` (`station_id`,`monitor_time`),
  KEY `idx_env_project` (`tenant_id`,`project_id`,`is_exceed`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='环境监测数据';

CREATE TABLE IF NOT EXISTS `b_hazard_inspection` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `hazard_code` varchar(50) NOT NULL COMMENT '隐患编号',
  `hazard_type` int NOT NULL COMMENT '隐患类型',
  `severity_level` int NOT NULL COMMENT '等级',
  `description` varchar(1000) DEFAULT NULL COMMENT '描述',
  `images` varchar(2000) DEFAULT NULL COMMENT '图片',
  `location_desc` varchar(200) DEFAULT NULL COMMENT '位置',
  `status` int NOT NULL DEFAULT 0 COMMENT '状态',
  `workorder_id` varchar(32) DEFAULT NULL COMMENT '关联工单',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_hazard_code_project` (`hazard_code`,`tenant_id`,`project_id`),
  KEY `idx_hazard_project` (`tenant_id`,`project_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='现场隐患排查闭环';

CREATE TABLE IF NOT EXISTS `b_dashboard_metric_snapshot` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `snapshot_time` datetime NOT NULL COMMENT '快照时间',
  `safety_json` json DEFAULT NULL COMMENT '安全数据',
  `equipment_json` json DEFAULT NULL COMMENT '设备数据',
  `maintenance_json` json DEFAULT NULL COMMENT '养护数据',
  `environment_json` json DEFAULT NULL COMMENT '环境数据',
  `defect_json` json DEFAULT NULL COMMENT '路况病害数据',
  `alarm_json` json DEFAULT NULL COMMENT '报警概览',
  `workorder_json` json DEFAULT NULL COMMENT '工单概览',
  `video_group_json` json DEFAULT NULL COMMENT '视频组概览',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_snapshot_project` (`tenant_id`,`project_id`,`snapshot_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='指挥调度大屏指标快照';

CREATE TABLE IF NOT EXISTS `b_command_screen_event` (
  `id` varchar(32) NOT NULL COMMENT '主键',
  `event_type` varchar(50) NOT NULL COMMENT '事件类型',
  `event_level` int NOT NULL DEFAULT 1 COMMENT '事件等级',
  `business_id` varchar(32) DEFAULT NULL COMMENT '业务ID',
  `title` varchar(200) NOT NULL COMMENT '标题',
  `payload` json DEFAULT NULL COMMENT '推送内容',
  `push_status` int NOT NULL DEFAULT 0 COMMENT '推送状态',
  `push_time` datetime DEFAULT NULL COMMENT '推送时间',
  `tenant_id` int NOT NULL COMMENT '租户ID',
  `project_id` int NOT NULL COMMENT '项目ID',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_screen_event_project` (`tenant_id`,`project_id`,`event_type`,`push_status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='大屏实时事件推送缓冲';

-- 演示组织数据。若原基座部门表已导入，则补充公路养护部门。
INSERT INTO `wk_admin_dept` (`dept_id`,`pid`,`name`,`num`,`remark`,`tenant_type`,`tenant_id`,`status`,`effective_start_date`,`effective_end_date`)
VALUES
  (900001, 15190, '公路养护一班', 100, '公路养护演示部门', '50', 15190, '1', NULL, NULL),
  (900002, 15190, '公路养护二班', 90, '公路养护演示部门', '50', 15190, '1', NULL, NULL),
  (900003, 15190, '养护监管中心', 80, '工单审核与大屏调度', '50', 15190, '1', NULL, NULL)
ON DUPLICATE KEY UPDATE
  `name`=VALUES(`name`),
  `remark`=VALUES(`remark`),
  `status`=VALUES(`status`);

INSERT INTO `b_video_group_config` (`id`,`total_groups`,`group_size`,`effective_date`,`description`,`tenant_id`,`project_id`,`create_time`)
VALUES ('HMCFG202607080001', 30, 3, '2026-07-08', '默认30组、每组3路视频，适配公路养护大屏轮巡', 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `total_groups`=VALUES(`total_groups`),
  `group_size`=VALUES(`group_size`),
  `description`=VALUES(`description`);

INSERT INTO `b_video_group` (`id`,`group_name`,`group_no`,`group_size`,`road_section`,`stake_start`,`stake_end`,`dept_id`,`dept_name`,`status`,`description`,`tenant_id`,`project_id`,`create_user_id`,`create_time`,`update_time`)
VALUES
  ('HVG202607080001', 'K120路段第一监控组', 1, 3, 'G204养护示范段', 'K120+000', 'K122+000', 900001, '公路养护一班', 1, 'AIBOX报警自动派发到养护一班', 15190, 43, 14773, NOW(), NOW()),
  ('HVG202607080002', 'K122路段第二监控组', 2, 3, 'G204养护示范段', 'K122+000', 'K124+000', 900002, '公路养护二班', 1, 'AIBOX报警自动派发到养护二班', 15190, 43, 14773, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  `group_name`=VALUES(`group_name`),
  `dept_id`=VALUES(`dept_id`),
  `dept_name`=VALUES(`dept_name`),
  `status`=VALUES(`status`),
  `update_time`=NOW();

INSERT INTO `b_video_group_camera` (`id`,`group_id`,`camera_id`,`camera_name`,`camera_type`,`position_desc`,`stream_url`,`sort_order`,`status`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HVGC202607080001', 'HVG202607080001', 'CAM-HM-001', 'K120+300上行枪机', 1, 'K120+300上行作业区', 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8', 1, 1, 15190, 43, NOW(), NOW()),
  ('HVGC202607080002', 'HVG202607080001', 'CAM-HM-002', 'K120+900下行球机', 1, 'K120+900下行作业区', 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8', 2, 1, 15190, 43, NOW(), NOW()),
  ('HVGC202607080003', 'HVG202607080001', 'CAM-HM-003', 'K121+600车载视频', 3, 'K121+600巡检车', 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8', 3, 1, 15190, 43, NOW(), NOW()),
  ('HVGC202607080004', 'HVG202607080002', 'CAM-HM-004', 'K122+200上行枪机', 1, 'K122+200上行作业区', 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8', 1, 1, 15190, 43, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  `camera_name`=VALUES(`camera_name`),
  `stream_url`=VALUES(`stream_url`),
  `status`=VALUES(`status`),
  `update_time`=NOW();

INSERT INTO `b_video_group_dept` (`id`,`group_id`,`group_no`,`dept_id`,`dept_name`,`audit_dept_id`,`audit_dept_name`,`priority`,`deadline_hours`,`tenant_id`,`project_id`)
VALUES
  ('HVGDEPT202607080001', 'HVG202607080001', 1, 900001, '公路养护一班', 900003, '养护监管中心', 3, 24, 15190, 43),
  ('HVGDEPT202607080002', 'HVG202607080002', 2, 900002, '公路养护二班', 900003, '养护监管中心', 2, 24, 15190, 43)
ON DUPLICATE KEY UPDATE
  `audit_dept_id`=VALUES(`audit_dept_id`),
  `priority`=VALUES(`priority`),
  `deadline_hours`=VALUES(`deadline_hours`);

INSERT INTO `b_aibox_device` (`id`,`device_name`,`device_model`,`serial_no`,`ip_address`,`port`,`report_mode`,`report_url`,`algorithm_mode`,`status`,`group_id`,`last_heartbeat_time`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HAIBOX202607080001', 'AOX-H01-001 K120智能盒', 'AOX-H01', 'AOX-H01-001', '192.168.1.30', 80, 1, 'ws://127.0.0.1:8443/datarecept/aibox/ws', 2, 1, 'HVG202607080001', NOW(), 15190, 43, NOW(), NOW()),
  ('HAIBOX202607080002', 'AOX-H01-002 K122智能盒', 'AOX-H01-AD', 'AOX-H01-002', '192.168.1.31', 80, 2, 'http://127.0.0.1:8443/datarecept/aibox/alarm', 2, 1, 'HVG202607080002', NOW(), 15190, 43, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  `device_name`=VALUES(`device_name`),
  `report_url`=VALUES(`report_url`),
  `status`=VALUES(`status`),
  `last_heartbeat_time`=NOW(),
  `update_time`=NOW();

INSERT INTO `b_aibox_algorithm` (`id`,`algorithm_code`,`algorithm_name`,`category`,`severity_level`,`trigger_time`,`description`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HALG202607080001', 'NO_HELMET', '未戴安全帽', 1, 2, 50, '养护作业人员未佩戴安全帽', 15190, 43, NOW()),
  ('HALG202607080002', 'NO_UNIFORM', '未穿反光工服', 1, 2, 50, '养护作业人员未穿反光工服', 15190, 43, NOW()),
  ('HALG202607080003', 'SMOKING', '吸烟检测', 1, 2, 50, '养护作业区吸烟违规', 15190, 43, NOW()),
  ('HALG202607080004', 'PHONE_CALL', '打电话检测', 1, 1, 50, '作业期间打电话', 15190, 43, NOW()),
  ('HALG202607080005', 'AREA_INTRUSION', '区域入侵', 1, 3, 50, '非授权进入养护作业区', 15190, 43, NOW()),
  ('HALG202607080006', 'FIRE_SMOKE', '烟火检测', 2, 3, 50, '消防应急烟火检测', 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `algorithm_name`=VALUES(`algorithm_name`),
  `severity_level`=VALUES(`severity_level`),
  `description`=VALUES(`description`);

INSERT INTO `b_alarm_event` (`id`,`event_code`,`group_id`,`group_no`,`camera_id`,`aibox_id`,`algorithm_code`,`algorithm_name`,`severity_level`,`alarm_time`,`alarm_image`,`alarm_video`,`location_desc`,`detect_area`,`confidence`,`status`,`workorder_id`,`dept_id`,`handle_result`,`handle_time`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HALARM202607080001', 'AE202607080001', 'HVG202607080001', 1, 'CAM-HM-001', 'HAIBOX202607080001', 'NO_HELMET', '未戴安全帽', 2, '2026-07-08 09:30:00', '/upload/alarm/no_helmet_001.jpg', '/upload/alarm/no_helmet_001.mp4', 'K120+300上行作业区', '养护封闭区A', 95.50, 1, 'HWO202607080001', 900001, '已自动生成养护工单', '2026-07-08 09:31:00', 15190, 43, NOW(), NOW()),
  ('HALARM202607080002', 'AE202607080002', 'HVG202607080001', 1, 'CAM-HM-002', 'HAIBOX202607080001', 'AREA_INTRUSION', '区域入侵', 3, '2026-07-08 10:20:00', '/upload/alarm/intrusion_001.jpg', '/upload/alarm/intrusion_001.mp4', 'K120+900下行作业区', '养护封闭区B', 98.20, 1, 'HWO202607080002', 900001, '已自动生成紧急养护工单', '2026-07-08 10:21:00', 15190, 43, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  `status`=VALUES(`status`),
  `workorder_id`=VALUES(`workorder_id`),
  `handle_result`=VALUES(`handle_result`),
  `update_time`=NOW();

INSERT INTO `b_workorder` (`id`,`order_code`,`order_type`,`source_type`,`alarm_event_id`,`group_id`,`group_no`,`title`,`description`,`severity_level`,`images`,`video_url`,`location_desc`,`algorithm_name`,`status`,`assign_dept_id`,`assign_dept_name`,`assign_user_id`,`assign_user_name`,`assign_time`,`rectify_dept_id`,`rectify_user_id`,`rectify_user_name`,`rectify_desc`,`rectify_images`,`rectify_time`,`audit_dept_id`,`audit_user_id`,`audit_user_name`,`audit_result`,`audit_opinion`,`audit_time`,`close_time`,`deadline`,`is_overdue`,`overdue_days`,`priority`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HWO202607080001', 'WO20260708001', 1, 1, 'HALARM202607080001', 'HVG202607080001', 1, 'K120+300未戴安全帽整改工单', 'AIBOX识别到养护作业人员未佩戴安全帽，需现场整改并回传照片。', 2, '[\"/upload/alarm/no_helmet_001.jpg\"]', '/upload/alarm/no_helmet_001.mp4', 'K120+300上行作业区', '未戴安全帽', 2, 900001, '公路养护一班', 14773, '养护班长', '2026-07-08 09:31:00', 900001, 14773, '养护班长', '已完成安全帽佩戴复核，并对班组进行提醒。', '[\"/upload/rectify/no_helmet_001_done.jpg\"]', '2026-07-08 11:00:00', 900003, NULL, NULL, NULL, NULL, NULL, NULL, '2026-07-09 09:31:00', 0, 0, 3, 15190, 43, NOW(), NOW()),
  ('HWO202607080002', 'WO20260708002', 1, 1, 'HALARM202607080002', 'HVG202607080001', 1, 'K120+900区域入侵紧急工单', '检测到非授权人员进入养护封闭区，需立即处置并复核封闭设施。', 3, '[\"/upload/alarm/intrusion_001.jpg\"]', '/upload/alarm/intrusion_001.mp4', 'K120+900下行作业区', '区域入侵', 1, 900001, '公路养护一班', NULL, NULL, '2026-07-08 10:21:00', NULL, NULL, NULL, NULL, NULL, NULL, 900003, NULL, NULL, NULL, NULL, NULL, NULL, '2026-07-08 14:21:00', 0, 0, 4, 15190, 43, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  `status`=VALUES(`status`),
  `rectify_desc`=VALUES(`rectify_desc`),
  `deadline`=VALUES(`deadline`),
  `update_time`=NOW();

INSERT INTO `b_workorder_log` (`id`,`order_id`,`action_type`,`action_desc`,`operator_id`,`operator_name`,`operator_dept`,`operate_time`,`remark`,`tenant_id`,`project_id`)
VALUES
  ('HWOLOG202607080001', 'HWO202607080001', 1, '报警事件自动生成工单', 0, '系统', '平台', '2026-07-08 09:31:00', 'AIBOX自动触发', 15190, 43),
  ('HWOLOG202607080002', 'HWO202607080001', 3, '养护班长接单并开始整改', 14773, '养护班长', '公路养护一班', '2026-07-08 10:00:00', NULL, 15190, 43),
  ('HWOLOG202607080003', 'HWO202607080001', 4, '整改完成并提交审核', 14773, '养护班长', '公路养护一班', '2026-07-08 11:00:00', NULL, 15190, 43),
  ('HWOLOG202607080004', 'HWO202607080002', 1, '严重报警自动生成紧急工单', 0, '系统', '平台', '2026-07-08 10:21:00', '大屏同步弹窗', 15190, 43)
ON DUPLICATE KEY UPDATE
  `action_desc`=VALUES(`action_desc`),
  `operate_time`=VALUES(`operate_time`);

INSERT INTO `b_road_defect` (`id`,`defect_code`,`defect_type`,`severity_level`,`source_type`,`road_section`,`stake_no`,`direction`,`longitude`,`latitude`,`length_m`,`area_m2`,`images`,`suggestion`,`status`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HDEF202607080001', 'RD202607080001', 1, 2, 1, 'G204养护示范段', 'K121+200', '上行', 120.386997, 36.097972, 1.80, 2.60, '[\"/upload/defect/pothole_001.jpg\"]', '坑槽铣刨后热补修复', 0, 15190, 43, NOW(), NOW()),
  ('HDEF202607080002', 'RD202607080002', 2, 1, 3, 'G204养护示范段', 'K122+800', '下行', 120.389200, 36.098650, 8.50, 0.35, '[\"/upload/defect/crack_001.jpg\"]', '灌缝处理并纳入复查', 0, 15190, 43, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  `severity_level`=VALUES(`severity_level`),
  `status`=VALUES(`status`),
  `update_time`=NOW();

INSERT INTO `b_equipment_archive` (`id`,`assets_id`,`equipment_name`,`equipment_model`,`serial_no`,`category`,`purchase_date`,`manufacturer`,`operator_id`,`operator_name`,`status`,`current_position`,`gps_device_id`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HEQP202607080001', NULL, '清扫车01', 'QSC-18', 'HM-QSC-001', 1, '2024-03-01', '山东养护装备厂', 14773, '张工', 2, 'K120+500', 'GPS-HM-001', 15190, 43, NOW(), NOW()),
  ('HEQP202607080002', NULL, '防撞车01', 'FZC-12', 'HM-FZC-001', 2, '2024-05-01', '山东养护装备厂', 14773, '李工', 0, 'K121+000', 'GPS-HM-002', 15190, 43, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  `status`=VALUES(`status`),
  `current_position`=VALUES(`current_position`),
  `update_time`=NOW();

INSERT INTO `b_equipment_fuel` (`id`,`equipment_id`,`fuel_time`,`instant_fuel_lh`,`total_fuel_l`,`remaining_fuel_l`,`is_abnormal`,`abnormal_type`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HFUEL202607080001', 'HEQP202607080001', '2026-07-08 10:00:00', 12.50, 860.20, 76.30, 0, NULL, 15190, 43, NOW()),
  ('HFUEL202607080002', 'HEQP202607080002', '2026-07-08 10:00:00', 4.10, 430.00, 38.20, 1, 3, 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `instant_fuel_lh`=VALUES(`instant_fuel_lh`),
  `is_abnormal`=VALUES(`is_abnormal`);

INSERT INTO `b_equipment_workhour` (`id`,`equipment_id`,`work_date`,`effective_hours`,`idle_hours`,`standby_hours`,`shift_count`,`utilization_rate`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HWH202607080001', 'HEQP202607080001', '2026-07-08', 5.50, 0.80, 1.20, 0.70, 72.50, 15190, 43, NOW()),
  ('HWH202607080002', 'HEQP202607080002', '2026-07-08', 3.00, 1.50, 2.00, 0.50, 55.00, 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `effective_hours`=VALUES(`effective_hours`),
  `utilization_rate`=VALUES(`utilization_rate`);

INSERT INTO `b_worker_profile` (`id`,`worker_name`,`worker_no`,`team_name`,`work_type`,`phone`,`face_image`,`certificate_no`,`certificate_expire_date`,`status`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HWORKER202607080001', '王养护', 'HM-W-001', '公路养护一班', '安全员', '13800000001', '/upload/face/worker001.jpg', 'CERT-HM-001', '2027-07-08', 1, 15190, 43, NOW()),
  ('HWORKER202607080002', '李巡检', 'HM-W-002', '公路养护一班', '巡检员', '13800000002', '/upload/face/worker002.jpg', 'CERT-HM-002', '2027-07-08', 1, 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `worker_name`=VALUES(`worker_name`),
  `status`=VALUES(`status`);

INSERT INTO `b_worker_location` (`id`,`worker_id`,`device_id`,`longitude`,`latitude`,`location_desc`,`online_status`,`report_time`,`tenant_id`,`project_id`)
VALUES
  ('HLOC202607080001', 'HWORKER202607080001', 'HELMET-HM-001', 120.386997, 36.097972, 'K120+300上行作业区', 1, '2026-07-08 10:30:00', 15190, 43),
  ('HLOC202607080002', 'HWORKER202607080002', 'HELMET-HM-002', 120.389200, 36.098650, 'K122+800下行巡检点', 1, '2026-07-08 10:30:00', 15190, 43)
ON DUPLICATE KEY UPDATE
  `longitude`=VALUES(`longitude`),
  `latitude`=VALUES(`latitude`),
  `report_time`=VALUES(`report_time`);

INSERT INTO `b_worker_violation` (`id`,`worker_id`,`alarm_event_id`,`violation_type`,`violation_name`,`severity_level`,`evidence_image`,`occur_time`,`status`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HVIOL202607080001', 'HWORKER202607080001', 'HALARM202607080001', 'NO_HELMET', '未戴安全帽', 2, '/upload/alarm/no_helmet_001.jpg', '2026-07-08 09:30:00', 1, 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `status`=VALUES(`status`);

INSERT INTO `b_sos_alarm` (`id`,`worker_id`,`device_id`,`longitude`,`latitude`,`location_desc`,`alarm_time`,`response_time`,`status`,`handle_result`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HSOS202607080001', 'HWORKER202607080002', 'HELMET-HM-002', 120.389200, 36.098650, 'K122+800下行巡检点', '2026-07-08 08:20:00', '2026-07-08 08:20:20', 2, '演示报警，已确认人员安全', 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `status`=VALUES(`status`),
  `handle_result`=VALUES(`handle_result`);

INSERT INTO `b_environment_station` (`id`,`station_name`,`station_no`,`longitude`,`latitude`,`location_desc`,`status`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HENVST202607080001', 'K120环境监测站', 'ENV-HM-001', 120.386997, 36.097972, 'K120+500中央分隔带', 1, 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `station_name`=VALUES(`station_name`),
  `status`=VALUES(`status`);

INSERT INTO `b_environment_data` (`id`,`station_id`,`pm25`,`pm10`,`tsp`,`noise`,`temperature`,`humidity`,`wind_speed`,`wind_direction`,`is_exceed`,`monitor_time`,`tenant_id`,`project_id`)
VALUES
  ('HENVDATA202607080001', 'HENVST202607080001', 35.00, 68.00, 110.00, 52.00, 28.60, 61.00, 3.20, '东南', 0, '2026-07-08 10:30:00', 15190, 43)
ON DUPLICATE KEY UPDATE
  `pm25`=VALUES(`pm25`),
  `noise`=VALUES(`noise`),
  `monitor_time`=VALUES(`monitor_time`);

INSERT INTO `b_hazard_inspection` (`id`,`hazard_code`,`hazard_type`,`severity_level`,`description`,`images`,`location_desc`,`status`,`workorder_id`,`tenant_id`,`project_id`,`create_time`,`update_time`)
VALUES
  ('HHAZ202607080001', 'HZ202607080001', 1, 2, '临时锥桶间距过大，需调整封闭区渠化设施。', '[\"/upload/hazard/cone_gap.jpg\"]', 'K121+000上行', 1, 'HWO202607080002', 15190, 43, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  `status`=VALUES(`status`),
  `update_time`=NOW();

INSERT INTO `b_dashboard_metric_snapshot` (`id`,`snapshot_time`,`safety_json`,`equipment_json`,`maintenance_json`,`environment_json`,`defect_json`,`alarm_json`,`workorder_json`,`video_group_json`,`tenant_id`,`project_id`,`create_time`)
VALUES (
  'HDASH202607080001',
  '2026-07-08 10:30:00',
  JSON_OBJECT('onlineWorkers', 42, 'violationCount', 3, 'sosAlarmCount', 0),
  JSON_OBJECT('onlineCount', 18, 'fuelAbnormal', 1, 'utilizationRate', 72.5),
  JSON_OBJECT('todayDefectCount', 12, 'rectifyRate', 85.0, 'recurringRate', 12.0),
  JSON_OBJECT('pm25', 35, 'noise', 52, 'windSpeed', 3.2),
  JSON_OBJECT('pothole', 5, 'crack', 7, 'pqi', 82.0),
  JSON_OBJECT('totalToday', 8, 'bySeverity', JSON_OBJECT('level1', 2, 'level2', 4, 'level3', 2)),
  JSON_OBJECT('byStatus', JSON_OBJECT('pendingAssign', 3, 'assigned', 5, 'rectifying', 2, 'pendingAudit', 1, 'closed', 8)),
  JSON_OBJECT('totalGroups', 30, 'onlineGroups', 28, 'alarmingGroups', 5),
  15190,
  43,
  NOW()
) ON DUPLICATE KEY UPDATE
  `snapshot_time`=VALUES(`snapshot_time`),
  `safety_json`=VALUES(`safety_json`),
  `workorder_json`=VALUES(`workorder_json`);

INSERT INTO `b_command_screen_event` (`id`,`event_type`,`event_level`,`business_id`,`title`,`payload`,`push_status`,`push_time`,`tenant_id`,`project_id`,`create_time`)
VALUES
  ('HSCREEN202607080001', 'ALARM_EVENT_NEW', 3, 'HALARM202607080002', 'K120+900区域入侵严重报警', JSON_OBJECT('groupNo', 1, 'location', 'K120+900下行作业区', 'workorderCode', 'WO20260708002'), 0, NULL, 15190, 43, NOW()),
  ('HSCREEN202607080002', 'WORKORDER_CREATE', 2, 'HWO202607080001', '新养护工单已形成', JSON_OBJECT('orderCode', 'WO20260708001', 'status', '整改中'), 0, NULL, 15190, 43, NOW())
ON DUPLICATE KEY UPDATE
  `title`=VALUES(`title`),
  `payload`=VALUES(`payload`);

USE `zhgd_nacos`;

INSERT INTO `config_info_route` (`route_id`,`uri`,`predicates`,`filters`,`orders`,`description`,`intercept`,`status`,`create_time`,`update_time`)
VALUES
  ('datarecept-aibox', 'lb://datarecept', '[{\"name\":\"Path\",\"args\":{\"pattern\":\"/datarecept/aibox/**\"}}]', '[]', 10, 'AIBOX摇光智能盒数据上报接口(免Admin-Token)', 0, 1, NOW(), NOW()),
  ('build-highway-dashboard', 'lb://build', '[{\"name\":\"Path\",\"args\":{\"pattern\":\"/build/home/dashboardSummary,/build/videogrp/**,/build/alarmcenter/**,/build/workorder/**\"}}]', '[{\"name\":\"StripPrefix\",\"args\":{\"_genkey_0\":\"1\"}}]', 20, '公路养护视频组/报警/工单/大屏接口', 1, 1, NOW(), NOW())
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
SET `filters`='[{\"name\":\"StripPrefix\",\"args\":{\"_genkey_0\":\"1\"}}]', `update_time`=NOW()
WHERE `route_id`='build';

UPDATE `config_info`
SET `content` = 'com.mysql.cj.jdbc.Driver', `md5` = MD5('com.mysql.cj.jdbc.Driver'), `gmt_modified` = NOW()
WHERE `data_id` IN ('store.db.driverClassName','store.db.driver-class-name');

UPDATE `config_info`
SET `content` = 'jdbc:mysql://127.0.0.1:3306/zhgd_seata?useUnicode=true&characterEncoding=utf8&useSSL=false&serverTimezone=Asia/Shanghai&allowPublicKeyRetrieval=true',
    `md5` = MD5('jdbc:mysql://127.0.0.1:3306/zhgd_seata?useUnicode=true&characterEncoding=utf8&useSSL=false&serverTimezone=Asia/Shanghai&allowPublicKeyRetrieval=true'),
    `gmt_modified` = NOW()
WHERE `data_id` = 'store.db.url';

UPDATE `config_info`
SET `content` = 'root', `md5` = MD5('root'), `gmt_modified` = NOW()
WHERE `data_id` = 'store.db.user';

UPDATE `config_info`
SET `content` = 'root', `md5` = MD5('root'), `gmt_modified` = NOW()
WHERE `data_id` = 'store.db.password';

USE `zhgd_job`;

INSERT INTO `xxl_job_info` (`job_group`,`job_desc`,`add_time`,`update_time`,`author`,`alarm_email`,`schedule_type`,`schedule_conf`,`misfire_strategy`,`executor_route_strategy`,`executor_handler`,`executor_param`,`executor_block_strategy`,`executor_timeout`,`executor_fail_retry_count`,`glue_type`,`glue_source`,`glue_remark`,`glue_updatetime`,`child_jobid`,`trigger_status`,`trigger_last_time`,`trigger_next_time`)
SELECT 1, '公路养护工单逾期检查', NOW(), NOW(), 'system', '', 'CRON', '0 0/5 * * * ?', 'DO_NOTHING', 'FIRST', 'highwayWorkorderOverdueJob', '', 'SERIAL_EXECUTION', 0, 0, 'BEAN', '', '公路养护改造初始化', NOW(), '', 1, 0, 0
WHERE NOT EXISTS (SELECT 1 FROM `xxl_job_info` WHERE `executor_handler` = 'highwayWorkorderOverdueJob');

INSERT INTO `xxl_job_info` (`job_group`,`job_desc`,`add_time`,`update_time`,`author`,`alarm_email`,`schedule_type`,`schedule_conf`,`misfire_strategy`,`executor_route_strategy`,`executor_handler`,`executor_param`,`executor_block_strategy`,`executor_timeout`,`executor_fail_retry_count`,`glue_type`,`glue_source`,`glue_remark`,`glue_updatetime`,`child_jobid`,`trigger_status`,`trigger_last_time`,`trigger_next_time`)
SELECT 1, 'AIBOX设备心跳离线检查', NOW(), NOW(), 'system', '', 'CRON', '0 0/1 * * * ?', 'DO_NOTHING', 'FIRST', 'aiboxHeartbeatOfflineJob', '', 'SERIAL_EXECUTION', 0, 0, 'BEAN', '', '公路养护改造初始化', NOW(), '', 1, 0, 0
WHERE NOT EXISTS (SELECT 1 FROM `xxl_job_info` WHERE `executor_handler` = 'aiboxHeartbeatOfflineJob');

SET FOREIGN_KEY_CHECKS = 1;
