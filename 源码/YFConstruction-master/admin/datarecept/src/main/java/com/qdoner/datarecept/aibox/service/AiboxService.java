package com.qdoner.datarecept.aibox.service;

import java.util.Map;

public interface AiboxService {

    Map<String, Object> receiveAlarm(Map<String, Object> payload);

    Map<String, Object> receiveHeartbeat(Map<String, Object> payload);

    Map<String, Object> receiveMessage(Map<String, Object> payload);

    int markOfflineDevices();
}
