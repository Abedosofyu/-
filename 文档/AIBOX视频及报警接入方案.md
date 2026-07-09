# 公路养护智慧综合管控平台——AIBOX视频及报警接入方案

> 编制日期：2026-07-09
> 基于文档：AIBOX摇光智能盒AOX-H01(-AD)@SF-HD产品手册 v1.00
> ⭐核心定位：接入方案的目标是打通"视频采集→AI识别→报警生成→⭐工单形成→⭐大屏展示"流转链的前三段
> 约束：本次仅输出文档与开发要求，不对基座代码做实际修改

---

## 一、接入方案总览

### 1.1 接入目标

将AIBOX摇光智能盒AOX-H01接入公路养护智慧综合管控平台，实现：

- **视频接入**：AIBOX管理的摄像头实时视频流→平台大屏实时预览+报警回放截图
- **报警接入**：AIBOX AI算法识别结果→平台报警事件→⭐工单自动生成→⭐大屏实时告警

### 1.2 双通道架构

AIBOX与平台之间有**两条独立数据通道**，互不依赖：

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        双通道架构                                            │
│                                                                             │
│  通道A: 报警数据通道 (AIBOX → 平台)                                          │
│  ┌──────────┐     HTTP POST / WebSocket长连接     ┌──────────────────┐      │
│  │ AIBOX    │ ──────────────────────────────────→ │ datarecept/aibox │      │
│  │ AOX-H01  │     JSON报警数据(含base64截图)       │ (数据接收模块)    │      │
│  └──────────┘                                      └──────────────────┘      │
│                                                                             │
│  通道B: 视频流通道 (摄像头 → AIBOX → 平台前端)                                │
│  ┌──────────┐     RTSP/TCP/UDP     ┌──────────┐     GB28181/HLS     ┌─────┐│
│  │ 摄像头   │ ──────────────────→ │ AIBOX    │ ────────────────→ │前端  ││
│  │ (IPC)    │     视频流          │ (通道转发) │     视频流       │大屏  ││
│  └──────────┘                     └──────────┘                   └─────┘│
│                                                                             │
│  ⭐ 两条通道独立运行，报警通道断线不影响视频预览，反之亦然                      │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 1.3 关键前置条件

| 序号 | 前置条件 | 说明 | 状态 |
|------|---------|------|------|
| 1 | AIBOX设备物理部署 | 每个养护路段部署1台AOX-H01，接入3路摄像头 | 需现场实施 |
| 2 | 网络连通性 | AIBOX与平台服务器网络互通(能ping通) | 需网络配置 |
| 3 | 摄像头已配置 | 每路摄像头IP/端口/用户名/密码已知 | 需现场采集 |
| 4 | 视频组-道班关联已录入 | b_video_group_dept表30组数据已填充 | 需平台配置 |
| 5 | AIBOX设备已注册 | b_aibox_device表已有设备记录 | 需平台配置 |
| 6 | 算法模式已确定 | 消防应急/安全生产模式选择已确认 | 需业务确认 |

---

## 二、AIBOX设备侧配置方案（基于产品手册）

### 2.1 设备登录与网络配置

#### 2.1.1 初次登录

根据产品手册，AIBOX默认配置如下：

| 参数 | 默认值 |
|------|-------|
| 默认IP | 192.168.1.30 |
| 子网掩码 | 255.255.255.0 |
| 默认用户名 | admin |
| 默认密码 | 123456 |
| 浏览器要求 | Chrome（不支持IE） |
| 推荐分辨率 | 1920×1080 |

**操作步骤**：

```
Step 1: 将AIBOX通过网线与电脑直连（或通过交换机/路由器连接）
Step 2: 确保设备与计算机能ping通（ping 192.168.1.30）
Step 3: Chrome浏览器访问 http://192.168.1.30
Step 4: 输入用户名admin、密码123456，点击登录
Step 5: ⭐首次登录后必须修改默认密码（≥8位强密码）
```

#### 2.1.2 网络配置

**操作路径**：配置 → 网络配置

**配置要点**：

```
1. 将AIBOX IP地址改为平台服务器所在网段的静态IP
   └─ 例：平台服务器IP = 10.0.1.100，则AIBOX改为 10.0.1.XXX
   └─ 必须保证AIBOX与平台服务器在同一网段或路由可达

2. 配置子网掩码、默认网关、DNS服务器

3. 点击"静态地址设置" → 点击"保存"

4. ⭐修改IP后需用新IP重新登录Web界面

5. 验证连通性：从AIBOX所在网段ping平台服务器IP
```

**公路养护场景IP规划建议**：

```
AIBOX设备IP分配规则:
  ├─ 每台AIBOX对应1个视频组(3路摄像头)
  ├─ IP段: 10.0.2.X (X = 视频组编号, 1-30)
  └─ 例: 视频组1的AIBOX → 10.0.2.1
        视频组2的AIBOX → 10.0.2.2
        ...
        视频组30的AIBOX → 10.0.2.30

平台服务器IP: 10.0.1.100 (内网)
```

#### 2.1.3 IP冲突排查

根据产品手册第10章异常问题：

```
排查步骤:
  1. 查看网卡灯是否正常闪烁
  2. 查看网线是否接触不良
  3. 同网段: ping 192.168.1.XXX 查找无人使用的IP
  4. 不同网段: 修改PC端IP使其与AIBOX同网段，登录后修改AIBOX IP为目标网段
```

### 2.2 视频通道配置

**操作路径**：配置 → 视频通道 → 增加

**每台AIBOX配置3路摄像头通道**（对应1个视频组的3个监控位）：

```
通道添加步骤:
  1. 点击"增加"按钮
  2. 填写摄像头信息:
     ├─ IP地址: 摄像头实际IP (如 10.0.3.1)
     ├─ 端口: 默认80
     ├─ 用户名: 摄像头登录用户名
     ├─ 密码: 摄像头登录密码
     ├─ 传输协议: TCP（推荐，更稳定）或UDP
  3. 点击"获取设备信息"验证摄像头连通性
  4. 点击"主码流"获取RTSP流地址（用于平台视频预览）
  5. 点击"确定"完成添加

每台AIBOX重复3次，添加3路摄像头:
  ├─ 通道1 → 视频组监控位A (如: K120+500上行方向)
  ├─ 通道2 → 视频组监控位B (如: K120+500下行方向)
  ├─ 通道3 → 视频组监控位C (如: K120+500辅助视角)
```

**通道与视频组映射表**（需同步录入平台b_video_group_camera表）：

```
┌──────────────────────────────────────────────────────────────────┐
│  AIBOX设备ID    │  通道号  │  摄像头IP  │  监控位编号 │  位置描述  │
├──────────────────────────────────────────────────────────────────┤
│  AOX-H01-001   │  1      │ 10.0.3.1  │  CAM-A-1   │ K120+500上行│
│  AOX-H01-001   │  2      │ 10.0.3.2  │  CAM-B-1   │ K120+500下行│
│  AOX-H01-001   │  3      │ 10.0.3.3  │  CAM-C-1   │ K120+500辅助│
│  ...           │  ...    │  ...      │  ...       │  ...        │
│  AOX-H01-030   │  1      │ 10.0.33.1 │  CAM-A-30  │ K150+800上行│
│  AOX-H01-030   │  2      │ 10.0.33.2 │  CAM-B-30  │ K150+800下行│
│  AOX-H01-030   │  3      │ 10.0.33.3 │  CAM-C-30  │ K150+800辅助│
└──────────────────────────────────────────────────────────────────┘
```

### 2.3 算法模式选择与配置

根据产品手册，AIBOX支持**两种算法模式**，需根据公路养护场景选择：

#### 2.3.1 模式对比与选择

| 维度 | 消防应急模式 | 安全生产模式 | 公路养护场景推荐 |
|------|------------|------------|----------------|
| 算法类型 | 烟火检测、消防通道占用、物品遗留拿取、口罩检测、区域入侵、离岗检测、睡岗检测、值岗检测 | 未戴安全帽、区域入侵、吸烟检测、打电话检测、未穿工服、人脸识别+行为比对 | ⭐**安全生产模式**（主选） |
| 适用场景 | 消防/火灾应急监控 | 人员安全行为监管 | 公路养护重点关注人员安全违规 |
| 附加配置 | 无特殊要求 | 工服库管理需额外配置 | 需配置养护工服库 |
| 算法切换路径 | 智能 → 算法切换 → 选择消防应急类 → 保存 | 智能 → 算法切换 → 选择安全生产类 → 保存 | 切换至安全生产模式 |

**⭐推荐方案：安全生产模式为主，特定路段可叠加消防应急模式**

- **安全生产模式**：覆盖养护人员安全违规检测（未戴安全帽、吸烟、打电话、未穿工服、区域入侵）
- **消防应急模式**：仅在隧道段、加油站附近路段叠加使用（烟火检测、消防通道占用）

#### 2.3.2 安全生产模式配置步骤

**操作路径**：智能 → 算法切换 → 选择安全生产类 → 保存

**智能配置界面**（安全生产模式）：

```
Step 1: 切换至安全生产模式
  └─ 点击"算法切换" → 选择"安全生产类" → 点击"保存"
  └─ 配置界面变更为安全生产智能配置界面

Step 2: 选择通道并绘制检测区域
  └─ 选择需要配置的通道(通道1/2/3)
  └─ 默认绘制全屏检测区域
  └─ 或自定义绘制4-6点区域（点击绘制规则→按需求绘制→点击起始点闭合）

Step 3: 勾选所需算法业务
  └─ ⭐公路养护核心算法:
     ├─ ✅ 未戴安全帽检测 (HELMET) → ⭐必选，养护人员安全帽监管
     ├─ ✅ 区域入侵检测 (INTRUSION) → ⭐必选，非授权人员进入养护作业区
     ├─ ✅ 吸烟检测 (SMOKING) → 推荐，养护路段禁止吸烟
     ├─ ✅ 打电话检测 (PHONE_CALL) → 推荐，作业期间禁止打电话
     ├─ ✅ 未穿工服检测 (WORK_CLOTHES) → ⭐必选，需先配置工服库
     ├─ ✅ 离岗检测 (LEAVE_DUTY) → 可选，养护人员离岗监管
     ├─ ✅ 睡岗检测 (SLEEP_DUTY) → 可选（触发时间需≥50s）
  └─ 支持同时勾选多种算法，多种算法同时分析
  └─ 点击"确认"，任务下发成功，算法开始分析

Step 4: 配置工服库（未穿工服检测前置条件）
  └─ 工服库管理 → 点击+号添加工服库 → 命名"养护工服库"
  └─ 选中工服库 → 点击新增 → 添加养护工服照片(按要求导入)
  └─ 勾选"工服库使能" → 选择"养护工服库" → 点击确认
```

#### 2.3.3 消防应急模式配置步骤（特定路段叠加）

```
Step 1: 切换至消防应急模式（仅隧道段/加油站附近AIBOX）
  └─ 点击"算法切换" → 选择"消防应急类" → 点击"保存"

Step 2: 绘制区域并勾选算法
  ├─ ✅ 烟火检测 (SMOKE_FIRE) → ⭐隧道段必选
  ├─ ✅ 消防通道占用 (FIRE_CHANNEL) → 隧道段/加油站附近必选
  ├─ ✅ 物品遗留拿取 (ITEM_REMAIN) → 可选
  └─ 点击"确认"

Step 3: 睡岗/离岗配置（触发时间≥50s）
```

### 2.4 数据上报配置（⭐报警接入核心）

**操作路径**：智能 → 数据上报

根据产品手册第3.4节，AIBOX支持**WebSocket长连接**和**HTTP连接**两种上报方式，**可同时选择两种**。

#### 2.4.1 上报方式选择建议

| 方式 | 优势 | 劣势 | 适用场景 | ⭐推荐 |
|------|------|------|---------|-------|
| WebSocket长连接 | 实时性强、连接持久、低延迟 | 断线需重连、服务端需维护连接状态 | 实时报警推送 | ⭐**首选** |
| HTTP连接 | 实现简单、无需维护连接、天然解耦 | 每次请求需建TCP连接、延迟略高 | 兼容性备选 | ⭐**同时开启** |
| 同时选择两种 | 双通道冗余、最大可靠性 | 服务端需同时支持两种 | ⭐**生产环境推荐** | ⭐⭐⭐ |

**⭐最终推荐：同时开启WebSocket和HTTP两种上报方式**

- WebSocket为主通道（实时报警）
- HTTP为备用通道（WebSocket断线时自动降级）
- 平台侧datarecept模块需同时实现两种接收接口

#### 2.4.2 配置步骤

```
Step 1: 进入数据上报配置页面
  └─ 点击"智能" → "数据上报"

Step 2: 配置WebSocket上报
  ├─ 勾选"websocket长连接"
  ├─ URL填写: ws://<平台服务器IP>:<端口>/datarecept/aibox/ws
  └─ 例: ws://10.0.1.100:8080/datarecept/aibox/ws

Step 3: 配置HTTP上报
  ├─ 勾选"HTTP连接"
  ├─ URL填写: http://<平台服务器IP>:<端口>/datarecept/aibox/alarm
  └─ 例: http://10.0.1.100:8080/datarecept/aibox/alarm

Step 4: 配置告警过滤时间间隔
  ├─ ⭐建议设置: 30秒（过滤频繁重复报警）
  └─ 使能打开 → 开始过滤上报数据
  └─ 同一算法类型+同一通道，30秒内只上报1次

Step 5: 开启图片上传(base64)
  ├─ ⭐必须开启（工单需要违规截图作为证据）
  └─ 默认不上传图片，需手动开启
  └─ 开启后报警数据中包含base64编码的违规截图

Step 6: 点击"保存"完成配置
```

#### 2.4.3 30台AIBOX统一配置参数表

| 参数 | 配置值 | 说明 |
|------|-------|------|
| WebSocket URL | ws://10.0.1.100:8080/datarecept/aibox/ws | 所有AIBOX统一指向平台服务器 |
| HTTP URL | http://10.0.1.100:8080/datarecept/aibox/alarm | 所有AIBOX统一指向平台服务器 |
| 告警过滤间隔 | 30秒 | 防止同一违规连续上报 |
| 图片上传(base64) | 开启 | ⭐工单证据必需 |
| 算法模式 | 安全生产类（多数）/ 消防应急类（隧道段） | 按路段特点区分 |

### 2.5 告警布防配置（可选但⭐推荐配置）

**操作路径**：智能 → 布防联动

根据产品手册第5章，告警布防是**可选配置**，不配置默认全天开启。但公路养护场景建议按养护作业时段配置布防计划。

#### 2.5.1 布防计划配置

```
配置步骤（以安全生产类安全帽检测为例）:
  1. 点击"智能" → "布防联动"
  2. 选择通道(通道1/2/3)
  3. 选择"安全生产类配置"
  4. 选择"安全帽识别"
  5. 配置布防计划:
     ├─ ⭐公路养护场景建议布防时段:
     │   ├─ 常规养护路段: 全天24小时布防（7×24）
     │   ├─ 施工作业区: 仅作业时段布防（如07:00-19:00）
     │   └─ 隧道段: 全天24小时布防
     ├─ 默认全天布防，也可自定义时段
     └─ 设置完成后点击"确定"

  6. 联动计划配置:
     └─ 选择联动计划 → 点击确认
     └─ 联动计划指定报警后的动作（上报数据就是联动动作之一）
```

#### 2.5.2 各算法布防时段建议

| 算法 | 常规路段 | 施工作业区 | 隧道段 | 加油站附近 |
|------|---------|----------|--------|-----------|
| 未戴安全帽 | 07:00-19:00 | 07:00-19:00 | 24h | 07:00-19:00 |
| 区域入侵 | 24h | 07:00-19:00 | 24h | 24h |
| 吸烟检测 | 07:00-19:00 | 07:00-19:00 | 24h | 24h |
| 烟火检测 | — | — | 24h ⭐ | 24h ⭐ |
| 消防通道占用 | — | — | 24h ⭐ | 24h ⭐ |
| 离岗/睡岗 | 07:00-19:00 | 07:00-19:00 | 24h | — |

---

## 三、平台侧接入代码开发方案

### 3.1 datarecept模块新增aibox子包

基于基座源码的datarecept模块，新增AIBOX数据接收子包：

```
com.qdoner.datarecept/
├── aibox/                           # ⭐新增子包
│   ├── controller/
│   │   ├── AiboxDataReceptController     # HTTP报警数据接收接口
│   │   │   ├── POST /aibox/alarm         # 接收HTTP上报的报警JSON
│   │   │   ├── POST /aibox/video         # 接收HTTP上报的视频数据(可选)
│   │   │   └─ GET  /aibox/heartbeat      # HTTP心跳接收(备选)
│   │   │
│   │   └── AiboxWebSocketHandler         # WebSocket长连接处理器
│   │       ├── afterConnectionEstablished  # 连接建立: 校验device_id
│   │       ├── handleTextMessage           # 消息处理: 按type分发
│   │       ├── afterConnectionClosed       # 连接关闭: 标记设备离线
│   │       └─ handleTransportError         # 传输错误: 记录日志
│   │
│   ├── resolver/
│   │   ├── AiboxAlarmResolver.java        # ⭐报警数据解析器
│   │   │   ├── 解析algorithm_type → 映射为平台算法编码
│   │   │   ├── 解析severity → 映射为平台严重等级
│   │   │   ├── 解析alarm_image(base64) → 存储为报警截图
│   │   │   ├── 解析channel_id → 关联视频组监控位
│   │   │   └─ 解析detect_area → 关联养护路段桩号
│   │   │
│   │   ├── AiboxVideoResolver.java        # 视频数据解析器
│   │   ├── AiboxHeartbeatResolver.java    # 心跳数据解析器
│   │   └─ AiboxDataResolverFactory.java   # 解析器工厂(按type分发)
│   │
│   ├── service/
│   │   ├── IAiboxDataProcessService.java  # ⭐核心: 解析→校验→入库→触发工单
│   │   ├── IAiboxAlarmPushService.java    # 报警推送至alarmcenter模块
│   │   ├── IAiboxDeviceService.java       # 设备在线状态管理
│   │   │
│   ├── service/impl/
│   │   ├── AiboxDataProcessServiceImpl.java
│   │   │   ├── processAlarm()             # ⭐报警处理主方法
│   │   │   ├── processVideo()             # 视频数据处理
│   │   │   ├── processHeartbeat()         # 心跳处理+设备状态更新
│   │   │   ├── validateDevice()           # 校验device_id有效性
│   │   │   ├── resolveGroupMapping()      # ⭐关联视频组-道班映射
│   │   │   └─ deduplicateAlarm()          # 报警去重(基于30s间隔)
│   │   │
│   │   ├── AiboxAlarmPushServiceImpl.java  # Feign调用build/alarmcenter
│   │   ├── AiboxDeviceServiceImpl.java     # 设备在线状态CRUD
│   │   │
│   ├── config/
│   │   ├── AiboxWebSocketConfig.java      # WebSocket服务端配置
│   │   │   ├── registerWebSocketHandlers  # 注册/ws路径
│   │   │   ├── setAllowedOrigins          # 允许AIBOX跨域
│   │   │   └─ 配置心跳检测间隔(60s)
│   │   │
│   │   └── AiboxProperties.java          # AIBOX配置参数
│   │       ├── alarm-dedup-interval       # 报警去重间隔(默认30s)
│   │       ├── alarm-image-save-path      # 截图存储路径
│   │       ├── websocket-max-connections  # 最大WebSocket连接数(≥30)
│   │       └─ device-offline-threshold    # 设备离线判定阈值(默认3次心跳丢失)
│   │
│   └── dto/
│   │   ├── AiboxAlarmDTO.java            # 报警数据传输对象
│   │   │   ├── device_id                 # AIBOX设备ID
│   │   │   ├── channel_id                # 视频通道编号(1-3)
│   │   │   ├── algorithm_type            # 算法类型编码(如NO_HELMET)
│   │   │   ├── alarm_time                # 报警时间(ISO 8601)
│   │   │   ├── alarm_image               # 报警截图(base64编码)
│   │   │   ├── confidence                # 检测置信度(0-100)
│   │   │   ├── detect_area               # 检测区域名称
│   │   │   ├── severity                  # 严重等级(1-4)
│   │   │   ├── video_clip_url            # 视频片段URL(可选)
│   │   │   └─ location                   # 位置信息(经纬度+描述)
│   │   │
│   │   ├── AiboxVideoDTO.java            # 视频数据传输对象
│   │   ├── AiboxHeartbeatDTO.java        # 心跳数据传输对象
│   │   ├── AiboxDeviceInfoDTO.java       # 设备信息传输对象
│   │   └─ AiboxResponseDTO.java          # 平台响应DTO
```

### 3.2 报警数据处理核心逻辑（AiboxDataProcessServiceImpl）

```java
/**
 * ⭐报警处理主方法——这是流转链从"AI识别"到"⭐工单形成"的关键桥梁
 * 处理链路: 接收JSON → 解析 → 校验 → 去重 → 入库 → 关联视频组 → 触发工单 → 推送大屏
 */
public AiboxResponseDTO processAlarm(AiboxAlarmDTO alarmDTO) {

    // ========== Step 1: 校验设备有效性 ==========
    AiboxDevice device = aiboxDeviceMapper.selectByDeviceId(alarmDTO.getDevice_id());
    if (device == null) {
        log.warn("AIBOX设备未注册: {}", alarmDTO.getDevice_id());
        return AiboxResponseDTO.fail("设备未注册");
    }
    if (device.getStatus() != 1) { // 设备未启用
        log.warn("AIBOX设备未启用: {}", alarmDTO.getDevice_id());
        return AiboxResponseDTO.fail("设备未启用");
    }

    // ========== Step 2: 报警去重（基于30秒间隔） ==========
    // 查询最近30秒内同设备+同通道+同算法类型的报警
    Date dedupThreshold = DateUtils.addSeconds(new Date(), -alarmProperties.getAlarmDedupInterval());
    int recentCount = alarmEventMapper.countRecentAlarm(
        alarmDTO.getDevice_id(),
        alarmDTO.getChannel_id(),
        alarmDTO.getAlgorithm_type(),
        dedupThreshold
    );
    if (recentCount > 0) {
        log.info("报警去重: 设备{}通道{}算法{}在{}秒内已上报，跳过",
            alarmDTO.getDevice_id(), alarmDTO.getChannel_id(),
            alarmDTO.getAlgorithm_type(), alarmProperties.getAlarmDedupInterval());
        return AiboxResponseDTO.success("去重跳过");
    }

    // ========== Step 3: 解析算法类型 → 平台编码映射 ==========
    String platformAlgorithmCode = AiboxAlgorithmMapper.toPlatformCode(
        alarmDTO.getAlgorithm_type()
    );
    // 映射规则见 3.5节 算法类型编码映射表

    // ========== Step 4: 解析严重等级 ==========
    int platformSeverity = resolveSeverity(alarmDTO);
    // 映射规则:
    //   confidence >= 90 → severity_level = 3(高)
    //   confidence >= 70 → severity_level = 2(中)
    //   confidence < 70  → severity_level = 1(低)
    //   烟火检测 → 自动升级为 severity_level = 4(紧急)

    // ========== Step 5: ⭐关联视频组-养护道班映射 ==========
    // device_id → 查询b_aibox_device → group_id
    // group_id → 查询b_video_group_dept → assign_dept_id(整改道班) + audit_dept_id(审核部门)
    Long groupId = device.getGroupId(); // AIBOX设备关联的视频组ID
    VideoGroupDept groupDept = videoGroupDeptMapper.selectByGroupId(groupId);
    if (groupDept == null) {
        log.error("⭐视频组-道班关联未配置: groupId={}", groupId);
        return AiboxResponseDTO.fail("视频组-道班关联未配置");
    }

    // ========== Step 6: 保存报警截图(base64 → 文件) ==========
    String imagePath = null;
    if (alarmDTO.getAlarm_image() != null && !alarmDTO.getAlarm_image().isEmpty()) {
        imagePath = saveAlarmImage(alarmDTO.getAlarm_image(), alarmDTO.getDevice_id());
        // base64解码 → 存储到alarm_image_save_path → 返回文件路径
    }

    // ========== Step 7: 入库b_alarm_event ==========
    AlarmEvent alarmEvent = new AlarmEvent();
    alarmEvent.setEventCode(IdWorker.get32UUID()); // 随机唯一编码
    alarmEvent.setAiboxId(alarmDTO.getDevice_id());
    alarmEvent.setChannelId(alarmDTO.getChannel_id());
    alarmEvent.setAlgorithmCode(platformAlgorithmCode);
    alarmEvent.setAlgorithmName(AiboxAlgorithmMapper.toName(platformAlgorithmCode));
    alarmEvent.setSeverityLevel(platformSeverity);
    alarmEvent.setAlarmTime(alarmDTO.getAlarm_time());
    alarmEvent.setAlarmImage(imagePath);
    alarmEvent.setConfidence(alarmDTO.getConfidence());
    alarmEvent.setDetectArea(alarmDTO.getDetect_area());
    alarmEvent.setGroupId(groupId);
    alarmEvent.setGroupNo(device.getGroupNo()); // 视频组编号(如"第1监控组")
    alarmEvent.setStatus(0); // 0=待处理
    alarmEvent.setTenantId(device.getTenantId());
    alarmEvent.setProjectId(device.getProjectId());
    alarmEventMapper.insert(alarmEvent);

    // ========== Step 8: ⭐触发工单自动生成(Feign调用) ==========
    // 仅 severity_level ≥ 2 的报警才自动生成工单
    if (platformSeverity >= 2) {
        WorkorderCreateBO createBO = new WorkorderCreateBO();
        createBO.setAlarmEventId(alarmEvent.getId());
        createBO.setGroupId(groupId);
        createBO.setAssignDeptId(groupDept.getAssignDeptId());  // ⭐整改道班
        createBO.setAuditDeptId(groupDept.getAuditDeptId());    // ⭐审核部门
        createBO.setDeadlineHours(groupDept.getDeadlineHours()); // ⭐整改时限
        createBO.setSourceType(1); // 1=AI自动识别
        createBO.setOrderType(resolveOrderType(platformAlgorithmCode));

        Result<WorkorderVO> result = workorderFeignClient.autoCreateWorkorder(createBO);
        // ⭐ 工单创建成功 → 返回workorder_id + workorder_code
    }

    // ========== Step 9: 推送通知 ==========
    // Socket.IO推送大屏实时告警
    socketIOService.pushEvent("ALARM_NEW", alarmEvent);
    // APP推送至整改道班责任人
    messageFeignClient.pushWorkorderNotice(alarmEvent, groupDept);

    // ========== Step 10: 返回响应 ==========
    AiboxResponseDTO response = new AiboxResponseDTO();
    response.setCode(0);
    response.setMsg("success");
    response.setData(Map.of(
        "event_id", alarmEvent.getId(),
        "workorder_id", workorderId,
        "workorder_code", workorderCode
    ));
    return response;
}
```

### 3.3 WebSocket长连接处理逻辑

```java
/**
 * AIBOX WebSocket连接处理器
 * 每台AIBOX建立1个WebSocket长连接，30台设备共30个连接
 */
@Component
public class AiboxWebSocketHandler extends TextWebSocketHandler {

    // 连接建立: 校验设备身份
    @Override
    public void afterConnectionEstablished(WebSocketSession session) {
        String deviceId = extractDeviceId(session); // 从URL参数提取
        AiboxDevice device = aiboxDeviceMapper.selectByDeviceId(deviceId);
        if (device == null) {
            session.close(CloseStatus.POLICY_VIOLATION); // 设备未注册，拒绝连接
            return;
        }
        // 记录设备在线状态
        device.setOnlineStatus(1); // 1=在线
        device.setLastHeartbeatTime(new Date());
        device.setWebSocketSessionId(session.getId());
        aiboxDeviceMapper.updateById(device);
        // 存入连接池(ConcurrentHashMap<deviceId, session>)
        connectionPool.put(deviceId, session);
        log.info("AIBOX WebSocket连接建立: deviceId={}", deviceId);
    }

    // 消息处理: 按type分发
    @Override
    protected void handleTextMessage(WebSocketSession session, TextMessage message) {
        String payload = message.getPayload();
        JSONObject json = JSON.parseObject(payload);
        String type = json.getString("type");

        switch (type) {
            case "alarm":
                // ⭐报警消息 → 调用processAlarm处理链路
                AiboxAlarmDTO alarmDTO = JSON.parseObject(
                    json.getString("data"), AiboxAlarmDTO.class
                );
                alarmDTO.setDevice_id(json.getString("device_id"));
                alarmDTO.setChannel_id(json.getIntValue("channel_id"));
                aiboxDataProcessService.processAlarm(alarmDTO);
                break;

            case "heartbeat":
                // 心跳消息 → 更新设备在线状态
                String deviceId = json.getString("device_id");
                AiboxDevice device = aiboxDeviceMapper.selectByDeviceId(deviceId);
                device.setLastHeartbeatTime(new Date());
                device.setOnlineStatus(1);
                aiboxDeviceMapper.updateById(device);
                // 回复心跳确认
                session.sendMessage(new TextMessage("{\"type\":\"heartbeat_ack\",\"timestamp\":\"" + new Date() + "\"}"));
                break;

            case "video":
                // 视频数据(可选)
                AiboxVideoDTO videoDTO = JSON.parseObject(
                    json.getString("data"), AiboxVideoDTO.class
                );
                aiboxDataProcessService.processVideo(videoDTO);
                break;

            default:
                log.warn("未知消息类型: {}", type);
        }
    }

    // 连接关闭: 标记设备离线
    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        String deviceId = extractDeviceId(session);
        connectionPool.remove(deviceId);
        AiboxDevice device = aiboxDeviceMapper.selectByDeviceId(deviceId);
        if (device != null) {
            device.setOnlineStatus(0); // 0=离线
            aiboxDeviceMapper.updateById(device);
        }
        log.warn("AIBOX WebSocket连接关闭: deviceId={}, reason={}", deviceId, status);
    }
}
```

### 3.4 Gateway免认证路由配置

AIBOX设备没有OAuth2 Token，需要免认证直接访问datarecept接口：

```sql
-- 向wk_nacos.config_info_route表插入路由规则
INSERT INTO config_info_route (route_id, uri, predicates, filters, orders, description, metadata)
VALUES 
('aibox_http_route', 'lb://datarecept', 
 '[{"name":"Path","args":{"pattern":"/datarecept/aibox/**"}}]',
 '[{"name":"StripPrefix","args":{"parts":1}}]',
 0, 'AIBOX HTTP数据接入路由(免认证)', '{"intercept":"ok"}'),

('aibox_ws_route', 'lb://datarecept', 
 '[{"name":"Path","args":{"pattern":"/datarecept/aibox/ws/**"}}]',
 '[{"name":"StripPrefix","args":{"parts":1}}]',
 0, 'AIBOX WebSocket数据接入路由(免认证)', '{"intercept":"ok"}');

-- ⭐ intercept=ok 表示免认证(AIBOX设备无需Token即可访问)
-- 安全性通过 datarecept侧校验device_id有效性来保障
```

### 3.5 ⭐算法类型编码映射表

根据产品手册，AIBOX算法类型需映射为平台标准编码：

| AIBOX算法名称 | AIBOX编码(推测) | ⭐平台编码 | ⭐平台算法名称 | ⭐工单类型(order_type) | 适用模式 |
|--------------|----------------|-----------|-------------|---------------------|---------|
| 未戴安全帽 | NO_HELMET | HELMET | 未戴安全帽 | 1(安全违规) | 安全生产 |
| 区域入侵 | INTRUSION | INTRUSION | 区域入侵 | 5(隐患排查) | 安全/消防 |
| 吸烟检测 | SMOKING | SMOKING | 吸烟检测 | 1(安全违规) | 安全生产 |
| 打电话检测 | PHONE_CALL | PHONE_CALL | 打电话检测 | 1(安全违规) | 安全生产 |
| 未穿工服 | WORK_CLOTHES | WORK_CLOTHES | 未穿工服 | 1(安全违规) | 安全生产 |
| 离岗检测 | LEAVE_DUTY | LEAVE_DUTY | 离岗检测 | 1(安全违规) | 安全/消防 |
| 睡岗检测 | SLEEP_DUTY | SLEEP_DUTY | 睡岗检测 | 1(安全违规) | 安全/消防 |
| 值岗检测 | ON_DUTY | ON_DUTY | 值岗检测 | 1(安全违规) | 安全/消防 |
| 烟火检测 | SMOKE_FIRE | SMOKE_FIRE | 烟火检测 | 2(消防应急) | 消防应急 ⭐ |
| 消防通道占用 | FIRE_CHANNEL | FIRE_CHANNEL | 消防通道占用 | 2(消防应急) | 消防应急 ⭐ |
| 物品遗留拿取 | ITEM_REMAIN | ITEM_REMAIN | 物品遗留 | 5(隐患排查) | 消防应急 |
| 口罩检测 | MASK | MASK | 口罩检测 | 1(安全违规) | 消防应急 |
| 人脸识别 | FACE_DETECT | FACE_DETECT | 人脸识别 | —(不生成工单) | 安全/消防 |

**⭐注意**：AIBOX产品手册未给出确切的JSON编码字段名，以上编码为基于行业惯例的推测。**实际对接时需要**：

1. 先在1台AIBOX上开启所有算法
2. 观察WebSocket/HTTP上报的实际JSON数据
3. 根据实际数据修正编码映射表
4. 在AiboxAlgorithmMapper中固化映射规则

### 3.6 报警JSON数据格式规范（⭐需与AIBOX实际输出对齐）

**⭐重要提醒**：以下JSON格式基于产品手册描述和行业惯例推导，**必须与AIBOX实际输出对齐验证**。

#### 3.6.1 HTTP上报格式

```
POST http://10.0.1.100:8080/datarecept/aibox/alarm
Content-Type: application/json

请求体（推测格式）:
{
    "device_id": "AOX-H01-001",          // AIBOX设备标识
    "channel_id": 1,                       // 视频通道编号(1/2/3)
    "algorithm_type": "NO_HELMET",         // 算法类型编码
    "alarm_time": "2026-07-09T14:30:00",   // 报警时间
    "alarm_image": "base64_encoded_string", // ⭐报警截图(base64，需开启图片上传)
    "confidence": 95.5,                    // 检测置信度(百分比)
    "detect_area": "区域1",                // 检测区域名称
    "severity": 2                          // 严重等级(AIBOX侧判定)
}

平台响应:
{
    "code": 0,
    "msg": "success",
    "data": {
        "event_id": "1234567890",
        "workorder_id": "9876543210",
        "workorder_code": "WO20260709001"
    }
}
```

#### 3.6.2 WebSocket上报格式

```
连接地址: ws://10.0.1.100:8080/datarecept/aibox/ws?device_id=AOX-H01-001

消息格式(JSON):
{
    "type": "alarm",                      // 消息类型: alarm/heartbeat/video
    "device_id": "AOX-H01-001",
    "channel_id": 1,
    "data": {
        "algorithm_type": "NO_HELMET",
        "alarm_time": "2026-07-09T14:30:00",
        "alarm_image": "base64_encoded_string",
        "confidence": 95.5,
        "detect_area": "区域1",
        "severity": 2
    }
}

心跳消息:
{
    "type": "heartbeat",
    "device_id": "AOX-H01-001",
    "timestamp": "2026-07-09T14:30:00"
}

平台心跳确认:
{
    "type": "heartbeat_ack",
    "timestamp": "2026-07-09T14:30:00"
}
```

---

## 四、视频流接入方案

### 4.1 视频流架构

视频流与报警数据是**两条独立通道**，视频流不经过AIBOX数据上报通道：

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        视频流接入架构                                        │
│                                                                             │
│  方案A: 复用基座GB28181国标对接（⭐推荐）                                     │
│  ┌──────┐   RTSP   ┌──────┐   GB28181注册   ┌──────────┐   HLS流   ┌─────┐│
│  │摄像头│ ──────→ │AIBOX │ ─────────────→ │平台流媒体│ ──────→ │前端 ││
│  │(IPC) │         │(转发) │                │服务器    │         │播放 ││
│  └──────┘         └──────┘                └──────────┘         └─────┘│
│                                                                             │
│  方案B: AIBOX RTSP流直接播放（快速验证）                                     │
│  ┌──────┐   RTSP   ┌──────┐   RTSP流地址    ┌─────┐                      │
│  │摄像头│ ──────→ │AIBOX │ ─────────────→ │前端 │                      │
│  │(IPC) │         │(转发) │  (已知)         │播放 │                      │
│  └──────┘         └──────┘                 └─────┘                      │
│                                                                             │
│  ⭐ 方案A为主（生产环境），方案B为辅（调试验证）                               │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 4.2 方案A: GB28181国标对接（复用基座）

基座已有 `build/gb28181` 模块，实现了GB28181国标视频监控对接。改造要点：

```
1. AIBOX作为GB28181设备注册到平台流媒体服务器
   └─ AIBOX内置GB28181功能(需确认是否支持)
   └─ 配置SIP服务器地址 = 平台流媒体服务器IP
   └─ 配置SIP域、设备编号、密码等

2. 平台流媒体服务器(基于基座)接收GB28181注册
   └─ 复用基座gb28181模块的SIP信令处理
   └─ 设备注册→邀请→视频流推送

3. 前端HLS播放器
   └─ 复用基座已集成的HLS.js播放器
   └─ 大屏视频组概览: 9宫格(3×3缩略图)
   └─ 点击放大: 单通道全屏播放
   └─ 报警回放: 显示报警时刻截图+前后10秒视频片段
```

### 4.3 方案B: RTSP流直接获取（调试验证）

根据产品手册，AIBOX视频通道配置界面提供"主码流获取RTSP流"按钮：

```
1. 在AIBOX Web界面获取RTSP流地址
   └─ 配置 → 视频通道 → 点击"主码流"
   └─ RTSP流地址格式推测: rtsp://<AIBOX_IP>:<端口>/<通道路径>

2. 前端播放RTSP流（需转换）
   └─ RTSP不能直接在浏览器播放
   └─ 需流媒体服务器(RTMP/HLS中转)
   └─ 或使用萤石云平台(基座已有集成)中转

3. ⭐调试期可用vlc直接验证RTSP流可用性
```

### 4.4 报警截图与视频回放

报警数据中的 `alarm_image`(base64) 是工单的**关键证据**，视频回放是**辅助验证**：

```
报警证据链:
  ├─ ⭐alarm_image (base64截图) → 直接入库存储 → 工单详情展示
  │   └─ 存储: base64解码 → 保存为PNG文件 → URL入库
  │   └─ 大屏: 报警列表显示缩略图 → 点击放大
  │
  ├─ video_clip_url (视频片段URL) → 可选，部分AIBOX可能支持
  │   └─ 存储: URL直接入库
  │   └─ 播放: 点击播放按钮 → 流媒体服务器回放
  │
  └─ 视频组实时画面 → 大屏左侧行展示
      └─ 9宫格缩略图 → 实时刷新(HLS流)
      └─ 报警组高亮红色角标 → 点击放大报警画面
```

---

## 五、设备注册与视频组关联配置

### 5.1 AIBOX设备注册（b_aibox_device表）

30台AIBOX设备必须预先注册到平台：

```sql
-- 批量注册30台AIBOX设备
INSERT INTO b_aibox_device (device_id, device_name, device_model, ip_address, 
    algorithm_mode, group_id, group_no, status, tenant_id, project_id) 
VALUES
('AOX-H01-001', '第1监控组-AIBOX', 'AOX-H01', '10.0.2.1', 1, 1, '第1监控组', 1, 1, 1),
('AOX-H01-002', '第2监控组-AIBOX', 'AOX-H01', '10.0.2.2', 1, 2, '第2监控组', 1, 1, 1),
...
('AOX-H01-030', '第30监控组-AIBOX', 'AOX-H01', '10.0.2.30', 1, 30, '第30监控组', 1, 1, 1);

-- algorithm_mode: 1=安全生产, 2=消防应急
-- status: 1=启用, 0=未启用
-- group_id: 关联的视频组编号
```

### 5.2 视频组-养护道班关联（b_video_group_dept表）

**⭐这是工单自动派发的基础——没有这个关联，报警进入后工单无法自动生成！**

```sql
-- 批量配置30组视频组-养护道班关联
INSERT INTO b_video_group_dept (group_id, assign_dept_id, assign_dept_name,
    audit_dept_id, audit_dept_name, deadline_hours, priority, tenant_id, project_id)
VALUES
(1,  101, '养护一道班', 201, '监管部', 24, 2, 1, 1),  -- 第1监控组 → 养护一道班
(2,  102, '养护二道班', 201, '监管部', 24, 2, 1, 1),  -- 第2监控组 → 养护二道班
(3,  103, '养护三道班', 201, '监管部', 24, 2, 1, 1),  -- 第3监控组 → 养护三道班
...
(30, 130, '养护三十道班', 201, '监管部', 24, 2, 1, 1);

-- assign_dept_id: 整改执行方(养护道班)
-- audit_dept_id: 审核方(监管部)
-- deadline_hours: 默认整改时限(小时)
-- priority: 默认优先级
```

### 5.3 视频组-摄像头映射（b_video_group_camera表）

```sql
-- 每组3路摄像头映射
INSERT INTO b_video_group_camera (group_id, channel_id, camera_id, camera_name,
    camera_ip, position_desc, tenant_id, project_id)
VALUES
(1, 1, 'CAM-A-1', 'K120+500上行', '10.0.3.1', 'K120+500上行方向', 1, 1),
(1, 2, 'CAM-B-1', 'K120+500下行', '10.0.3.2', 'K120+500下行方向', 1, 1),
(1, 3, 'CAM-C-1', 'K120+500辅助', '10.0.3.3', 'K120+500辅助视角', 1, 1),
...
(30, 1, 'CAM-A-30', 'K150+800上行', '10.0.33.1', 'K150+800上行方向', 1, 1),
(30, 2, 'CAM-B-30', 'K150+800下行', '10.0.33.2', 'K150+800下行方向', 1, 1),
(30, 3, 'CAM-C-30', 'K150+800辅助', '10.0.33.3', 'K150+800辅助视角', 1, 1);
```

---

## 六、设备在线状态监控方案

### 6.1 心跳机制

根据产品手册，AIBOX支持心跳上报（WebSocket type=heartbeat）。平台侧需实现：

```
心跳处理逻辑:
  ├─ WebSocket心跳:
  │   └─ AIBOX每隔60秒发送一次心跳消息
  │   └─ 平台收到后更新last_heartbeat_time + online_status=1
  │   └─ 平台回复heartbeat_ack确认
  │
  ├─ HTTP心跳(备选):
  │   └─ AIBOX每隔60秒POST /datarecept/aibox/heartbeat
  │   └─ 平台收到后更新设备在线状态
  │
  └─ ⭐心跳丢失检测(XXL-JOB定时任务):
      ├─ 每2分钟扫描一次
      ├─ last_heartbeat_time超过3分钟 → 标记online_status=0(离线)
      ├─ 连续离线超过10分钟 → 推送设备离线告警(Socket.IO + APP)
      └─ 大屏: 视频组概览中离线设备显示灰色角标
```

### 6.2 设备状态大屏展示

```
大屏左侧面板-视频组概览:
  ┌─────────────────────────────────────────────────────┐
  │  视频组1  ┌─┐┌─┐┌─┐  [在线 ✅]  [报警数: 3]        │
  │  视频组2  ┌─┐┌─┐┌─┐  [在线 ✅]  [报警数: 0]        │
  │  视频组3  ┌─┐┌─┐┌─┐  [离线 ❌]  [报警数: 1]        │
  │  ...                                                │
  │  视频组30 ┌─┐┌─┐┌─┐  [在线 ✅]  [报警数: 0]        │
  │                                                     │
  │  在线: 29/30  报警: 4                               │
  └─────────────────────────────────────────────────────┘

  状态标识:
  ├─ ✅ 在线(绿色): last_heartbeat_time < 3分钟
  ├─ ⚠️ 异常(黄色): last_heartbeat_time 3-10分钟
  └─ ❌ 离线(红色): last_heartbeat_time > 10分钟
```

---

## 七、接入调试与测试计划

### 7.1 分阶段测试

| 阶段 | 目标 | 验证点 | 工具 |
|------|------|-------|------|
| **Phase 1** | 单台AIBOX报警接入 | 1台AIBOX → HTTP上报1条报警 → 平台入库 → 工单生成 | Postman / 浏览器Web界面 |
| **Phase 2** | WebSocket连接验证 | 1台AIBOX → WebSocket连接 → 实时报警推送 → 大屏展示 | Chrome DevTools / Socket.IO调试 |
| **Phase 3** | 视频流验证 | 1路摄像头 → AIBOX → 平台HLS播放 → 大屏实时预览 | VLC / 浏览器HLS.js |
| **Phase 4** | 多台设备联调 | 5台AIBOX同时上报 → 去重机制 → 多组工单并行生成 | 日志分析 / 大屏观察 |
| **Phase 5** | 全量30台上线 | 30台AIBOX → 30组视频 → 全量报警 → 全量工单 → 大屏全功能 | 压力测试 / 生产验证 |

### 7.2 Phase 1 详细步骤：单台AIBOX报警接入调试

```
Step 1: 准备1台AIBOX
  ├─ 设备默认IP: 192.168.1.30
  ├─ 电脑直连AIBOX → Chrome浏览器登录
  ├─ 修改AIBOX IP为平台网段IP(如10.0.2.1)
  ├─ 用新IP重新登录

Step 2: 配置1路摄像头通道
  ├─ 配置 → 视频通道 → 增加
  ├─ 输入摄像头IP/端口/用户名/密码
  ├─ 选择TCP协议
  ├─ 点击"获取设备信息"验证
  ├─ 点击"主码流"获取RTSP地址(记录备用)
  └─ 点击"确定"

Step 3: 切换算法模式并配置算法
  ├─ 智能 → 算法切换 → 选择安全生产类 → 保存
  ├─ 智能 → 智能配置 → 选择通道1
  ├─ 绘制检测区域(默认全屏)
  ├─ 勾选"未戴安全帽"算法 → 确认

Step 4: ⭐配置数据上报(最关键)
  ├─ 智能 → 数据上报
  ├─ 勾选"websocket长连接"
  ├─ URL: ws://<平台IP>:<端口>/datarecept/aibox/ws
  ├─ 勾选"HTTP连接"
  ├─ URL: http://<平台IP>:<端口>/datarecept/aibox/alarm
  ├─ 告警过滤间隔: 30秒 → 使能打开
  ├─ ⭐开启图片上传(base64)
  └─ 点击"保存"

Step 5: 在平台注册AIBOX设备
  ├─ 平台管理界面 → AIBOX设备管理 → 添加设备
  ├─ device_id: AOX-H01-001
  ├─ group_id: 1(第1监控组)
  └─ 关联视频组-道班: 第1监控组 → 养护一道班

Step 6: ⭐触发报警验证
  ├─ 在摄像头前方故意不戴安全帽
  ├─ 或播放安全帽检测测试视频
  ├─ 观察AIBOX实况界面是否有告警信息
  ├─ 观察平台:
  │   ├─ datarecept日志是否收到报警JSON
  │   ├─ b_alarm_event表是否新增记录
  │   ├─ ⭐b_workorder表是否自动生成工单
  │   └─ 大屏是否实时显示报警信息

Step 7: 验证工单闭环
  ├─ 养护一道班账号 → 查看工单 → 整改提交
  ├─ 监管部账号 → 审核工单 → 通过/驳回
  └─ 大屏 → 观察工单状态变更
```

### 7.3 ⭐关键调试命令

```bash
# 验证AIBOX与平台网络连通性
ping <平台服务器IP>

# 验证WebSocket连接是否建立
# Chrome浏览器访问 ws://<平台IP>:<端口>/datarecept/aibox/ws?device_id=AOX-H01-001
# 使用Chrome DevTools → Network → WS查看连接状态和消息

# 模拟HTTP报警上报(Postman)
curl -X POST http://<平台IP>:<端口>/datarecept/aibox/alarm \
  -H "Content-Type: application/json" \
  -d '{
    "device_id": "AOX-H01-001",
    "channel_id": 1,
    "algorithm_type": "NO_HELMET",
    "alarm_time": "2026-07-09T14:30:00",
    "alarm_image": "test_base64_string",
    "confidence": 95.5,
    "detect_area": "区域1",
    "severity": 2
  }'

# 查询报警事件是否入库
# 数据库查询: SELECT * FROM b_alarm_event WHERE aibox_id = 'AOX-H01-001' ORDER BY id DESC LIMIT 5;

# 查询工单是否自动生成
# 数据库查询: SELECT * FROM b_workorder WHERE source_type = 1 ORDER BY id DESC LIMIT 5;

# 验证RTSP视频流(VLC)
# VLC → 打开网络串流 → 输入AIBOX提供的RTSP地址
```

---

## 八、异常场景处理方案

### 8.1 报警通道异常

| 异常场景 | 处理方案 | 影响范围 |
|---------|---------|---------|
| WebSocket断连 | HTTP备用通道继续上报；平台标记设备online_status=0 | 报警延迟几秒，不丢失 |
| HTTP接口不可用 | WebSocket主通道继续上报；AIBOX侧需实现降级逻辑 | 无影响 |
| 双通道同时不可用 | AIBOX本地缓存报警数据(产品手册未明确是否支持)；平台侧检测离线告警 | ⭐报警丢失风险，需人工巡查补录 |
| 报警JSON格式异常 | datarecept侧try-catch捕获异常 → 日志记录 → 返回错误码400 → 不入库 | 单条报警丢失，不影响后续 |
| device_id未注册 | 返回错误码401 → AIBOX侧可能重试 → 需在AIBOX配置正确device_id | 所有报警无法入库 |
| 视频组-道班未关联 | 报警可入库但⭐工单无法自动生成 → 需人工手动创建工单 | ⭐核心流转链断裂 |

### 8.2 视频流异常

| 异常场景 | 处理方案 | 影响范围 |
|---------|---------|---------|
| 摄像头断线 | AIBOX通道管理界面显示离线；大屏显示灰色角标 | 视频预览不可用，但AI算法仍可对其他通道工作 |
| AIBOX设备故障 | 平台标记设备离线；需现场更换备用AIBOX | 该组3路视频全部中断 |
| GB28181注册失败 | 切换方案B(RTSP直连)；或重启流媒体服务器 | 视频预览延迟恢复 |

### 8.3 报警去重异常

```
去重失效场景:
  ├─ 间隔配置过短(如5秒) → 同一违规上报多次 → 生成多个工单
  │   └─ 建议: 保持30秒间隔
  │
  ├─ 间隔配置过长(如300秒) → 同一违规5分钟内只报1次 → 漏报
  │   └─ 建议: 根据养护场景调整(常规30秒，紧急场景15秒)
  │
  └─ AIBOX重启 → 去重计数清零 → 可能重复上报
      └─ 平台侧去重不依赖AIBOX，30秒窗口内自行去重
```

---

## 九、AIBOX算法配置与公路养护业务对应关系

### 9.1 各视频组算法配置建议

根据公路养护场景特点，不同路段的视频组应配置不同算法组合：

```
常规养护路段(视频组1-20):
  ├─ 算法模式: 安全生产类
  ├─ 核心算法: 未戴安全帽 + 区域入侵 + 未穿工服
  ├─ 辅助算法: 吸烟检测 + 打电话检测 + 离岗检测
  └─ 布防时段: 07:00-19:00(养护作业时段)

隧道段(视频组21-25):
  ├─ 算法模式: ⭐消防应急类(叠加)
  ├─ 核心算法: 烟火检测 + 消防通道占用 + 未戴安全帽
  ├─ 辅助算法: 区域入侵 + 睡岗检测
  └─ 布防时段: 24小时全天

加油站附近路段(视频组26-28):
  ├─ 算法模式: ⭐消防应急类
  ├─ 核心算法: 烟火检测 + 消防通道占用 + 吸烟检测
  ├─ 辅助算法: 区域入侵 + 物品遗留
  └─ 布防时段: 24小时全天

桥梁段(视频组29-30):
  ├─ 算法模式: 安全生产类
  ├─ 核心算法: 未戴安全帽 + 区域入侵 + 未穿工服
  ├─ 辅助算法: 离岗检测 + 打电话检测
  └─ 布防时段: 07:00-19:00
```

### 9.2 工服库配置

公路养护场景需配置**养护工服库**（用于"未穿工服"算法检测）：

```
Step 1: AIBOX Web界面 → 工服库管理 → 点击+号
  └─ 命名: "养护工服库"

Step 2: 选中"养护工服库" → 点击新增
  └─ 添加养护工服照片:
     ├─ 养护道班夏季工服(橙色反光背心+长裤)
     ├─ 养护道班冬季工服(橙色反光棉衣+长裤)
     ├─ 监管部门工服(蓝色制服)
     └─ 管理人员工服(白色衬衫+深色裤)
  └─ 每种工服至少添加3-5张照片(不同角度、不同光照条件)

Step 3: 勾选"工服库使能" → 选择"养护工服库" → 确认
  └─ 所有30台AIBOX需统一配置同一工服库
  └─ 或通过导出→批量导入方式在多台设备间共享工服库
```

---

## 十、前端页面开发清单

### 10.1 AIBOX设备管理页面

```
views/build/alarmcenter/aibox.vue
  ├─ AIBOX设备列表(表格: device_id, IP, 算法模式, 在线状态, 关联视频组)
  ├─ 设备配置弹窗(编辑: 算法模式, 关联视频组, 状态)
  ├─ 设备在线状态实时刷新(WebSocket状态更新)
  └─ 设备心跳时间显示(最后心跳时间 + 在线时长)

views/build/alarmcenter/aibox-algorithm.vue
  ├─ 算法配置列表(设备关联的算法类型)
  ├─ 算法启用/禁用开关
  └─ 算法编码映射管理(自定义映射规则)

views/build/alarmcenter/aibox-alarm-log.vue
  ├─ AIBOX报警日志(设备维度查看)
  ├─ 报警截图展示(缩略图→放大)
  └─ 报警→工单关联跳转
```

### 10.2 大屏AIBOX相关组件

```
大屏组件:
  ├─ VideoGroupOverview.vue    # 视频组概览(9宫格+状态标识)
  ├─ AiboxAlarmList.vue        # 报警实时列表(滚动+截图)
  ├─ AiboxDeviceStatus.vue     # 设备在线统计(在线/离线/异常)
  └─ AlarmDetailPopup.vue      # 报警详情弹窗(截图+视频+位置)
```

---

## 十一、开发工作量评估

| 开发项 | 模块 | 工作量 | 优先级 |
|------|------|-------|-------|
| HTTP报警接收接口 | datarecept/aibox | 小(2天) | ⭐P0 |
| WebSocket长连接处理器 | datarecept/aibox | 中(3天) | ⭐P0 |
| 报警数据解析+校验+入库 | datarecept/aibox | 中(3天) | ⭐P0 |
| ⭐报警→工单自动生成(Feign调用) | datarecept→build/workorder | 中(3天) | ⭐P0 |
| 报警去重机制 | datarecept/aibox | 小(1天) | ⭐P0 |
| 设备在线状态管理+心跳 | datarecept/aibox | 小(1天) | P0 |
| Gateway免认证路由配置 | gateway | 小(0.5天) | P0 |
| 视频组-道班关联管理页面 | build/alarmcenter | 中(3天) | ⭐P0 |
| AIBOX设备管理页面 | build/alarmcenter | 中(3天) | P1 |
| 算法编码映射管理 | datarecept/aibox | 小(1天) | P1 |
| 大屏视频组概览组件 | 前端大屏 | 中(3天) | ⭐P1 |
| 大屏报警实时列表组件 | 前端大屏 | 中(2天) | ⭐P1 |
| Socket.IO报警推送 | message模块 | 小(1天) | P0 |
| 视频流GB28181对接 | build/gb28181扩展 | 大(5天) | P2 |

**⭐P0总计约11天，P1约9天，P2约5天**

---

## 十二、⭐接入方案关键风险与注意事项

| 序号 | 风险/注意事项 | 影响 | 缓解措施 |
|------|-------------|------|---------|
| 1 | ⭐**AIBOX实际JSON格式未确认** | 解析逻辑可能全部错误 | Phase 1优先抓取1台AIBOX实际输出，修正DTO和映射表 |
| 2 | ⭐**视频组-道班关联未配置** | 工单无法自动生成，流转链断裂 | 上线前必须完成30组关联数据录入 |
| 3 | AIBOX默认密码123456 | 安全风险 | 首次登录立即修改密码 |
| 4 | AIBOX图片上传默认关闭 | 工单无违规截图证据 | 数据上报配置中必须开启图片上传 |
| 5 | 告警过滤间隔配置不当 | 去重失效(重复工单)或漏报 | 建议30秒，实际需根据AIBOX输出验证 |
| 6 | 30台AIBOX WebSocket连接数 | 服务器并发压力 | 配置websocket-max-connections≥30，监控内存 |
| 7 | 网络分区(平台与AIBOX不通) | 全部报警丢失 | 网络冗余设计；平台侧离线检测告警 |
| 8 | AIBOX算法编码不一致 | 30台设备编码可能不同 | 统一配置所有AIBOX为相同算法模式 |
| 9 | 基座datarecept模块改造深度 | 需新增整个aibox子包 | 复用datarecept现有结构，新增子包不影响原有逻辑 |
| 10 | FastJSON安全漏洞(AIBOX数据用JSON解析) | 反序列化攻击风险 | ⭐使用白名单过滤+关闭autoType；或切换为Jackson |

---

> ⭐本接入方案的终极目标：确保AIBOX视频流和报警数据**完整、实时、可靠**地进入平台，支撑"工单形成"和"大屏信息展示"两个终极落脚点的正常运行。
