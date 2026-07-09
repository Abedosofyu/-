# 本地 AIBOX 连接远程服务器方案

> 项目：公路养护智慧综合管控平台  
> 场景：平台已部署到服务器，本地 AIBOX 需要接入平台，实现报警上报、视频接入、工单形成与大屏展示。  
> 编制日期：2026-07-09

---

## 一、核心结论

本地 AIBOX 连接远程服务器的核心原则是：

```text
不是服务器主动连接本地 AIBOX，而是本地 AIBOX 主动访问服务器。
```

也就是：

```text
本地 AIBOX → 公网服务器 IP/域名 → 平台 Gateway → datarecept/aibox → 报警入库 → 工单形成 → 大屏展示
```

只要 AIBOX 所在网络可以访问服务器公网地址，报警数据就可以正常上报。

---

## 二、整体连接架构

```text
┌──────────────────────────────┐
│       本地养护路段现场        │
│                              │
│  摄像头 IPC                  │
│     ↓ RTSP/ONVIF             │
│  AIBOX AOX-H01               │
│     ↓ HTTP/WebSocket报警上报  │
│  现场路由器/4G/5G网络         │
└───────────────┬──────────────┘
                │ 公网访问
                ↓
┌──────────────────────────────┐
│        远程服务器/云服务器     │
│                              │
│  Nginx/Gateway               │
│     ↓                        │
│  datarecept/aibox            │
│     ↓                        │
│  b_alarm_event 报警事件       │
│     ↓                        │
│  b_workorder 自动工单         │
│     ↓                        │
│  大屏实时展示                 │
└──────────────────────────────┘
```

---

## 三、服务器侧准备

### 3.1 确认服务器访问地址

如果平台直接暴露 Gateway 端口，例如：

```text
公网 IP：1.2.3.4
Gateway 端口：8080
```

则 AIBOX 侧配置：

```text
HTTP 报警上报地址：
http://1.2.3.4:8080/datarecept/aibox/alarm

WebSocket 报警上报地址：
ws://1.2.3.4:8080/datarecept/aibox/ws?device_id=AOX-H01-001
```

如果使用域名和 HTTPS，例如：

```text
https://yh.example.com
```

则 AIBOX 侧配置：

```text
HTTP 报警上报地址：
https://yh.example.com/datarecept/aibox/alarm

WebSocket 报警上报地址：
wss://yh.example.com/datarecept/aibox/ws?device_id=AOX-H01-001
```

### 3.2 服务器端口开放

根据部署方式开放端口：

| 部署方式 | 需要开放端口 | 说明 |
|---|---:|---|
| 直接访问 Gateway | 8080 | AIBOX 直接访问平台后端 |
| Nginx HTTP 代理 | 80 | AIBOX 访问 Nginx，再转发到 Gateway |
| Nginx HTTPS 代理 | 443 | 推荐生产使用 |

需要检查：

1. 云服务器安全组是否放行端口。
2. 服务器系统防火墙是否放行端口。
3. Gateway 是否已配置 `/datarecept/aibox/**` 路由。
4. `datarecept` 服务是否正常启动。
5. AIBOX 接入接口是否免登录 Token。

---

## 四、Nginx 反向代理配置

如果平台通过 Nginx 暴露，必须支持 WebSocket，否则会出现：

```text
HTTP 报警能上报，但 WebSocket 长连接失败。
```

示例配置：

```nginx
server {
    listen 80;
    server_name yh.example.com;

    location /datarecept/aibox/ {
        proxy_pass http://127.0.0.1:8080/datarecept/aibox/;

        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";

        proxy_read_timeout 3600s;
        proxy_send_timeout 3600s;
    }

    location / {
        proxy_pass http://127.0.0.1:8080/;
    }
}
```

如果启用了 HTTPS，WebSocket 地址必须使用：

```text
wss://yh.example.com/datarecept/aibox/ws?device_id=AOX-H01-001
```

不能继续使用：

```text
ws://yh.example.com/...
```

---

## 五、本地 AIBOX 网络配置

### 5.1 方式一：AIBOX 接入现场路由器

这是最简单的方式。

```text
AIBOX → 现场路由器 → 互联网 → 服务器公网 IP
```

AIBOX 网络配置示例：

| 配置项 | 示例 |
|---|---|
| IP 地址 | 192.168.1.30 |
| 子网掩码 | 255.255.255.0 |
| 网关 | 192.168.1.1 |
| DNS | 114.114.114.114 |

关键要求：

```text
AIBOX 必须能访问服务器公网 IP 或域名。
```

### 5.2 方式二：AIBOX 接入 4G/5G 工业路由器

适合无固定宽带的养护现场。

```text
AIBOX → 4G/5G 工业路由器 → 互联网 → 服务器
```

这种方式用于报警上报没有问题，因为报警是 AIBOX 主动外连服务器。

### 5.3 方式三：VPN 专线打通现场与服务器

如果后续需要稳定访问现场视频流、远程维护 AIBOX、远程访问摄像头，建议使用 VPN。

```text
服务器内网：10.10.0.0/24
现场内网：192.168.10.0/24

通过 VPN 打通后：
服务器可以访问 AIBOX：192.168.10.30
服务器可以访问摄像头：192.168.10.101/102/103
```

优点：

- 稳定。
- 安全。
- 适合生产长期运行。

缺点：

- 部署复杂度高于公网直连。

---

## 六、AIBOX 后台配置

进入 AIBOX Web 后台：

```text
智能 → 数据上报
```

### 6.1 配置 HTTP 报警上报

如果使用服务器 IP：

```text
勾选：HTTP 连接
地址：http://服务器IP:8080/datarecept/aibox/alarm
```

如果使用 HTTPS 域名：

```text
勾选：HTTP 连接
地址：https://yh.example.com/datarecept/aibox/alarm
```

### 6.2 配置 WebSocket 长连接

如果使用服务器 IP：

```text
勾选：websocket 长连接
地址：ws://服务器IP:8080/datarecept/aibox/ws?device_id=AOX-H01-001
```

如果使用 HTTPS 域名：

```text
勾选：websocket 长连接
地址：wss://yh.example.com/datarecept/aibox/ws?device_id=AOX-H01-001
```

### 6.3 开启图片上传

必须开启：

```text
图片上传 / base64 图片上传
```

原因：

```text
报警截图是工单的证据。如果不开启图片上传，平台可以收到报警，但工单详情没有现场截图。
```

### 6.4 配置告警过滤间隔

建议配置：

```text
30 秒
```

作用：

```text
避免同一个未戴安全帽、区域入侵等事件连续生成多个重复工单。
```

---

## 七、平台侧必须提前配置的数据

AIBOX 能连接服务器，不代表工单一定能生成。平台必须提前配置设备、视频组和养护道班关系。

### 7.1 AIBOX 设备注册

示例：

```text
device_id = AOX-H01-001
设备名称 = 第1监控组-AIBOX
关联视频组 = 第1监控组
状态 = 启用
```

对应表：

```text
b_aibox_device
```

### 7.2 AIBOX 通道与摄像头关联

示例：

| AIBOX | 通道 | 摄像头 | 路段 |
|---|---:|---|---|
| AOX-H01-001 | 1 | CAM-A-1 | K120+500 上行 |
| AOX-H01-001 | 2 | CAM-B-1 | K120+500 下行 |
| AOX-H01-001 | 3 | CAM-C-1 | K120+500 辅助 |

对应表：

```text
b_video_group_camera
```

### 7.3 视频组与养护道班关联

这是工单自动派发的关键。

示例：

```text
第1监控组 → 养护一道班 → 监管部
```

对应表：

```text
b_video_group_dept
```

如果该关系未配置，会出现：

```text
报警能入库，但工单无法自动派发。
```

---

## 八、视频接入方案

报警和视频是两条独立通道，不能混在一起。

### 8.1 报警数据通道

```text
AIBOX → HTTP/WebSocket → 平台 datarecept/aibox → 报警事件 → 工单 → 大屏
```

该通道最容易打通，配置 URL 即可。

### 8.2 视频流通道

视频需要单独处理，推荐三种方式。

#### 方案 A：GB28181 接入，推荐生产使用

如果 AIBOX 或摄像头支持 GB28181：

```text
摄像头/AIBOX → GB28181 注册 → 平台流媒体服务 → HLS/FLV → 大屏播放
```

需要配置：

| 配置项 | 说明 |
|---|---|
| SIP 服务器 IP | 平台流媒体服务器 IP |
| SIP 端口 | 常见为 5060 |
| 设备国标编号 | 由平台生成或统一规划 |
| SIP 域 | 与平台配置一致 |
| 密码 | 与平台配置一致 |

#### 方案 B：RTSP 拉流转 HLS

如果 AIBOX 能提供 RTSP 地址：

```text
AIBOX RTSP → 流媒体服务器 → HLS → 大屏播放
```

注意：

```text
浏览器不能直接播放 RTSP，需要通过流媒体服务器转换为 HLS/FLV/WebRTC。
```

如果 AIBOX 在本地内网，服务器无法直接访问 `rtsp://192.168.x.x`，需要：

```text
VPN / 端口映射 / 现场流媒体推流
```

#### 方案 C：萤石云或第三方云平台中转，最省事

如果摄像头支持萤石云，或者基座已有萤石云接入能力，可以走：

```text
摄像头 → 萤石云 → 平台前端播放器 → 大屏展示
```

优点：

- 不需要打通现场内网。
- 实施最快。

缺点：

- 依赖第三方云平台。
- 可能存在延迟和费用。

---

## 九、最小可行联调步骤

建议不要一上来联调 30 台设备，先用 1 台 AIBOX 跑通完整链路。

### Step 1：测试服务器接口是否可访问

在 AIBOX 同网段电脑访问：

```text
http://服务器IP:8080/datarecept/aibox/alarm
```

结果判断：

| 结果 | 说明 |
|---|---|
| 返回 400/405 | 服务能访问，方法或参数不对，属于正常 |
| 返回 401 | Gateway 没有配置 AIBOX 免认证 |
| 连接超时 | 网络、端口、防火墙不通 |
| 404 | 路由或接口路径不对 |

### Step 2：用 Postman 模拟 AIBOX 报警

请求：

```http
POST http://服务器IP:8080/datarecept/aibox/alarm
Content-Type: application/json
```

Body：

```json
{
  "device_id": "AOX-H01-001",
  "channel_id": 1,
  "algorithm_type": "NO_HELMET",
  "alarm_time": "2026-07-09T13:30:00",
  "alarm_image": "",
  "confidence": 95.5,
  "detect_area": "K120+500养护作业区",
  "severity": 2
}
```

验证：

```text
1. datarecept 日志收到请求
2. b_alarm_event 新增报警记录
3. b_workorder 自动生成工单
4. 大屏出现报警信息
```

### Step 3：配置 AIBOX 真实上报 URL

AIBOX 后台配置：

```text
HTTP：
http://服务器IP:8080/datarecept/aibox/alarm

WebSocket：
ws://服务器IP:8080/datarecept/aibox/ws?device_id=AOX-H01-001
```

然后触发一次报警，例如未戴安全帽、区域入侵等。

### Step 4：抓取 AIBOX 实际 JSON

产品手册未明确所有 JSON 字段名，因此第一台 AIBOX 接入时必须记录原始报文。

需要根据真实报文修正：

```text
AiboxAlarmDTO
AiboxAlarmResolver
AiboxAlgorithmMapper
```

---

## 十、推荐落地顺序

建议按以下顺序实施：

```text
第一阶段：报警链路
AIBOX → HTTP报警 → 平台入库 → 自动工单 → 大屏展示

第二阶段：实时链路
AIBOX → WebSocket长连接 → 实时报警推送 → 大屏弹窗

第三阶段：视频链路
摄像头/AIBOX → GB28181/RTSP/萤石云 → 大屏视频展示

第四阶段：闭环链路
报警 → 工单 → 养护道班整改 → 监管审核 → 大屏闭环展示
```

优先打通：

```text
AIBOX → 报警 → 工单 → 大屏
```

因为本项目的核心落脚点是：

```text
工单形成 + 大屏信息展示
```

---

## 十一、现场实施清单

现场实施人员可按以下清单操作：

```text
1. 确认 AIBOX 能上网
2. 确认 AIBOX 能访问服务器 IP:端口
3. 登录 AIBOX 后台
4. 配置摄像头通道
5. 开启安全生产算法
6. 配置 HTTP 报警地址
7. 配置 WebSocket 报警地址
8. 开启 base64 图片上传
9. 告警过滤间隔设置为 30 秒
10. 平台注册 AIBOX 设备 ID
11. 平台配置 AIBOX → 视频组 → 养护道班
12. 触发测试报警
13. 验证报警入库
14. 验证工单生成
15. 验证大屏展示
```

---

## 十二、常见问题排查

| 问题 | 现象 | 处理方式 |
|---|---|---|
| 服务器端口未开放 | AIBOX 连接超时 | 放行 8080/80/443 |
| Nginx 未配置 WebSocket | HTTP 能通，WebSocket 失败 | 添加 Upgrade/Connection 配置 |
| AIBOX 没有外网 | 无法访问服务器 | 配置网关、DNS 或 4G 路由 |
| device_id 未注册 | 平台拒收报警 | 在平台注册 AIBOX 设备 |
| JSON 字段不一致 | 收到报文但解析失败 | 记录原始 JSON，修正 DTO |
| 图片上传未开启 | 工单没有报警截图 | AIBOX 开启 base64 图片上传 |
| 视频组-道班未配置 | 有报警但无工单 | 配置 `b_video_group_dept` |
| RTSP 是内网地址 | 服务器拉不到视频 | 使用 VPN、GB28181 或萤石云 |
| Gateway 未免认证 | 返回 401 | 配置 `/datarecept/aibox/**` 免认证路由 |

---

## 十三、最终建议

当前平台已经部署到服务器，建议采用以下方案快速落地：

```text
报警接入：AIBOX 主动上报到服务器公网 HTTP/WebSocket 接口
视频接入：优先使用萤石云或 GB28181，后续再优化 VPN/专线
业务闭环：报警入库后自动生成工单，并推送到大屏展示
```

优先级如下：

| 优先级 | 内容 | 目标 |
|---|---|---|
| P0 | AIBOX HTTP 报警上报 | 先让报警进入平台 |
| P0 | 自动生成工单 | 打通核心业务闭环 |
| P1 | WebSocket 实时报警 | 实现大屏实时弹窗 |
| P1 | 图片上传 | 完善工单证据链 |
| P2 | 视频流接入 | 实现实时画面展示 |
| P2 | VPN/专线优化 | 提升视频稳定性 |

最终目标：

```text
本地 AIBOX 报警和视频数据稳定接入远程平台，支撑公路养护智慧综合管控平台的工单形成和大屏信息展示。
```
