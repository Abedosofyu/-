package com.qdoner.datarecept.aibox.job;

import com.qdoner.datarecept.aibox.service.AiboxService;
import com.xxl.job.core.context.XxlJobHelper;
import com.xxl.job.core.handler.annotation.XxlJob;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

@Component
public class AiboxHeartbeatJob {

    @Autowired
    private AiboxService aiboxService;

    @XxlJob("aiboxHeartbeatOfflineJob")
    public void aiboxHeartbeatOfflineJob() {
        int count = aiboxService.markOfflineDevices();
        XxlJobHelper.handleSuccess("AIBOX离线检测完成，离线设备数:" + count);
    }
}
