package com.qdoner.datarecept.aibox.service.impl;

import cn.hutool.core.util.IdUtil;
import com.alibaba.fastjson.JSON;
import com.alibaba.fastjson.JSONArray;
import com.qdoner.datarecept.aibox.service.AiboxService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.EmptyResultDataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.io.IOException;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.Base64;
import java.util.Collections;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ThreadLocalRandom;

@Service
public class AiboxServiceImpl implements AiboxService {

    private static final int DEFAULT_TENANT_ID = 15190;
    private static final int DEFAULT_PROJECT_ID = 43;
    private static final int DEFAULT_DEDUPE_SECONDS = 30;
    private static final DateTimeFormatter DATE_DIR = DateTimeFormatter.ofPattern("yyyyMMdd");
    private static final Map<String, String> ALGORITHM_ALIASES = buildAlgorithmAliases();

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> receiveAlarm(Map<String, Object> payload) {
        String serialNo = text(firstValue(payload, "device_id", "deviceId", "deviceID", "serial_no", "serialNo", "sn", "box_id", "boxId", "aibox_id", "aiboxId"));
        if (!StringUtils.hasText(serialNo)) {
            throw new IllegalArgumentException("\u7f3a\u5c11device_id");
        }

        Map<String, Object> device = findDevice(serialNo);
        if (device == null) {
            insertRawMessage(serialNo, "alarm", payload, DEFAULT_TENANT_ID, DEFAULT_PROJECT_ID, 2, "\u672a\u627e\u5230\u5df2\u6ce8\u518c\u7684AIBOX\u8bbe\u5907");
            throw new IllegalArgumentException("\u672a\u627e\u5230\u5df2\u6ce8\u518c\u7684AIBOX\u8bbe\u5907:" + serialNo);
        }

        int tenantId = number(device.get("tenant_id"), DEFAULT_TENANT_ID);
        int projectId = number(device.get("project_id"), DEFAULT_PROJECT_ID);
        String rawId = insertRawMessage(String.valueOf(device.get("id")), "alarm", payload, tenantId, projectId, 0, null);

        String groupId = text(device.get("group_id"));
        if (!StringUtils.hasText(groupId)) {
            return failRaw(rawId, "\u8be5AIBOX\u672a\u7ed1\u5b9a\u89c6\u9891\u7ec4");
        }

        Map<String, Object> group = queryOne("select * from b_video_group where id = ? and tenant_id = ? and project_id = ?",
                groupId, tenantId, projectId);
        if (group == null) {
            return failRaw(rawId, "\u672a\u627e\u5230\u89c6\u9891\u7ec4\u914d\u7f6e");
        }

        Map<String, Object> dept = queryOne("select * from b_video_group_dept where group_id = ? and tenant_id = ? and project_id = ? order by priority desc limit 1",
                groupId, tenantId, projectId);
        if (dept == null) {
            return failRaw(rawId, "\u89c6\u9891\u7ec4\u672a\u914d\u7f6e\u6d3e\u53d1\u90e8\u95e8");
        }

        String algorithmCode = normalizeAlgorithm(text(firstValue(payload,
                "algorithm_type", "algorithmType", "algorithm_code", "algorithmCode", "algorithm", "algo", "event_type", "eventType", "rule_code", "ruleCode")));
        Map<String, Object> algorithm = queryOne("select * from b_aibox_algorithm where algorithm_code = ? and tenant_id = ? and project_id = ?",
                algorithmCode, tenantId, projectId);
        String algorithmName = algorithm == null ? algorithmCode : text(algorithm.get("algorithm_name"));
        int severity = number(firstValue(payload, "severity", "severity_level", "severityLevel", "level", "alarm_level", "alarmLevel"),
                algorithm == null ? 2 : number(algorithm.get("severity_level"), 2));
        BigDecimal confidence = decimal(firstValue(payload, "confidence", "score", "probability"));
        severity = adjustSeverity(severity, confidence);

        String cameraId = resolveCameraId(groupId, payload);
        LocalDateTime alarmTime = parseTime(firstValue(payload, "alarm_time", "alarmTime", "timestamp", "time", "event_time", "eventTime"));
        int dedupeSeconds = resolveDedupeSeconds(tenantId, projectId, payload);
        Map<String, Object> duplicate = findDuplicateEvent(device.get("id"), cameraId, algorithmCode, alarmTime, dedupeSeconds, tenantId, projectId);
        if (duplicate != null) {
            markRawMessage(rawId, 1, "\u53bb\u91cd\u5ffd\u7565");
            return duplicateResult(duplicate);
        }

        String eventId = nextId();
        String eventCode = nextEventCode();
        String locationDesc = resolveLocation(payload);
        String alarmImage = normalizeAlarmImage(text(firstValue(payload, "alarm_image", "alarmImage", "image", "image_url", "imageUrl", "snapshot", "snapshot_url", "snapshotUrl", "picture", "pic", "image_base64", "imageBase64", "base64")), eventId);
        String videoUrl = text(firstValue(payload, "video_clip_url", "videoClipUrl", "alarm_video", "alarmVideo", "video_url", "videoUrl"));
        String detectArea = text(firstValue(payload, "detect_area", "detectArea", "area", "roi"));

        jdbcTemplate.update("insert into b_alarm_event " +
                        "(id,event_code,group_id,group_no,camera_id,aibox_id,algorithm_code,algorithm_name,severity_level,alarm_time,alarm_image,alarm_video,location_desc,detect_area,confidence,status,dept_id,tenant_id,project_id,create_time,update_time) " +
                        "values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,now(),now())",
                eventId, eventCode, groupId, number(group.get("group_no"), 0), cameraId, device.get("id"),
                algorithmCode, algorithmName, severity, Timestamp.valueOf(alarmTime), alarmImage, videoUrl,
                locationDesc, detectArea, confidence, 0, dept.get("dept_id"), tenantId, projectId);

        markDeviceOnline(device.get("id"));
        insertScreenEvent("ALARM_EVENT_NEW", severity, eventId, "AIBOX\u62a5\u8b66:" + algorithmName,
                eventPayload(eventId, eventCode, group, algorithmCode, algorithmName, severity, locationDesc, alarmImage), tenantId, projectId);

        Map<String, Object> result = new HashMap<>();
        result.put("event_id", eventId);
        result.put("event_code", eventCode);
        result.put("workorder_id", null);
        result.put("workorder_code", null);
        result.put("duplicate", false);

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
        String serialNo = text(firstValue(payload, "device_id", "deviceId", "deviceID", "serial_no", "serialNo", "sn", "box_id", "boxId", "aibox_id", "aiboxId"));
        if (!StringUtils.hasText(serialNo)) {
            throw new IllegalArgumentException("\u7f3a\u5c11device_id");
        }
        Map<String, Object> device = findDevice(serialNo);
        if (device == null) {
            insertRawMessage(serialNo, "heartbeat", payload, DEFAULT_TENANT_ID, DEFAULT_PROJECT_ID, 2, "\u672a\u627e\u5230\u5df2\u6ce8\u518c\u7684AIBOX\u8bbe\u5907");
            throw new IllegalArgumentException("\u672a\u627e\u5230\u5df2\u6ce8\u518c\u7684AIBOX\u8bbe\u5907:" + serialNo);
        }
        int tenantId = number(device.get("tenant_id"), DEFAULT_TENANT_ID);
        int projectId = number(device.get("project_id"), DEFAULT_PROJECT_ID);
        insertRawMessage(String.valueOf(device.get("id")), "heartbeat", payload, tenantId, projectId, 1, null);
        markDeviceOnline(device.get("id"));

        Map<String, Object> result = new HashMap<>();
        result.put("device_id", device.get("id"));
        result.put("serial_no", device.get("serial_no"));
        result.put("status", 1);
        result.put("server_time", LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss")));
        return result;
    }

    @Override
    public Map<String, Object> receiveMessage(Map<String, Object> payload) {
        String type = text(firstValue(payload, "type", "message_type", "messageType", "cmd"));
        Object data = firstValue(payload, "data", "body", "payload", "message");
        Map<String, Object> body = data instanceof Map ? new HashMap<>((Map<String, Object>) data) : new HashMap<>(payload);
        copyIfAbsent(payload, body, "device_id");
        copyIfAbsent(payload, body, "deviceId");

        if ("heartbeat".equalsIgnoreCase(type) || "ping".equalsIgnoreCase(type)) {
            return receiveHeartbeat(body);
        }
        if ("alarm".equalsIgnoreCase(type) || "event".equalsIgnoreCase(type) || hasAlarmFields(body)) {
            return receiveAlarm(body);
        }
        return receiveHeartbeat(body);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public int markOfflineDevices() {
        List<Map<String, Object>> devices = jdbcTemplate.queryForList(
                "select * from b_aibox_device where status = 1 and (last_heartbeat_time is null or last_heartbeat_time < date_sub(now(), interval 5 minute))");
        for (Map<String, Object> device : devices) {
            jdbcTemplate.update("update b_aibox_device set status = 0, update_time = now() where id = ?", device.get("id"));
            insertScreenEvent("AIBOX_OFFLINE", 2, text(device.get("id")), "AIBOX\u8bbe\u5907\u79bb\u7ebf:" + text(device.get("device_name")),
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
        String title = locationDesc + " " + algorithmName + "\u6574\u6539\u5de5\u5355";
        String images = StringUtils.hasText(image) ? JSONArray.toJSONString(new String[]{image}) : "[]";
        String description = "AIBOX\u81ea\u52a8\u8bc6\u522b\u5230" + algorithmName + "\uff0c\u5df2\u6309\u89c6\u9891\u7ec4\u6d3e\u53d1\u81f3\u517b\u62a4\u90e8\u95e8\uff0c\u8bf7\u6574\u6539\u540e\u56de\u4f20\u73b0\u573a\u7167\u7247\u3002";

        jdbcTemplate.update("insert into b_workorder " +
                        "(id,order_code,order_type,source_type,alarm_event_id,group_id,group_no,title,description,severity_level,images,video_url,location_desc,algorithm_name,status,assign_dept_id,assign_dept_name,assign_time,audit_dept_id,deadline,is_overdue,overdue_days,priority,tenant_id,project_id,create_time,update_time) " +
                        "values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,now(),?,?,?,?,?,?,?,now(),now())",
                orderId, orderCode, 1, 1, eventId, group.get("id"), number(group.get("group_no"), 0), title,
                description, severity, images, videoUrl, locationDesc, algorithmName, 1, dept.get("dept_id"), dept.get("dept_name"),
                dept.get("audit_dept_id"), Timestamp.valueOf(deadline), 0, 0, priority, tenantId, projectId);

        insertWorkorderLog(orderId, 1, "\u62a5\u8b66\u4e8b\u4ef6\u81ea\u52a8\u751f\u6210\u5de5\u5355", 0L, "\u7cfb\u7edf", "\u5e73\u53f0", "AIBOX\u81ea\u52a8\u89e6\u53d1", tenantId, projectId);
        insertWorkorderLog(orderId, 2, "\u5de5\u5355\u81ea\u52a8\u6d3e\u53d1\u81f3" + text(dept.get("dept_name")), 0L, "\u7cfb\u7edf", "\u5e73\u53f0", null, tenantId, projectId);

        jdbcTemplate.update("update b_alarm_event set status = 1, workorder_id = ?, handle_result = ?, handle_time = now(), update_time = now() where id = ?",
                orderId, "\u5df2\u81ea\u52a8\u751f\u6210\u517b\u62a4\u5de5\u5355", eventId);

        Map<String, Object> payload = new HashMap<>();
        payload.put("workorderId", orderId);
        payload.put("orderCode", orderCode);
        payload.put("eventId", eventId);
        payload.put("groupNo", group.get("group_no"));
        payload.put("status", 1);
        payload.put("severityLevel", severity);
        payload.put("assignDeptName", dept.get("dept_name"));
        payload.put("deadline", deadline.format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss")));
        insertScreenEvent("WORKORDER_CREATE", severity, orderId, "\u65b0\u517b\u62a4\u5de5\u5355:" + orderCode,
                JSON.toJSONString(payload), tenantId, projectId);

        Map<String, Object> result = new HashMap<>();
        result.put("id", orderId);
        result.put("order_code", orderCode);
        return result;
    }

    public static Path imageRootPath() {
        String configured = System.getProperty("aibox.image.dir");
        if (!StringUtils.hasText(configured)) {
            configured = System.getenv("AIBOX_IMAGE_DIR");
        }
        if (!StringUtils.hasText(configured)) {
            configured = Paths.get(System.getProperty("user.dir"), "data", "aibox-images").toString();
        }
        return Paths.get(configured).toAbsolutePath().normalize();
    }

    private String normalizeAlarmImage(String value, String eventId) {
        if (!StringUtils.hasText(value)) {
            return null;
        }
        String image = value.trim();
        if (image.startsWith("http://") || image.startsWith("https://") || image.startsWith("/")) {
            return limit(image, 1000);
        }
        if (image.length() < 900 && !looksLikeBase64(image)) {
            return image;
        }
        try {
            String ext = "jpg";
            String base64 = image;
            int commaIndex = image.indexOf(',');
            if (image.startsWith("data:image/") && commaIndex > 0) {
                String mime = image.substring("data:image/".length(), commaIndex);
                ext = mime.contains(";") ? mime.substring(0, mime.indexOf(';')) : mime;
                base64 = image.substring(commaIndex + 1);
            }
            byte[] bytes = Base64.getDecoder().decode(base64.replaceAll("\\s", ""));
            String date = LocalDate.now().format(DATE_DIR);
            String fileName = eventId + "." + ext.replaceAll("[^A-Za-z0-9]", "");
            Path dir = imageRootPath().resolve(date);
            Files.createDirectories(dir);
            Files.write(dir.resolve(fileName), bytes);
            return "/datarecept/aibox/image/" + date + "/" + fileName;
        } catch (IllegalArgumentException | IOException ignored) {
            return limit(image, 1000);
        }
    }

    private void insertWorkorderLog(String orderId, int actionType, String actionDesc, Long operatorId, String operatorName,
                                    String operatorDept, String remark, int tenantId, int projectId) {
        jdbcTemplate.update("insert into b_workorder_log " +
                        "(id,order_id,action_type,action_desc,operator_id,operator_name,operator_dept,operate_time,remark,tenant_id,project_id) " +
                        "values (?,?,?,?,?,?,?,now(),?,?,?)",
                nextId(), orderId, actionType, actionDesc, operatorId, operatorName, operatorDept, remark, tenantId, projectId);
    }

    private Map<String, Object> eventPayload(String eventId, String eventCode, Map<String, Object> group, String algorithmCode,
                                             String algorithmName, int severity, String locationDesc, String alarmImage) {
        Map<String, Object> payload = new HashMap<>();
        payload.put("eventId", eventId);
        payload.put("eventCode", eventCode);
        payload.put("groupId", group.get("id"));
        payload.put("groupNo", group.get("group_no"));
        payload.put("algorithmCode", algorithmCode);
        payload.put("algorithmName", algorithmName);
        payload.put("severityLevel", severity);
        payload.put("locationDesc", locationDesc);
        payload.put("alarmImage", alarmImage);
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
        String channelId = text(firstValue(payload, "camera_id", "cameraId", "channel_id", "channelId", "channel", "chn", "stream_id", "streamId"));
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
            String desc = text(firstValue((Map<String, Object>) location, "description", "desc", "name", "stake_no", "stakeNo"));
            if (StringUtils.hasText(desc)) {
                return desc;
            }
        }
        String desc = text(firstValue(payload, "location_desc", "locationDesc", "position", "stake_no", "stakeNo", "detect_area", "detectArea", "address"));
        return StringUtils.hasText(desc) ? desc : "\u672a\u6807\u6ce8\u4f4d\u7f6e";
    }

    private Map<String, Object> findDevice(String serialNo) {
        return queryOne("select * from b_aibox_device where (serial_no = ? or id = ?) limit 1", serialNo, serialNo);
    }

    private Map<String, Object> findDuplicateEvent(Object deviceId, String cameraId, String algorithmCode, LocalDateTime alarmTime,
                                                   int dedupeSeconds, int tenantId, int projectId) {
        LocalDateTime startTime = alarmTime.minusSeconds(Math.max(1, dedupeSeconds));
        return queryOne("select id,event_code,workorder_id from b_alarm_event where aibox_id = ? and camera_id = ? and algorithm_code = ? " +
                        "and tenant_id = ? and project_id = ? and alarm_time >= ? and alarm_time <= ? and status <> 5 order by alarm_time desc limit 1",
                deviceId, cameraId, algorithmCode, tenantId, projectId, Timestamp.valueOf(startTime), Timestamp.valueOf(alarmTime.plusSeconds(1)));
    }

    private int resolveDedupeSeconds(int tenantId, int projectId, Map<String, Object> payload) {
        int payloadValue = number(firstValue(payload, "dedupe_seconds", "dedupeSeconds", "filter_seconds", "filterSeconds"), -1);
        if (payloadValue > 0) {
            return payloadValue;
        }
        try {
            Integer value = jdbcTemplate.queryForObject("select dedup_interval_seconds from b_aibox_integration_config where tenant_id = ? and project_id = ? limit 1",
                    Integer.class, tenantId, projectId);
            return value == null || value <= 0 ? DEFAULT_DEDUPE_SECONDS : value;
        } catch (Exception ignored) {
            return DEFAULT_DEDUPE_SECONDS;
        }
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

    private Map<String, Object> failRaw(String rawId, String errorMessage) {
        markRawMessage(rawId, 2, errorMessage);
        throw new IllegalArgumentException(errorMessage);
    }

    private void markRawMessage(String id, int status, String errorMessage) {
        jdbcTemplate.update("update b_aibox_raw_message set process_status = ?, error_message = ? where id = ?",
                status, errorMessage, id);
    }

    private void markDeviceOnline(Object deviceId) {
        jdbcTemplate.update("update b_aibox_device set status = 1, last_heartbeat_time = now(), update_time = now() where id = ?",
                deviceId);
    }

    private Map<String, Object> queryOne(String sql, Object... args) {
        try {
            return jdbcTemplate.queryForMap(sql, args);
        } catch (EmptyResultDataAccessException e) {
            return null;
        }
    }

    private Map<String, Object> duplicateResult(Map<String, Object> duplicate) {
        Map<String, Object> result = new HashMap<>();
        result.put("duplicate", true);
        result.put("event_id", duplicate.get("id"));
        result.put("event_code", duplicate.get("event_code"));
        result.put("workorder_id", duplicate.get("workorder_id"));
        result.put("workorder_code", null);
        return result;
    }

    private int adjustSeverity(int severity, BigDecimal confidence) {
        if (confidence != null && confidence.compareTo(new BigDecimal("90")) >= 0) {
            return Math.max(severity, 3);
        }
        if (confidence != null && confidence.compareTo(new BigDecimal("70")) < 0) {
            return Math.min(severity, 1);
        }
        return severity;
    }

    private String normalizeAlgorithm(String value) {
        if (!StringUtils.hasText(value)) {
            return "UNKNOWN";
        }
        String code = value.trim().toUpperCase(Locale.ROOT).replace('-', '_').replace(' ', '_');
        return ALGORITHM_ALIASES.containsKey(code) ? ALGORITHM_ALIASES.get(code) : code;
    }

    private boolean hasAlarmFields(Map<String, Object> body) {
        return firstValue(body, "algorithm_type", "algorithmType", "algorithm_code", "algorithmCode", "event_type", "eventType", "alarm_time", "alarmTime") != null;
    }

    private void copyIfAbsent(Map<String, Object> source, Map<String, Object> target, String key) {
        if (source.containsKey(key) && !target.containsKey(key)) {
            target.put(key, source.get(key));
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
        String valueText = text(value);
        if (!StringUtils.hasText(valueText)) {
            return LocalDateTime.now();
        }
        try {
            return LocalDateTime.parse(valueText, DateTimeFormatter.ISO_DATE_TIME);
        } catch (Exception ignored) {
        }
        try {
            return LocalDateTime.parse(valueText, DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss"));
        } catch (Exception ignored) {
        }
        try {
            return LocalDateTime.ofInstant(java.time.Instant.ofEpochMilli(Long.parseLong(valueText)), java.time.ZoneId.systemDefault());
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

    private String limit(String value, int maxLength) {
        return value == null || value.length() <= maxLength ? value : value.substring(0, maxLength);
    }

    private boolean looksLikeBase64(String value) {
        String text = value.replaceAll("\\s", "");
        return text.length() > 80 && text.matches("^[A-Za-z0-9+/]+={0,2}$");
    }

    private static Map<String, String> buildAlgorithmAliases() {
        Map<String, String> aliases = new LinkedHashMap<>();
        aliases.put("HELMET", "NO_HELMET");
        aliases.put("NOHAT", "NO_HELMET");
        aliases.put("NO_HAT", "NO_HELMET");
        aliases.put("INTRUSION", "AREA_INTRUSION");
        aliases.put("AREA_INVADE", "AREA_INTRUSION");
        aliases.put("WORK_CLOTHES", "NO_UNIFORM");
        aliases.put("REFLECTIVE_CLOTHES", "NO_UNIFORM");
        aliases.put("NO_REFLECTIVE_CLOTHES", "NO_UNIFORM");
        aliases.put("PHONE", "PHONE_CALL");
        aliases.put("CALL", "PHONE_CALL");
        aliases.put("SMOKE", "SMOKING");
        aliases.put("SMOKE_FIRE", "FIRE_SMOKE");
        aliases.put("FIRE", "FIRE_SMOKE");
        aliases.put("FIRE_CHANNEL_BLOCK", "FIRE_CHANNEL");
        aliases.put("SLEEP", "SLEEP_DUTY");
        aliases.put("LEAVE", "LEAVE_DUTY");
        return Collections.unmodifiableMap(aliases);
    }
}
