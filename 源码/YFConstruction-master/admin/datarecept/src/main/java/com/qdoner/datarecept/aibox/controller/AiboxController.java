package com.qdoner.datarecept.aibox.controller;

import com.kakarote.core.common.Result;
import com.qdoner.datarecept.aibox.service.AiboxService;
import com.qdoner.datarecept.aibox.service.impl.AiboxServiceImpl;
import io.swagger.annotations.ApiOperation;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.nio.file.Files;
import java.nio.file.Path;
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

    @GetMapping("/image/{date}/{fileName:.+}")
    @ApiOperation("AIBOX报警截图")
    public ResponseEntity<Resource> image(@PathVariable String date, @PathVariable String fileName) throws Exception {
        Path root = AiboxServiceImpl.imageRootPath();
        Path image = root.resolve(date).resolve(fileName).normalize();
        if (!image.startsWith(root) || !Files.exists(image)) {
            return ResponseEntity.notFound().build();
        }
        String contentType = Files.probeContentType(image);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(contentType == null ? MediaType.IMAGE_JPEG_VALUE : contentType))
                .body(new FileSystemResource(image.toFile()));
    }
}
