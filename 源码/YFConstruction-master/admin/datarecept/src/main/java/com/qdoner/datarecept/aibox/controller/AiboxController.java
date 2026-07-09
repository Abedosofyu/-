package com.qdoner.datarecept.aibox.controller;

import com.kakarote.core.common.Result;
import com.qdoner.datarecept.aibox.service.AiboxService;
import io.swagger.annotations.ApiOperation;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping({"/aibox", "/datarecept/aibox"})
public class AiboxController {

    @Autowired
    private AiboxService aiboxService;

    @PostMapping("/alarm")
    @ApiOperation("AIBOX报警上报")
    public Result<Map<String, Object>> alarm(@RequestBody Map<String, Object> payload) {
        return Result.ok(aiboxService.receiveAlarm(payload));
    }

    @PostMapping("/heartbeat")
    @ApiOperation("AIBOX心跳上报")
    public Result<Map<String, Object>> heartbeat(@RequestBody Map<String, Object> payload) {
        return Result.ok(aiboxService.receiveHeartbeat(payload));
    }

    @PostMapping("/message")
    @ApiOperation("AIBOX通用消息上报")
    public Result<Map<String, Object>> message(@RequestBody Map<String, Object> payload) {
        return Result.ok(aiboxService.receiveMessage(payload));
    }
}
