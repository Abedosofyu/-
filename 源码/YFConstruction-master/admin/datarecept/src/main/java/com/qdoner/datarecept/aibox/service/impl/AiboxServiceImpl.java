package com.qdoner.datarecept.aibox.service.impl;

import cn.hutool.core.util.IdUtil;
import com.alibaba.fastjson.JSON;
import com.alibaba.fastjson.JSONArray;
import com.alibaba.fastjson.JSONObject;
import com.qdoner.datarecept.aibox.service.AiboxService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.EmptyResultDataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ThreadLocalRandom;

@Service
public class AiboxServiceImpl implements AiboxService {

    private static final int DEFAULT_TENANT_ID = 15190;
    private static final int DEFAULT_PROJECT_ID = 43;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> receiveAlarm(Map<String, Object> payload) {
        String serialNo = text(firstValue(payload, "device_id", "deviceId", "serial_no", "serialNo"));
        if (!StringUtils.hasText(serialNo)) {
            throw new IllegalArgumentException("device_id不能为空");
        }

        Map<String, Object> device = findDevice(serialNo);
        if (device == null) {
            insertRawMessage(serialNo, "alarm", payload, DEFAULT_TENANT_ID, DEFAULT_PROJECT_ID, 2, "未找到有效AIBOX设备");
            throw new IllegalArgumentException("未找到有效AIBOX设备:" + serialNo);
        }

        Integer tenantId = number(device.get("tenant_id"), DEFAULT_TENANT_ID);
        Integer projectId = number(device.get("project_id"), DEFAULT_PROJECT_ID);
        String rawId = insertRawMessage(String.valueOf(device.get("id")), "alarm", payload, tenantId, projectId, 0, null);

        String groupId = text(device.get("group_id"));
        if (!StringUtils.hasText(groupId)) {
            markRawMessage(rawId, 2, "AIBOX未绑定视频组");
            throw new IllegalArgumentException("AIBOX未绑定视频组");
        }

        Map<String, Object> group = queryOne("select * from b_video_group where id = ? and tenant_id = ? and project_id = ?",
                groupId, tenantId, projectId);
        if (group == null) {
            markRawMessage(rawId, 2, "未找到视频组配置");
            throw new IllegalArgumentException("未找到视频组配置");
        }

        Map<String, Object> dept = queryOne("select * from b_video_group_dept where group_id = ? and tenant_id = ? and project_id = ? order by priority desc limit 1",
                groupId, tenantId, projectId);
        if (dept == null) {
            markRawMessage(rawId, 2, "视频组未配置派发部门");
            throw new IllegalArgumentException("视频组未配置派发部门");
        }

        String algorithmCode = text(firstValue(payload, "algorithm_type", "algorithmType", "algorithm_code", "algorithmCode"));
        if (!StringUtils.hasText(algorithmCode)) {
            algorithmCode = "UNKNOWN";
        }
        Map<String, Object> algorithm = queryOne("select * from b_aibox_algorithm where algorithm_code = ? and tenant_id = ? and project_id = ?",
                algorithmCode, tenantId, projectId);
        String algorithmName = algorithm == null ? algorithmCode : text(algorithm.get("algorithm_name"));
        int severity = number(firstValue(payload, "severity", "severity_level", "severityLevel"),
                algorithm == null ? 2 : number(algorithm.get("severity_level"), 2));
        BigDecimal confidence = decimal(payload.get("confidence"));
        if (confidence != null && confidence.compareTo(new BigDecimal("90")) >= 0) {
            severity = Math.max(severity, 3);
        } else if (confidence != null && confidence.compareTo(new BigDecimal("70")) < 0) {
            severity = Math.min(severity, 1);
        }

        String eventId = nextId();
        String eventCode = nextEventCode();
        String cameraId = resolveCameraId(groupId, payload);
        LocalDateTime alarmTime = parseTime(firstValue(payload, "alarm_time", "alarmTime", "timestamp"));
        String locationDesc = resolveLocation(payload);
        String alarmImage = text(firstValue(payload, "alarm_image", "alarmImage", "image", "image_url"));
        String videoUrl = text(firstValue(payload, "video_clip_url", "videoClipUrl", "alarm_video", "alarmVideo"));
        String detectArea = text(firstValue(payload, "detect_area", "detectArea"));

        jdbcTemplate.update("insert into b_alarm_event " +
                        "(id,event_code,group_id,group_no,camera_id,aibox_id,algorithm_code,algorithm_name,severity_level,alarm_time,alarm_image,alarm_video,location_desc,detect_area,confidence,status,dept_id,tenant_id,project_id,create_time,update_time) " +
                        "values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,now(),now())",
                eventId, eventCode, groupId, number(group.get("group_no"), 0), cameraId, device.get("id"),
                algorithmCode, algorithmName, severity, Timestamp.valueOf(alarmTime), alarmImage, videoUrl,
                locationDesc, detectArea, confidence, 0, dept.get("dept_id"), tenantId, projectId);

        jdbcTemplate.update("update b_aibox_device set status = 1, last_heartbeat_time = now(), update_time = now() where id = ?",
                device.get("id"));

        Map<String, Object> result = new HashMap<>();
        result.put("event_id", eventId);
        result.put("event_code", eventCode);
        result.put("workorder_id", null);
        result.put("workorder_code", null);

        insertScreenEvent("ALARM_EVENT_NEW", severity, eventId, "AIBOX报警:" + algorithmName,
                eventPayload(eventId, eventCode, group, algorithmCode, algorithmName, severity, locationDesc), tenantId, projectId);

        if (severity >= 2) {
            Map<String, Object> workorder = createWorkorder(eventId, group, dept, algorithmName, severity, alarmImage, videoUrl,
                    locationDesc, tenantId, projectId);
            result.put("workorder_id", workorder.get("id"));
            result.put("workorder_code", workorder.get("order_code"));
        }

        markRawMessage(rawId, 1, null);
        return result;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> receiveHeartbeat(Map<String, Object> payload) {
        String serialNo = text(firstValue(payload, "device_id", "deviceId", "serial_no", "serialNo"));
        if (!StringUtils.hasText(serialNo)) {
            throw new IllegalArgumentException("device_id不能为空");
        }
        Map<String, Object> device = findDevice(serialNo);
        if (device == null) {
            insertRawMessage(serialNo, "heartbeat", payload, DEFAULT_TENANT_ID, DEFAULT_PROJECT_ID, 2, "未找到有效AIBOX设备");
            throw new IllegalArgumentException("未找到有效AIBOX设备:" + serialNo);
        }
        Integer tenantId = number(device.get("tenant_id"), DEFAULT_TENANT_ID);
        Integer projectId = number(device.get("project_id"), DEFAULT_PROJECT_ID);
        insertRawMessage(String.valueOf(device.get("id")), "heartbeat", payload, tenantId, projectId, 1, null);
        jdbcTemplate.update("update b_aibox_device set status = 1, last_heartbeat_time = now(), update_time = now() where id = ?",
                device.get("id"));

        Map<String, Object> result = new HashMap<>();
        result.put("device_id", device.get("id"));
        result.put("serial_no", device.get("serial_no"));
        result.put("status", 1);
        return result;
    }

    @Override
    public Map<String, Object> receiveMessage(Map<String, Object> payload) {
        String type = text(payload.get("type"));
        Object data = payload.get("data");
        Map<String, Object> body = data instanceof Map ? new HashMap<>((Map<String, Object>) data) : new HashMap<>(payload);
        if (StringUtils.hasText(text(payload.get("device_id"))) && !StringUtils.hasText(text(body.get("device_id")))) {
            body.put("device_id", payload.get("device_id"));
        }
        if ("heartbeat".equalsIgnoreCase(type)) {
            return receiveHeartbeat(body);
        }
        return receiveAlarm(body);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public int markOfflineDevices() {
        List<Map<String, Object>> devices = jdbcTemplate.queryForList(
                "select * from b_aibox_device where status = 1 and (last_heartbeat_time is null or last_heartbeat_time < date_sub(now(), interval 5 minute))");
        for (Map<String, Object> device : devices) {
            jdbcTemplate.update("update b_aibox_device set status = 0, update_time = now() where id = ?", device.get("id"));
            insertScreenEvent("AIBOX_OFFLINE", 2, text(device.get("id")), "AIBOX设备离线:" + text(device.get("device_name")),
                    JSON.toJSONString(device), number(device.get("tenant_id"), DEFAULT_TENANT_ID), number(device.get("project_id"), DEFAULT_PROJECT_ID));
        }
        return devices.size();
    }

    private Map<String, Object> createWorkorder(String eventId, Map<String, Object> group, Map<String, Object> dept,
                                                String algorithmName, int severity, String image, String videoUrl,
                                                String locationDesc, int tenantId, int projectId) {
        String orderId = nextId();
        String orderCode = nextOrderCode(tenantId);
        int deadlineHours = severity >= 3 ? Math.min(number(dept.get("deadline_hours"), 24), 4) : number(dept.get("deadline_hours"), 24);
        LocalDateTime deadline = LocalDateTime.now().plusHours(deadlineHours);
        int priority = severity >= 3 ? 4 : number(dept.get("priority"), 2);
        String title = locationDesc + algorithmName + "整改工单";
        String images = StringUtils.hasText(image) ? JSONArray.toJSONString(new String[]{image}) : "[]";

        jdbcTemplate.update("insert into b_workorder " +
                        "(id,order_code,order_type,source_type,alarm_event_id,group_id,group_no,title,description,severity_level,images,video_url,location_desc,algorithm_name,status,assign_dept_id,assign_dept_name,assign_time,audit_dept_id,deadline,is_overdue,overdue_days,priority,tenant_id,project_id,create_time,update_time) " +
                        "values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,now(),?,?,?,?,?,?,now(),now())",
                orderId, orderCode, 1, 1, eventId, group.get("id"), number(group.get("group_no"), 0), title,
                "AIBOX自动识别到" + algorithmName + "，已按视频组派发至养护部门，请整改后回传现场照片。",
                severity, images, videoUrl, locationDesc, algorithmName, 1, dept.get("dept_id"), dept.get("dept_name"),
                dept.get("audit_dept_id"), Timestamp.valueOf(deadline), 0, 0, priority, tenantId, projectId);

        insertWorkorderLog(orderId, 1, "报警事件自动生成工单", 0L, "系统", "平台", "AIBOX自动触发", tenantId, projectId);
        insertWorkorderLog(orderId, 2, "工单自动派发至" + text(dept.get("dept_name")), 0L, "系统", "平台", null, tenantId, projectId);

        jdbcTemplate.update("update b_alarm_event set status = 1, workorder_id = ?, handle_result = ?, handle_time = now(), update_time = now() where id = ?",
                orderId, "已自动生成养护工单", eventId);

        Map<String, Object> payload = new HashMap<>();
        payload.put("workorderId", orderId);
        payload.put("orderCode", orderCode);
        payload.put("eventId", eventId);
        payload.put("groupNo", group.get("group_no"));
        payload.put("status", 1);
        payload.put("severityLevel", severity);
        payload.put("assignDeptName", dept.get("dept_name"));
        payload.put("deadline", deadline.format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss")));
        insertScreenEvent("WORKORDER_CREATE", severity, orderId, "新养护工单:" + orderCode,
                JSON.toJSONString(payload), tenantId, projectId);

        Map<String, Object> result = new HashMap<>();
        result.put("id", orderId);
        result.put("order_code", orderCode);
        return result;
    }

    private void insertWorkorderLog(String orderId, int actionType, String actionDesc, Long operatorId, String operatorName,
                                    String operatorDept, String remark, int tenantId, int projectId) {
        jdbcTemplate.update("insert into b_workorder_log " +
                        "(id,order_id,action_type,action_desc,operator_id,operator_name,operator_dept,operate_time,remark,tenant_id,project_id) " +
                        "values (?,?,?,?,?,?,?,now(),?,?,?)",
                nextId(), orderId, actionType, actionDesc, operatorId, operatorName, operatorDept, remark, tenantId, projectId);
    }

    private Map<String, Object> eventPayload(String eventId, String eventCode, Map<String, Object> group, String algorithmCode,
                                             String algorithmName, int severity, String locationDesc) {
        Map<String, Object> payload = new HashMap<>();
        payload.put("eventId", eventId);
        payload.put("eventCode", eventCode);
        payload.put("groupId", group.get("id"));
        payload.put("groupNo", group.get("group_no"));
        payload.put("algorithmCode", algorithmCode);
        payload.put("algorithmName", algorithmName);
        payload.put("severityLevel", severity);
        payload.put("locationDesc", locationDesc);
        return payload;
    }

    private void insertScreenEvent(String eventType, int eventLevel, String businessId, String title,
                                   Object payload, int tenantId, int projectId) {
        jdbcTemplate.update("insert into b_command_screen_event " +
                        "(id,event_type,event_level,business_id,title,payload,push_status,tenant_id,project_id,create_time) " +
                        "values (?,?,?,?,?,?,0,?,?,now())",
                nextId(), eventType, eventLevel, businessId, title,
                payload instanceof String ? payload : JSON.toJSONString(payload), tenantId, projectId);
    }

    private String resolveCameraId(String groupId, Map<String, Object> payload) {
        String channelId = text(firstValue(payload, "camera_id", "cameraId", "channel_id", "channelId"));
        if (StringUtils.hasText(channelId)) {
            Map<String, Object> camera = queryOne("select camera_id from b_video_group_camera where group_id = ? and (camera_id = ? or sort_order = ?) order by sort_order limit 1",
                    groupId, channelId, safeInt(channelId, -1));
            if (camera != null) {
                return text(camera.get("camera_id"));
            }
            return channelId;
        }
        Map<String, Object> camera = queryOne("select camera_id from b_video_group_camera where group_id = ? order by sort_order limit 1", groupId);
        return camera == null ? "UNKNOWN" : text(camera.get("camera_id"));
    }

    private String resolveLocation(Map<String, Object> payload) {
        Object location = payload.get("location");
        if (location instanceof Map) {
            String desc = text(((Map<?, ?>) location).get("description"));
            if (StringUtils.hasText(desc)) {
                return desc;
            }
        }
        String desc = text(firstValue(payload, "location_desc", "locationDesc", "position", "stake_no"));
        return StringUtils.hasText(desc) ? desc : "未标注位置";
    }

    private Map<String, Object> findDevice(String serialNo) {
        return queryOne("select * from b_aibox_device where (serial_no = ? or id = ?) limit 1", serialNo, serialNo);
    }

    private String insertRawMessage(String deviceId, String messageType, Map<String, Object> payload, int tenantId, int projectId,
                                    int processStatus, String errorMessage) {
        String id = nextId();
        jdbcTemplate.update("insert into b_aibox_raw_message " +
                        "(id,device_id,message_type,payload,receive_time,process_status,error_message,tenant_id,project_id) " +
                        "values (?,?,?,?,now(),?,?,?,?)",
                id, deviceId, messageType, JSON.toJSONString(payload), processStatus, errorMessage, tenantId, projectId);
        return id;
    }

    private void markRawMessage(String id, int status, String errorMessage) {
        jdbcTemplate.update("update b_aibox_raw_message set process_status = ?, error_message = ? where id = ?",
                status, errorMessage, id);
    }

    private Map<String, Object> queryOne(String sql, Object... args) {
        try {
            return jdbcTemplate.queryForMap(sql, args);
        } catch (EmptyResultDataAccessException e) {
            return null;
        }
    }

    private String nextOrderCode(int tenantId) {
        String prefix = "WO" + LocalDate.now().format(DateTimeFormatter.BASIC_ISO_DATE);
        Integer count = jdbcTemplate.queryForObject("select count(1) from b_workorder where tenant_id = ? and order_code like ?",
                Integer.class, tenantId, prefix + "%");
        return prefix + String.format("%03d", (count == null ? 0 : count) + 1);
    }

    private String nextEventCode() {
        return "AE" + LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMddHHmmss"))
                + ThreadLocalRandom.current().nextInt(100, 999);
    }

    private LocalDateTime parseTime(Object value) {
        String text = text(value);
        if (!StringUtils.hasText(text)) {
            return LocalDateTime.now();
        }
        try {
            return LocalDateTime.parse(text, DateTimeFormatter.ISO_DATE_TIME);
        } catch (Exception ignored) {
        }
        try {
            return LocalDateTime.parse(text, DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss"));
        } catch (Exception ignored) {
            return LocalDateTime.now();
        }
    }

    private Object firstValue(Map<String, Object> payload, String... keys) {
        for (String key : keys) {
            if (payload.containsKey(key) && payload.get(key) != null) {
                return payload.get(key);
            }
        }
        return null;
    }

    private String text(Object value) {
        return value == null ? null : String.valueOf(value);
    }

    private Integer number(Object value, Integer defaultValue) {
        if (value instanceof Number) {
            return ((Number) value).intValue();
        }
        try {
            return value == null ? defaultValue : Integer.parseInt(String.valueOf(value));
        } catch (Exception e) {
            return defaultValue;
        }
    }

    private int safeInt(String value, int defaultValue) {
        try {
            return Integer.parseInt(value);
        } catch (Exception e) {
            return defaultValue;
        }
    }

    private BigDecimal decimal(Object value) {
        if (value == null || !StringUtils.hasText(String.valueOf(value))) {
            return null;
        }
        try {
            return new BigDecimal(String.valueOf(value));
        } catch (Exception e) {
            return null;
        }
    }

    private String nextId() {
        return IdUtil.fastSimpleUUID();
    }
}
