package com.qdoner.datarecept.aibox.websocket;

import com.alibaba.fastjson.JSON;
import com.alibaba.fastjson.JSONArray;
import com.alibaba.fastjson.JSONObject;
import com.qdoner.datarecept.aibox.service.AiboxService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;
import org.springframework.web.util.UriComponentsBuilder;

import java.net.URI;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Component
public class AiboxWebSocketHandler extends TextWebSocketHandler {

    private final Map<String, WebSocketSession> sessions = new ConcurrentHashMap<>();

    @Autowired
    private AiboxService AiboxService;

    @Override
    public void afterConnectionEstablished(WebSocketSession session) throws Exception {
        String deviceId = query(session, "device_id");
        if (!StringUtils.hasText(deviceId)) {
            deviceId = query(session, "deviceId");
        }
        if (StringUtils.hasText(deviceId)) {
            sessions.put(deviceId, session);
            Map<String, Object> heartbeat = new HashMap<>();
            heartbeat.put("device_id", deviceId);
            heartbeat.put("type", "websocket_connect");
            try {
                AiboxService.receiveHeartbeat(heartbeat);
                send(session, ok("connected", null));
            } catch (Exception e) {
                send(session, fail(e.getMessage()));
            }
        } else {
            send(session, fail("missing device_id"));
        }
    }

    @Override
    protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
        String text = message.getPayload();
        if (!StringUtils.hasText(text) || "ping".equalsIgnoreCase(text.trim())) {
            handlePing(session);
            return;
        }
        try {
            Object parsed = JSON.parse(text);
            if (parsed instanceof JSONArray) {
                JSONArray array = (JSONArray) parsed;
                JSONArray results = new JSONArray();
                for (Object item : array) {
                    if (item instanceof JSONObject) {
                        results.add(handlePayload(session, ((JSONObject) item).getInnerMap()));
                    }
                }
                send(session, ok("batch_received", results));
                return;
            }
            if (parsed instanceof JSONObject) {
                Map<String, Object> result = handlePayload(session, ((JSONObject) parsed).getInnerMap());
                send(session, ok("received", result));
                return;
            }
            send(session, fail("invalid json payload"));
        } catch (Exception e) {
            send(session, fail(e.getMessage()));
        }
    }

    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        sessions.entrySet().removeIf(entry -> entry.getValue().getId().equals(session.getId()));
    }

    @Override
    public void handleTransportError(WebSocketSession session, Throwable exception) throws Exception {
        afterConnectionClosed(session, CloseStatus.SERVER_ERROR);
        if (session.isOpen()) {
            session.close(CloseStatus.SERVER_ERROR);
        }
    }

    private Map<String, Object> handlePayload(WebSocketSession session, Map<String, Object> payload) {
        String deviceId = text(payload.get("device_id"));
        if (!StringUtils.hasText(deviceId)) {
            deviceId = text(payload.get("deviceId"));
        }
        if (!StringUtils.hasText(deviceId)) {
            String queryDeviceId = query(session, "device_id");
            if (!StringUtils.hasText(queryDeviceId)) {
                queryDeviceId = query(session, "deviceId");
            }
            if (StringUtils.hasText(queryDeviceId)) {
                payload.put("device_id", queryDeviceId);
            }
        }
        return AiboxService.receiveMessage(payload);
    }

    private void handlePing(WebSocketSession session) throws Exception {
        Map<String, Object> payload = new HashMap<>();
        String deviceId = query(session, "device_id");
        if (StringUtils.hasText(deviceId)) {
            payload.put("device_id", deviceId);
            AiboxService.receiveHeartbeat(payload);
        }
        send(session, ok("pong", null));
    }

    private String query(WebSocketSession session, String key) {
        URI uri = session.getUri();
        if (uri == null) {
            return null;
        }
        return UriComponentsBuilder.fromUri(uri).build().getQueryParams().getFirst(key);
    }

    private void send(WebSocketSession session, Map<String, Object> payload) throws Exception {
        if (session.isOpen()) {
            session.sendMessage(new TextMessage(JSON.toJSONString(payload)));
        }
    }

    private Map<String, Object> ok(String message, Object data) {
        Map<String, Object> result = new HashMap<>();
        result.put("code", 0);
        result.put("msg", message);
        result.put("data", data);
        return result;
    }

    private Map<String, Object> fail(String message) {
        Map<String, Object> result = new HashMap<>();
        result.put("code", 500);
        result.put("msg", message);
        result.put("data", null);
        return result;
    }

    private String text(Object value) {
        return value == null ? null : String.valueOf(value);
    }
}
