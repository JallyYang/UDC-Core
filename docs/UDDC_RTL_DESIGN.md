# UDDC 解码器 RTL 详细设计报告

本文定义从 `uddc_dec_core` 输入握手到 128 B 输出退休的完整实现。依据 [main 上的 RTL 版本 bab26ad](https://github.com/JallyYang/UDC-Core/tree/bab26ad211b0b090ed0ad99584ac5afd9a1d6288/rtl)。适用范围为 UDDC 解码端，包括 Raw、Clear 和双包 DIC。编码端怎样选模式、怎样搜索最优索引不影响解码。

按本文重建时，可以先用附录 A 的接口建空模块，再按第 2 节接流水，第 3、10 节写调度和输出，第 4～9 节填入数据运算。第 11 节给出逐位和逐拍对照值。附录 B 是可独立执行的整单元参考模型，采用顺序读字段、逐样本预测，便于交叉检查并行 RTL。

| 章节 | 实现目标 |
|---|---|
| [1　边界与接口](#s1)、[2　寄存与连线](#s2) | 搭出可反压的整机骨架 |
| [3　接收与分发](#s3) | 实现输入槽、快照、Clear 和上下文生命周期 |
| [4　格式常量](#s4)、[5　S0](#s5)、[6　S1](#s6) | 从压缩流得到每个物理窗口的有效长度 |
| [7　S2](#s7)、[8　S3](#s8) | 算出绝对位址，提取并排成 512 bit，抑制重复结果 |
| [9　S4～S7 与 REG OUT](#s9) | 重建像素，控制各字段进位，执行颜色恢复 |
| [10　合包与退休](#s10) | 顺序输出、错误收敛、ID 释放 |
| [11　算例与周期](#s11)、[12　验收](#s12) | 对照中间值、边界条件和时序 |
| [附录 A](#ports)、[附录 B](#model) | SystemVerilog 接口、Python 功能模型 |

<a id="s1"></a>

## 1　边界与接口

### 1.1　数据单位与记号

一个 unit 固定解出 1024 bit。DIC 的一个 unit 含两个独立解码的 package，下文写为 P0 和 P1，各自解出 512 bit。一个快照是到当前时刻为止同一 unit 已接收的压缩区副本。一个包可能有多个快照，但只能有一个结果。一个逻辑组属于一个通道，映射到一个物理提取窗口。所有编号从 0 开始。

- 位号 0 是整数最低位。`x[a +: n]` 取 `x[a+n-1:a]`，半开区间 `[a,b)` 占 b−a 位，最后一位为 b−1。表中通道、组、槽均从低编号向高编号排列。拼接 `{a,b}` 中 a 在高位。
- 位址、长度、偏移默认单位为 bit。`available_bytes`、`received_bytes`、`offered_bytes` 和 `size_bytes` 以 B 计。右移默认无符号逻辑右移。所有求和先扩到目标位宽。零位宽字段表示跳过，展开时禁止生成零宽 part-select。
- 参数 `U = UNIT_ID_W` 默认 4，`N = UNIT_SLOTS` 默认 8。使用正整数 U 和 `1 ≤ N ≤ 2^U`。槽指针宽 `S=max(1,ceil(log2 N))`，计数宽 `K=ceil(log2(N+1))`。`inc(i)=(i==N-1)?0:i+1`，不可依赖二进制自然回绕。槽号零扩展成 U 位 ID。标签位图有 `2×2^U` 位，实际选参需让这一常量能由 32 位参数表示且可实现。

### 1.2　顶层信号约定

全机同一个 `clk` 上升沿。`rst_n` 低有效异步清控制状态，丢弃在途和停顿中的单元，从新首拍重新开始。复位期间不计握手，组合 ready 不用复位门控。复位释放后只在 `valid && ready` 的上升沿接受数据。上游已给 valid 而下游尚未 ready 时，保持 valid 与有效负载，直到握手或复位。valid 为 0 的总线值不参与比较。

| 接口 | 方向及宽度 | 约束 |
|---|---|---|
| `s_valid / s_ready` | 入 1 / 出 1 | 输入握手，单元内可插空拍，不能交织不同单元 |
| `s_data` | 入 256 | 第 i 拍写 `[256*i +: 256]`，先低后高 |
| `s_cbmd` | 入 4 | 首拍采样，决定整个 unit 的模式 |
| `s_sop / s_last / s_has_data` | 各入 1 | 首拍 SOP，末拍 LAST，单拍两者同为 1。硬件以是否收集中判首拍，以握手的 LAST 收尾。SOP 只保留接口 |
| `cfg_clear_pattern` | 入 10×128 | 第 j 项供模式 j+6 使用，Clear 请求被接受时采样 |
| `m_valid / m_ready` | 出 1 / 入 1 | 每个 unit 恰好四次输出握手 |
| `m_data / m_sop / m_last / m_error` | 出 256 / 1 / 1 / 1 | 从低到高，拍号 0、3 分别标 SOP、LAST。错误单元四拍数据全零，每拍 error 均为 1 |

| CBMD 十进制 | 模式 | 输入拍数 | 每拍 has_data | DIC 区域 R | 要做的事 |
|---|---|---:|---:|---:|---|
| 0 | Raw | 4 | 1 | — | 完整 1024 位直通输出槽 |
| 1 | DIC | 1 | 1 | 256 | 从区域两端取包 |
| 2、3、4 | DIC | 2 | 1 | 512 | 同区域，按两包大小区分模式 |
| 5 | DIC | 3 | 1 | 768 | 同上 |
| 6～15 | Clear | 1 | 0 | — | 仅控制拍，复制选中的 128 位图样 8 次 |

发送端须保证上述拍数和边界。硬件不根据模式自动补 LAST，不用 SOP 修复错位，也不为非法握手序列定义恢复流程。例如缺少 LAST 会使收集持续，不能期望输出一个正常的错误单元。压缩内容错误的处理见第 10 节。

<a id="s2"></a>

## 2　模块、级间寄存和字段契约

`uddc_dec_core` 只例化和连接。所有带时钟模块共享时钟及复位。箭头指向负载和 valid 的接收端，ready 反向返回。retire 是单向脉冲。

```text
                          ctx (含 Raw)
s → u_split ──────────────────────────────────────────────────────┐
       │                                                         ▼
       ├─ clear_req → u_clear ────────────────────── clear_rsp → u_out → m
       │                                                         ▲ │
       └─ req → u_dic                                            │ │
                 u_parse → a → u_delta → b → u_pixel ── result ──┘ │
                   S0..S3      S4..S7        REG OUT                │
       ▲                                                           │
       └────────────────── retire_valid, retire_unit_id ─────────────┘
```

| 发送模块 / 前缀 | 顶层线名前缀 | 接收模块 / 前缀 | 负载字段 |
|---|---|---|---|
| uddc_dec_split / ctx | ctx | uddc_package_out / ctx | unit_id, cbmd, raw |
| uddc_dec_split / pkg | req | uddc_dic_dec / s | unit_id, pkg_id, cbmd, region, available_bytes, final |
| uddc_dec_split / clear | clear_req | uddc_clear_recon / s | unit_id, index |
| uddc_clear_recon / m | clear_rsp | uddc_package_out / clear | unit_id, raw |
| uddc_dic_dec / m | result | uddc_package_out / pkg | unit_id, pkg_id, fmt, raw, size_bytes, error |
| uddc_package_out / retire | retire | uddc_dec_split / retire | unit_id，无 ready |

按 `前缀_字段` 接线，例如 `u_split.pkg_pkg_id → req_pkg_id → u_dic.s_pkg_id`。顶层的输入通道、配置、输出通道分别接 u_split、u_clear、u_out。U 传给含 ID 的子模块，N 只传给 u_split 和 u_out。u_dic 的 s 接 uddc_channel_split，a 为其 m 接 uddc_delta_cal.s，b 为后者 m 接 uddc_reconstruct_pixel.s，最后一个模块 m 直接引出。a 带 samples 与 decor，b 带 pixels 且已消耗 decor。独立的 `uddc_correlation` 不在这条实例链上。

### 2.1　de_rs_reg 的逐拍定义

每个寄存边界用一个独立的两项缓冲。定义 `cnt[1:0]`、1 位读写指针 rd、wr、有效位 avl[1:0] 和两个 PLD_W 位数据槽。以上控制位异步清零。组合读当前状态，下面所有右值均取更新前的值。

```text
ready_o   = cnt < 2
valid_o   = avl[rd]
payload_o = data[rd]
put       = valid_i && ready_o
get       = valid_o && ready_i
cnt'      = cnt + put - get
wr'       = wr XOR put
rd'       = rd XOR get
```

若 put，写 data[wr]。对每项 i，put 且 wr=i 时置 avl[i]，否则 get 且 rd=i 时清，其他保持。`NORST=1` 时数据只按写使能更新，`NORST=0` 时数据也异步清零。解码器数据路径使用前者。空时写入最快下一拍可读，满时即使当拍读出也不接受写入。占用 1 时可同拍读写不同项。这两个边界条件决定反压波形。

`uddc_parse_stage` 在 REGISTERED=1 时实例化该缓冲，等于 0 时 `m_valid=s_valid, m_data=s_data, s_ready=m_ready`。S0、S1、S2 后分别受 `UDDC_PARSE_INDEX_REG`、`UDDC_PARSE_OFFSET_REG`、`UDDC_PARSE_LAYOUT_REG` 控制，宏默认均为 1，对应 channel_split 内同名含义的 REGISTERED 参数。只改变寄存边界，保留组合计算与先后顺序。

### 2.2　每个寄存边界存什么

下表按拼接高位到低位给字段。`id` 为 U 位，`p` 为 1 位包号，`f` 为 4 位格式，`z` 为 1 位有效 decor，`err`、`final` 各 1 位。`D` 为 768 位区域，R、V 各 10 位，I 为 7 位索引末端距离，`sz` 为 7 位包字节数。数组 `n×w` 表示 n 项，每项 w 位，项 0 在最低端。每个边界一次握手整体传递数据和元数据，禁止按自由运行的时钟另行延迟标签。

| 边界 | 拼接顺序 | PLD_W |
|---|---|---:|
| split 快照队列 | id, p, cbmd(4), D, available_bytes(7), final | U+781 |
| Clear 输出 | id, raw(1024) | U+1024 |
| S0 后 INDEX | id, p, final, D, R, V, f, z, ix_start(4×7), strategy(4), I, err | U+835 |
| S1 后 OFFSET | 同 INDEX，更新 err，再在最低端拼 L(8×7) | U+891 |
| S2 后 LAYOUT | id, p, final, D, R, f, z, ix_start(4×7), strategy(4), anchor_start(4×8), addr(8×10), sz, err | U+937 |
| S3 提取输出 a | id, p, f, z, samples(512), sz, err | U+526 |
| S4、S5、S6、S7 各一级 | sums(512), f, id, p, z, err, sz | U+526 |
| REG OUT | id, p, f, sz, err, raw(512) | U+525 |

S3 至 REG OUT 共六个固定寄存边界。S3 的写使能包含快照去重，其他计算级把上游 valid 接本级缓冲输入 valid，缓冲输入 ready 返回上游，输出接下一级。S4 接到 a 后直接计算第一级加法。

<a id="s3"></a>

## 3　uddc_dec_split 与 Clear

### 3.1　状态和输入写入

| 范围 | 寄存器及宽度 | 复位 | 含义 |
|---|---|---|---|
| 全局 | wr_slot w、dispatch_slot d 各 S | 0 | 正在写入的槽、最早尚未分发完成的槽 |
| 全局 | beat 2、collecting 1 | 0 | 下一次接受的拍号、是否在同一 unit 内 |
| 全局 | dispatch_state 2、offered_bytes 8 | 0 | 分发状态、上次成功入队的快照字节数 |
| 每槽 | data_mem 1024、cbmd_mem 4 | 不清 | 收到的数据和首拍模式 |
| 每槽 | received_bytes 8 | 0 | 已接收数据量，最大 128 |
| 每槽 | input_allocated、started、complete、unit_live 各 1 | 0 | 占有输入存储、待发上下文、已收尾、同 ID 正在下游 |

```text
s_ready = collecting || !input_allocated[w]
in      = s_valid && s_ready
first   = in && !collecting
bytes   = s_has_data ? 32*(beat+1) : 0       // 扩到 8 位后再算
```

仅在 in 时更新写侧。首拍把 cbmd_mem[w] 写成输入模式，data_mem[w] 整项写成零扩展的 s_data 或在无数据时写零，避免上一次使用的高位残留。后续有数据时只更新 `[256*beat +: 256]`，无数据保持。received_bytes[w] 写 bytes。collecting 写 !s_last，beat 在末拍清零，否则加一。仅当 in 且 s_last 时 w 才取 inc(w)。接收后续拍不受下游阻塞影响。

### 3.2　建立上下文和当拍旁路

先计算一组组合量 `snap_data, snap_bytes, snap_mode, snap_done`。默认值取槽 d 的 data_mem、received_bytes、cbmd_mem、complete。若 `in && w==d`，使用 3.1 的写后数据、bytes、首拍新模式或后续原模式，snap_done 直接取 s_last。这样最后一拍进入时就可以发完整快照。

```text
bypass    = first && w==d && !started[d] && (1<=s_cbmd && s_cbmd<=5)
ctx_valid = state==CTX && !unit_live[d] &&
            (bypass || (started[d] && (cbmd_mem[d]!=0 || complete[d])))
ctx_id    = zero_extend_U(d)
ctx_cbmd  = bypass ? s_cbmd : cbmd_mem[d]
ctx_raw   = ctx_cbmd==0 ? data_mem[d] : 0
H         = ctx_valid && ctx_ready
clear_valid = state==CLEAR
clear_id    = zero_extend_U(d)
clear_index = cbmd_mem[d]-6
C           = clear_valid && clear_ready
```

Raw 必须等已寄存的 complete，Clear 从已寄存的 started 启动。只有 DIC 可以和首拍同时建立上下文。若当拍 ctx_ready 为 0，输入仍可写槽，下一拍从 started 和槽数据继续发。上下文接收端不必等待快照队列有空间。

### 3.3　快照队列和状态转移

下式的 Q 为快照队列的输入 ready。load 是队列内部写请求，已用 Q 限定。对外 pkg_valid 和负载来自队列读口，下游停顿时保持不变。

```text
p    = (state==PKG1)
load = Q && ( (H && 1<=ctx_cbmd && ctx_cbmd<=5)
           || (state==PKG0 && snap_bytes>offered_bytes)
           || (state==PKG1 && snap_done) )
E    = load && Q
F    = E && snap_done
free = (H && ctx_cbmd==0) || (state==PKG1 && F) || C
```

E 时写 `{id=d,p,snap_mode,snap_data[767:0],snap_bytes[6:0],snap_done}`，offered_bytes 写 snap_bytes。否则 H 时 offered_bytes 清零。F 表示该包的最终快照已入队。free 时 d 取 inc(d)。除表中条件外状态保持，状态寄存、下一状态逻辑和输出逻辑分开写。

| 旧状态 / 编码 | 事件 | 新状态 | 本拍动作 |
|---|---|---|---|
| CTX / 0 | H，Raw | CTX | 完整数据随上下文复制，释放输入槽 |
| CTX / 0 | H，Clear | CLEAR | 已建上下文，下一拍发 Clear 请求 |
| CTX / 0 | H，DIC，F | PKG1 | 已送 P0 最终快照 |
| CTX / 0 | H，DIC，非 F | PKG0 | 可能已送部分 P0，也可能队列满 |
| PKG0 / 1 | F | PKG1 | P0 最终快照已送 |
| PKG1 / 2 | F | CTX | 送完整 P1，释放输入槽 |
| CLEAR / 3 | C | CTX | 请求已进 Clear 缓冲，释放输入槽 |

P0 可以依次送 32、64、96 B，也可以因队列满或前一单元占用分发器而跳过中间版本。只要最终版本必达，解析结果等价。P1 要从区域高端读头，故只送完整版本。分发前进看写入队列的握手，无需等待解析端取走。

### 3.4　同拍事件优先级

逐槽 i 按表中从左到右的优先级更新，异步复位最高，未命中保持。每行独立执行。

| 标志 | 第一条件及赋值 | 第二条件及赋值 |
|---|---|---|
| input_allocated[i] | first 且 w=i 置 1 | free 且 d=i 清 0 |
| started[i] | H 且 d=i 清 0 | first 且 w=i 置 1 |
| complete[i] | free 且 d=i 清 0 | in 且 s_last 且 w=i 置 1 |
| unit_live[i] | H 且 d=i 置 1 | retire_valid 且 retire_unit_id=i 清 0 |

首拍旁路成功时，started 必须清零，避免重复申请。举例来说，槽 0 的旧 P1 入队后，写指针转回时可把新单元写进槽 0。此时旧单元仍可停在输出第 4 拍，新单元只被缓存。旧单元退休只清 unit_live，新输入仍占有槽 0。下一个周期才允许给新单元建同 ID 上下文。输入槽释放和 ID 释放均无同拍复用旁路。

### 3.5　uddc_clear_recon

`s_index<10` 时构造 `{8{cfg_clear_pattern[s_index]}}`，否则构造 1024 位零。把 ID 与该值直接接两项缓冲写口。配置生效点是 C 成立的时钟沿，若系统要按首拍配置解码，应保证对应项从输入到请求接受期间不变。缓冲读口经 clear_rsp 回写 u_out，响应返回后才置 clear_done。

<a id="s4"></a>

## 4　统一格式常量与映射

格式号 f 使用十进制，和 CBMD 分开。W[c] 是原样本位宽，n[c] 包含 anchor，r 是每行样本数。C 为非零 W 的个数。表中 G 给出 9 个全局 pair 边界，T 给出 8 个物理窗口编号，均按自然顺序读。写成 SystemVerilog 降序 packed 数组拼接时须反过来列，确保最右元素是第 0 项。

| f | W[0..3] | n[0..3] | r | G[0..8] | T[0..7] |
|---:|---|---|---:|---|---|
| 0 | 0,0,0,0 | 0,0,0,0 | 1 | 0,0,0,0,0,0,0,0,0 | 0,1,2,3,4,5,6,7 |
| 1 | 8,0,0,0 | 64,0,0,0 | 8 | 0,4,8,12,16,20,24,28,32 | 0,1,2,3,4,5,6,7 |
| 2 | 16,0,0,0 | 32,0,0,0 | 8 | 0,2,4,6,8,10,12,14,16 | 0,1,2,3,4,5,6,7 |
| 3 | 32,0,0,0 | 16,0,0,0 | 4 | 0,1,2,3,4,5,6,7,8 | 0,1,2,3,4,5,6,7 |
| 4 | 16,16,16,16 | 8,8,8,8 | 4 | 0,2,4,6,8,10,12,14,16 | 0,4,1,5,2,6,3,7 |
| 5 | 32,32,32,32 | 4,4,4,4 | 2 | 0,1,2,3,4,5,6,7,8 | 0,4,1,5,2,6,3,7 |
| 6 | 8,8,0,0 | 32,32,0,0 | 8 | 0,4,8,12,16,20,24,28,32 | 0,1,2,6,3,4,5,7 |
| 7 | 16,16,0,0 | 16,16,0,0 | 4 | 0,2,4,6,8,10,12,14,16 | 0,1,2,6,3,4,5,7 |
| 8 | 24,8,0,0 | 16,16,0,0 | 4 | 0,2,3,4,5,6,8,12,16 | 0,4,5,6,7,1,2,3 |
| 9 | 11,11,10,0 | 16,16,16,0 | 4 | 0,3,5,8,11,13,16,20,24 | 2,6,4,3,7,5,0,1 |
| 10 | 8,8,8,8 | 16,16,16,16 | 4 | 0,4,8,12,16,20,24,28,32 | 0,4,1,5,2,6,3,7 |
| 11 | 10,10,10,2 | 16,16,16,16 | 4 | 0,4,8,12,16,19,21,24,32 | 0,2,1,3,4,6,5,7 |
| 12 | 32,32,0,0 | 8,8,0,0 | 4 | 0,1,2,3,4,5,6,7,8 | 0,1,2,6,3,4,5,7 |
| 13 | 32,8,24,0 | 8,8,8,0 | 4 | 0,1,2,3,4,8,9,10,12 | 1,2,3,7,4,5,6,0 |
| 14 | 32,32,32,0 | 6,5,5,0 | 1 | 0,1,2,3,4,5,6,7,7 | 0,1,6,2,3,4,5,7 |
| 15 | 0,0,0,0 | 0,0,0,0 | 1 | 0,0,0,0,0,0,0,0,0 | 0,1,2,3,4,5,6,7 |

### 4.1　用同一张表生成 S1、S2、S3 的连线

1. f=0、15 无效。其余格式满足 `Σ W[c]×n[c]=512`。每通道 k=0 存 anchor，k=1 至 n−1 存 delta。每两个相邻 delta 共用一个索引宽度。通道 c 有 `J[c]=floor(n[c]/2)` 个 pair，其全局 pair 起点为 `F[c]=Σ(i<c) J[i]`。
2. 逻辑组 g 的全局 pair 为 `[G[g],G[g+1])`。若相等，该组不占用，长度、窗口地址、路由宽度清零。否则找唯一满足 `F[c] ≤ G[g] < F[c]+J[c]` 的 c。组不会跨通道。窗口 s=T[g]。一个格式内 T 为排列，八个目的唯一。
3. 对组内第 h 个 pair，若 `G[g]+h < G[g+1]`，通道内编号 `j=G[g]+h-F[c]`，第一个样本 `k=1+2j`。当 `k+1==n[c]` 时仅有 k，标 single=1。否则还写 k+1。未用的 h 送宽度 0、single=0。
4. 样本物理位置为 `pos(c,k)=base[c]+k×stride`，其中 `base[c]=Σ(i<c) W[i]`，`stride=Σ W[i]`。这些常量针对每个格式静态展开，再用 f 选择。fmt14 的槽位按 C0、C1、C2 重复五轮，最后仅保留 C0[5] 在 bit 480～511。C1、C2 各有四个 delta，最后一对均完整。

例如 fmt9 的 g=4 从全局 pair 11 到 12，属于 C1，F[1]=8，故 j=3、4，覆盖样本 7～10，接物理窗口 7。后续求和用逻辑顺序，存放和提取用物理编号。

<a id="s5"></a>

## 5　S0　确定包头与索引位置

### 5.1　流中字段方向

令 D 为快照 768 位。R 由第 1 节 CBMD 表选择，非 DIC 取 0。有效位数 `V=min(8×available_bytes,R)`。在 `D[0,R)` 内 P0 从 0 向上排，P1 从 R 向下排，中间可以有空隙。对外缘起算距离 u、长度 l 的字段，P0 的绝对低地址是 u，P1 是 R−u−l。两者都按从低地址到高地址取无符号数值。每取完一个字段 u 加 l。

```text
低位 → 高位
P0  [头][索引0]…[索引C-1][锚0]…[锚C-1][差分块0]…[差分块C-1]
                                …空隙…
P1  [差分块C-1]…[差分块0][锚C-1]…[锚0][索引C-1]…[索引0][头]
```

P1 的倒向分配单位是整个通道索引字段、整个 anchor 或整个通道差分块。**每个索引字段内部 j=0 在低位，每个差分块内部 k=1 在低位**。不反转字段内部位序，不把 P1 的 k=1 放在靠近 anchor 的一端。各字段紧接，中间无字节对齐。

### 5.2　边缘切片与包头

令 E 为 192 位边缘数据。P0 取 `D[191:0]`，P1 在 R=256、512、其余时分别取 `D[255:64]`、`D[511:320]`、`D[767:576]`。索引窗口 X 共 107 位，P0 取 `E[106:0]`，P1 取 `E[191:85]`。S1、S3 都按当前级携带的 D、R、p 重取 X。下表是 E 内的局部位号。

| 字段 | P0 | P1 | 使用规则 |
|---|---|---|---|
| reserved | [1:0] | [191:190] | 必须为 0 |
| f | [5:2] | [189:186] | 查第 4 节，得到 C、W、n |
| decor | [6] | [185] | 仅 f∈{4,5,9,10,11} 允许置 z，其他强制 z=0 |
| strategy[c] | [7+c] | [184−c] | 可并行取四位，实际只消耗 C 位 |

头长 `h0=7+C`。策略 0 表示整通道共用一个 code，1 表示每对各自一个。对四个通道并行算下式，索引位数 q 用 3 位表示，索引长度、起点和结束距离使用 7 位。

```text
q[c]    = (W[c]==32) ? 5 : ((W[c]>=16) ? 4 : 3)
l[c]    = n[c]==0 ? 0 : q[c] * (strategy[c] ? J[c] : 1)
u[c]    = h0 + sum(l[i], i<c)
ix_start[c] = (p==0) ? u[c] : 107-u[c]-l[c]
I       = h0 + (l[0]+l[1]) + (l[2]+l[3])
err0    = (R==0) || (C==0) || (reserved!=0)
          || (p ? V<R : (V<h0 || I>V))
```

I 是从包外缘算到全部索引结束的距离，ix_start 是 X 内低位号。例如 P1 的索引低位转绝对位号应加 R−107。包含头和索引最多 107 位，进一步包含所有 anchor 最多 179 位，故 192 位切片足够。无效快照仍带着 err0 传到 S3，由 final 决定如何处理。

<a id="s6"></a>

## 6　S1　索引译码和八个组长

### 6.1　索引到 delta 宽度

分别为 C0～C3 生成最多 32、16、8、8 个译码位置。各通道把 X 右移 ix_start[c] 后零扩展成 160 位 field。固定取出 `field[5*j +: 5]`、`field[4*j +: 4]`、`field[3*j +: 3]` 之一并零扩到 5 位。定义 `t=2^q−1`。

```text
code = strategy[c] ? pair_code[j] : (field[4:0] & t)
w    = (code==0) ? 0 : (code==t ? W[c] : zero_extend_6(code)+1)
bad  = (j<J[c]) && ((w>W[c]) || (code==t && W[c]<=t))
err1 = err0 || OR_all_channels_and_pairs(bad)
```

w 为 6 位，必须能表示 32。code=0 不占位，非零普通码从 2 位起。全 1 码选择原通道宽度。这是码流约定，不能对全部 code 无条件加一。

| W | q | 合法的非零 code → w |
|---|---:|---|
| 2 | 3 | 1 → 2。2～7 均非法，包括全 1 码 |
| 8、10、11 | 3 | 1～6 → 2～7，7 → W |
| 16、24 | 4 | 1～14 → 2～15，15 → W |
| 32 | 5 | 1～30 → 2～31，31 → 32 |

S1 和 S3 各做一次译码。S1 负责报错和组长，S3 从紧凑字段恢复 w。两级间保存索引位置、策略和原始快照即可。

### 6.2　普通窗口

按 4.1 把 w、single 接到物理窗口 s 的 h 位置。普通路径对 h=0～3 并行得到 `a[h]=single[h]?w[h]:{w[h],1'b0}`。组长 `L[s]=(a[0]+a[1])+(a[2]+a[3])`，操作数均为 7 位。宽度 0、未使用 pair 均贡献 0。single 只能出现在通道最后。L 是实际占的位数，与提取器的固定容量分开。

### 6.3　fmt11 的 C3 专用路径

只有 f=11 且 s=7 时覆盖普通结果。C3 有 16 个 2 位样本，去掉 anchor 后是 7 个完整 pair 加 1 个单样本。取已选好策略后的 `b[j]=(code[j]==1)`，合法 w 只有 0、2。前七项每个非零贡献 4 位，末项贡献 2 位。因此用 7 输入、3 输出的计数器得到 0～7，再把权重不同的末项单独拼入。

```text
x = b0+b1+b2                 // x、y、v 都用 2 位加法
y = b3+b4+b5
v = x[0]+y[0]+b6
count[0]   = v[0]
count[2:1] = x[1]+y[1]+v[1]
L[7]       = {2'b00,count[2:0],b7,1'b0}
```

例如 C3 全部 code=1，count=7，L=30。仅末项非零时 L=2。全局策略也把同一 code 复制到全部八个 b。非法码仍经 6.1 的 bad 路径报错。

<a id="s7"></a>

## 7　S2　anchor 与差分组地址生成

### 7.1　anchor 和差分区分界

令 `uA[c]=I+Σ(i<c) W[i]`，`H=I+Σ W[i]`。两者都用 8 位。从 E 中取 anchor 的局部低地址为

```text
anchor_start[c] = W[c]==0 ? 0 : (p ? 192-uA[c]-W[c] : uA[c])
```

P0 的局部地址也是绝对位号，P1 要再加 R−192。P0 差分区从 H 向高位增长，P1 差分区从 **不包含在内的高界 R−H** 向低位增长。地址均以快照 D 的 bit 0 为绝对原点。

### 7.2　为什么 P1 需要通道内镜像

定义自然组长 `l[g]=L[T[g]]`。设同一通道覆盖连续组 lo～hi，其边界满足 `G[lo]=F[c]`、`G[hi+1]=F[c]+J[c]`，hi 是最后一个非空组。定义 `M(g)=lo+hi−g`。这些都是按格式在 elaboration 时可定的常量。

设 `A=Σ(i<lo) l[i]`，即已排在当前通道外侧的所有通道总长。P1 当前通道的高界为 R−H−A。该通道内大的组号放在高位，故 g 的高界还需减去本通道 **严格在 g 之后** 的长度，再减自身才得到低地址。

```text
P1_end_excl[g] = R-H-A-sum(l[i], g<i<=hi)
P1_start[g]    = P1_end_excl[g]-l[g]
P0_start[g]    = H+sum(l[i], i<g)
P0_end_excl[g] = P0_start[g]+l[g]
```

这就是 P1 中同时出现前缀与后缀的含义。硬件把通道顺序保持为 C0、C1、…，仅将每个通道内的组长顺序镜像一次，便可用同一棵前缀加法网络。求出地址后再镜像回自然编号。对每个非空组并行生成两套固定连接。

```text
scan[g] = p ? L[T[M(g)]] : L[T[g]]
v0[g]   = zero_extend_10(scan[g])
v1[g]   = v0[g] + (g>=1 ? v0[g-1] : 0)
v2[g]   = v1[g] + (g>=2 ? v1[g-2] : 0)
v3[g]   = v2[g] + (g>=4 ? v2[g-4] : 0)
P[0]    = 0
P[g+1]  = v3[g]
addr[T[g]] = p ? (R-H)-P[M(g)+1] : H+P[g]
```

未分配 pair 的组，scan 和目的 addr 固定 0。已分配 pair 但 w 全零的组照常参与计算，其区间为空。每个加法级和地址都用 10 位，三层为同一流水级内的组合逻辑。P0 用不含自身的 P[g]，P1 用包含自身的 P[M(g)+1]。S3 只需低地址，长度已用于安排相邻组。

### 7.3　包长与越界

```text
used = zero_extend_10(H) + P[8]
sz   = (used + 7) >> 3
err2 = err1 || used==0 || used>R || used>V
```

有效包 P0 的区间为 `[0,used)`，P1 为 `[R-used,R)`。P1 在 S0 已要求 V=R。每包单独向上取整到 7 位字节数，到 u_out 才把两包字节数相加。若无效快照产生下溢地址，其提取值不能影响合法输出，应由 err2 屏蔽。不能通过截断地址让越界变成合法包。

<a id="s8"></a>

## 8　S3　并行提取、符号扩展和快照去重

### 8.1　先对齐再取样

每个通道先按 `anchor=(E >> anchor_start[c]) & mask32(W[c])` 取低 W 位，写入 `pos(c,0)`。各物理窗口按下表并行展开。B 是固定对齐宽度，Nw 是候选源的 32 位字数。

| s | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| B | 96 | 80 | 72 | 72 | 64 | 64 | 64 | 64 |
| Nw | 4 | 4 | 4 | 4 | 3 | 3 | 3 | 3 |
| 可提取 pair 数 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 8 |

把 D 高端补 `32×(Nw−1)` 个零。从字号 t=0～23 各接出 `candidate[t]=padded[32*t +: 32*Nw]`。a=addr[s]，选 `candidate[a[9:5]]`，逻辑右移 `a[4:0]`，保留低 B 位 aligned。源宽覆盖 B 加最大移位 31。组长为 0 时不会使用候选中的任何一位。若选择器用 case 实现，超出 0～23 的分支可给零，合法非零提取不会走到该分支。

**窗口可重叠，样本不会重复写。** 例如窗口 0 组长只有 24，仍截取 96 位。局部 pair 只使用前 24 位，剩下 72 位即使包含别组的内容，也没有任何有效成员把它们写入本组。真正的组末端由 `addr[s]+L[s]` 给出，成员截断由各自 w 实现，无需传末端地址或额外做一次整窗掩码。

### 8.2　局部起点和符号扩展

从 LAYOUT 的 X 和 ix_start 按 6.1 再译码，按 4.1 接到窗口。因单成员只可能在最后，任一有效 pair 之前的所有 pair 都有两个成员。直接求 w 的前缀，最后补低位 0。

```text
u0[h] = w[h]
u_next[h] = u_prev[h] + (h>=distance ? u_prev[h-distance] : 0)
local[0]  = 0
local[h]  = {u_last[h-1],1'b0}                  // h>0
pair_data = low64(aligned >> local[h])
bits0     = pair_data[31:0]
bits1     = low32(pair_data >> w[h])
```

u 是 6 位，4 pair 用距离 1、2，8 pair 再用 4。local 为 7 位。low64 对短结果补零，右移宽度为 32 时 bits1 仍取到 pair_data 高 32 位。对每个成员的 32 位 bits 执行

```text
mask32(w) = 32'hffff_ffff >> (6'd32-w)
sign_idx  = low5(w-1)
sign      = (w!=0) && bits[sign_idx]
expanded  = (bits & mask32(w)) | ({32{sign}} & ~mask32(w))
```

w=0 得 0，w=32 保留原值。例 w=3 的 101 表示 −3，扩到 11 位为 0x7fd。按 `pos(c,k)` 和 `pos(c,k+1)` 写低 W[c] 位，single 不写第二项。为每个格式生成 512 位固定布线，按 f 选择其中一个，保留格式 0、15 接零。至此 samples 已经按原始像素顺序排列，只是 k>0 暂时存差分。错误时 f、z、sz、samples 清零，err=1，id、p 不变。

### 8.3　每包只写一次结果

令 `tag={id,p}`。result_sent 每个 tag 占 1 位，异步清零。以下 ready 用 S3 输出缓冲的输入 ready，绝不能用 REG OUT 的 ready 代替。

```text
emit          = (!err2 || final) && !result_sent[tag]
layout_ready  = !emit || output_ready
take          = layout_valid && layout_ready
slice_valid_i = layout_valid && emit
if take && final          then result_sent[tag]' = 0
else if take && emit      then result_sent[tag]' = 1
else                           保持
```

| 旧 sent | final | 本快照 | 消费时的效果 |
|---:|---:|---|---|
| 0 | 0 | 错误或不完整 | 丢弃并等待更长快照 |
| 0 | 0 | 成功 | 发成功结果，置 sent |
| 0 | 1 | 任意 | 发成功或错误结果，清 sent |
| 1 | 0 | 任意 | 丢弃，保持 sent |
| 1 | 1 | 任意 | 丢弃，清 sent，允许 ID 后续重用 |

仅需要发结果时才等待输出缓冲。第一次完整的 P0 所引用的低位已固定，后续输入只追加高位，所以允许提前成功。即使提前成功，分发端仍要送最终快照，以复位该标签的抑制位。

<a id="s9"></a>

## 9　uddc_delta_cal 和 uddc_reconstruct_pixel

### 9.1　从串行预测关系推导四级布线

先明确要还原的数值。对一个通道，以 W 位模加运算表示，`Y[0]=anchor`。k>0 时，若 k 不在行首则前驱为 k−1，行首前驱为 k−r。`Y[k]=Y[pred(k)]+delta[k] mod 2^W`。逐个追溯时先向左到行首，再沿第一列向上。fmt14 的 r=1，始终沿 k−1 追溯。

硬件使用并行前缀。S4、S5、S6、S7 的距离 d 依次为 1、2、4、8。每一级的 A 等于上一级整个 512 位输出，S4 的 A 取 S3 samples。对每个有效格式、通道和样本生成 B 的固定接线，再按传入本级的 f 选择 B。

```text
col   = k & (r-1)
depth = d<=col ? d : col+(d-col)*r
dst   = base[c]+k*stride
if k>=depth:
    src = base[c]+(k-depth)*stride
    B[dst +: W[c]] = A[src +: W[c]]
else if S7 && z && f in {4,5,9,10,11} && c in {0,2}:
    src = base[1]+k*stride+((f==9 && c==2) ? 1 : 0)
    B[dst +: W[c]] = A[src +: W[c]]
else:
    B[dst +: W[c]] = 0
```

深度可用 7 位，实际取样地址用 9 位。一个级内全部源都取旧 A。各级输出分别覆盖从自身起最多 2、4、8、16 个节点。最长链是 fmt1 的 k=63，共 7 次左移和 7 次上移，包含自身共 15 项。S4 读入的根已是 anchor，后面无需另加一次。

例如 r=4、k=6 的完整链为 `6→5→4→0`。S4 在 6 计算 D6+D5，在 4 计算 D4+anchor。S5 的 6 从上一级的 4 读取后两项并合并。S6 没有更远的祖先。这说明跨行时不能直接把线性索引减 d。

### 9.2　32 位字内可控进位

每一级实例化 16 个组合 `uddc_simd_add32`，字 i 接 `A[32*i +: 32]`、`B[32*i +: 32]`，和写回同一位置。四级独立，格式间共享同级的加法硬件。控制由本级 f 和静态字号产生。每个样本字段独立按自身宽度取模，任意格式均无单个字段跨过 32 位字边界。

| f | 从最低位到最高位的字段 | 需要阻断的进位目标位 | carry_enable 十六进制 |
|---|---|---|---|
| 1、6、10 | 8+8+8+8 | 8、16、24 | B6 |
| 2、4、7 | 16+16 | 16 | F7 |
| 3、5、12、14 | 32 | 无 | FF |
| 8 | 24+8 | 24 | BF |
| 9 | 11+11+10 | 11、22 | DB |
| 11 | 10+10+10+2 | 10、20、30 | 6D |
| 13 偶数字 | 32 | 无 | FF |
| 13 奇数字 | 8+24 | 8 | FE |
| 0、15 | 结果清零 | 默认全通 | FF |

内部用一对 40 位向量 ea、eb 加八个控制位置。边界数组 `b=[0,8,10,11,16,20,22,24,30,32]`，使能位 0～7 依次对应进入 bit 8、10、11、16、20、22、24、30 的进位。对 i=0～8 静态展开以下连接。

```text
lo = b[i]
n  = b[i+1]-lo
e  = lo+i
ea[e +: n] = a[lo +: n]
eb[e +: n] = b_input[lo +: n]
if i<8:
    ea[e+n] = carry_enable[i]
    eb[e+n] = 0
sum[lo +: n] = es[e +: n]
es = low40(ea+eb)                       // 全部段共用这一条加法
```

控制位算的是 enable+0+cin，其进位输出恰为 enable AND cin。舍弃该位自身的和与最高位外溢。以 fmt9 为例，C0 占 [10:0]，C1 占 [21:11]，C2 占 [31:22]。C0 的 bit 7→8 和 9→10 要通过，10→11 必须截断。令 a=0x000007ff、b_input=1，fmt9 得 0，fmt3 得 0x00000800。前者保留 C0 模 2048 的结果，且 C1 不会被多加 1。补码负数也按此规则处理。

### 9.3　S7 同时承担最后一级预测和颜色恢复

| 条件 | S7 对该样本的 B |
|---|---|
| 有距离 8 的祖先 | 取 S6 的该祖先。只有 fmt1、2、6 存在这类样本 |
| f 为 4、5、9、10、11 且 z=1，目标 C0 | 同一 k 的 S6.C1 |
| 同上，目标 C2 且 f=9 | S6.C1[10:1]，即 11 位无符号值右移 1 |
| 同上，目标 C2 且 f≠9 | 同一 k 的 S6.C1 |
| 其他 | 0 |

颜色格式在 S6 后已完成自身预测，故上述两种加法不会争用同一字段。颜色恢复包括 k=0。C1 与存在的 C3 不做颜色相加。以 fmt9 为例，`C0'=(C0+C1) mod 2048`，`C2'=(C2+(C1>>1)) mod 1024`。两个包各自用自己的 z。

### 9.4　元数据和独立输出寄存

S4 在 s_error 时把 f 置 0，其余 id、p、z、err、sz 直接带入。以后各级透传自身输入的元数据。每一级只要 err 或 f=0、15 就把 sums 置零，否则写 16 个字的和。S7 输出 pixels，已消耗 z。四级间按第 2 节的握手逐级停顿。

`uddc_reconstruct_pixel` 必须保留独立两项 REG OUT。写入 `{id,p,err?0:f,sz,err,err?0:pixels}`，读口即 result。此处不再做转置或颜色加法，也不重算 sz。发生解析错误时 sz 已在 S3 清零。省略这个缓冲会同时改变首拍延迟、在途容量和反压路径。

<a id="s10"></a>

## 10　uddc_package_out　合包、顺序输出和退休

### 10.1　存储、接收与并发写

按上下文建立顺序维护深度 N 的 FIFO。order_mem 每项 U 位只存 ID，head 和 tail 各 S 位，count 为 K 位，输出 beat 为 2 位。另有 N 份可按 ID 随机访问的槽。

| 每槽字段 | 位数 | 异步复位 | 用途 |
|---|---:|---|---|
| live、clear_done | 各 1 | 0 | 上下文存在、Clear 已回写 |
| done、errors | 各 2 | 0 | bit p 对应包 p |
| raw_mem | 1024 | 不清 | 整个单元输出 |
| mode_mem | 4 | 不清 | 建上下文时的 CBMD |
| fmt0、fmt1 | 各 4 | 不清 | P0、P1 格式 |
| size0、size1 | 各 7 | 不清 | P0、P1 的字节数 |

head、tail、count、beat 复位为 0，order_mem 不清。以下 ic、ip、ix 分别为 ctx、pkg、clear 入口 ID。先用完整 ID 做范围判断，比较宽度 max(U,32)，实际寻址取低 S 位。

```text
head_id     = count!=0 ? order_mem[head] : 0
ctx_ready   = count<N && ic<N && !live[ic]
pkg_ready   = ip<N && live[ip] && !done[ip][p]
clear_ready = ix<N && live[ix] && !clear_done[ix]
push        = ctx_valid && ctx_ready
wp          = pkg_valid && pkg_ready
wc          = clear_valid && clear_ready
```

- push 时 order_mem[tail] 写 ic，tail 取 inc(tail)。槽 ic 的 live 置 1，mode_mem、raw_mem 分别写 ctx_cbmd、ctx_raw，清 clear_done、done、errors。旧 fmt 和 size 等相应包到达后覆盖。
- wp 时写 `raw_mem[ip][512*p +: 512]` 及相应 fmt、size，写 errors[ip][p]=pkg_error，done[ip][p] 置 1。即使是报错的包也必须置 done。
- wc 时写整项 raw_mem[ix] 并置 clear_done[ix]。三路独立握手，可在同拍更新不同槽。输入分发保证同一 ID 只走对应模式，响应 ready 本身不再判断模式。按写优先级，raw_mem 为 wc 高于 wp 高于 push，标志的响应更新高于 push 清零，live 的退休清除高于 push 置位。
- ready 只看旧状态。满队列同拍 pop 不能接替 push，刚建的 ID 不能同拍接收响应。

### 10.2　队首旁路与错误判定

count 非零时，用 head_id 读出 mode、raw、done、errors、两份 fmt 和 size。若 `wp && ip==head_id`，在组合视图上同步覆盖对应半个 raw、该包的 done、error、fmt、size，再进行下列判断。**数据、完成标志、校验字段必须一起旁路**。wp 仍按 10.1 写缓存，即使 m_ready 为 0，下一拍也能由缓存维持相同输出。ctx 和 Clear 均无此旁路。

令 a、b 为队首视图的 size0、size1，各自零扩为 8 位后求和 t。两者都必须非零，另需满足下表。

| mode | t 要求 | 独立要求 |
|---|---|---|
| 1 | t ≤ 32 | 无 |
| 2 | 32 < t ≤ 64 | a ≤ 32 且 b ≤ 32 |
| 3 | 32 < t ≤ 64 | a < 32 且 b > 32 |
| 4 | 32 < t ≤ 64 | a > 32 且 b < 32 |
| 5 | 64 < t ≤ 96 | 无 |

```text
dic       = 1<=mode && mode<=5
available = count!=0 && (mode==0 ? 1 : (mode>=6 ? clear_done[head_id] : (&done_view)))
unit_err  = available && dic && ((|errors_view) || fmt0_view!=fmt1_view || !sizes_valid)
m_valid   = available
m_sop     = beat==0
m_last    = beat==3
m_error   = unit_err
m_data    = (count==0 || unit_err) ? 0 : raw_view[256*beat +: 256]
```

实际检查集合到此结束。不会要求两包 decor 或策略相同，不单独校验填充位、CRC 或另设单包 68 B 上限。即使一个包先报错，仍等两包到齐后输出四拍全零，保持后续单元边界。空队列时 SOP 可能为高，接收端用 m_valid 限定。

### 10.3　输出拍号和提交顺序

每次 `m_valid && m_ready` 将 beat 加一，拍 3 握手时清零。`pop=m_valid && m_ready && m_last`，同时 `retire_valid=pop`、`retire_unit_id=head_id`。pop 时 head 取 inc(head)，清 live[head_id]，其他槽数据留待重写。每拍 `count'=count+push−pop`。只有队首能驱动输出，后到的 Raw 或 Clear 即使已完成也不能越过较早的 DIC。若第 4 拍停顿，beat、ID、错误和数据都保持，不能提前释放 ID。

<a id="s11"></a>

## 11　可逐位、逐拍复现的算例

### 11.1　输入一个 64 B 单元

CBMD=2，P0、P1 均为 fmt9，P0 的 decor=0，P1 的 decor=1。每行一个 256 位整数，最左是该拍最高位，先发送第一行。两拍 has_data=1，第一拍 SOP，第二拍 LAST。

```text
0000000000000000000000048d159e26af12345678a5c6ffc02fff44804204a4
270804204affe017ffa5c648d159e2468acf1357800000000000000000000000
```

两包除了 decor 以外使用相同字段。C=3，头长 10，策略按 C0 到 C2 为 1、0、0。索引长度分别为 24、3、3。I=40，H=40+11+11+10=72。下表地址列全为 D 的绝对半开区间。

| 字段 | 数值 | P0 | P1 |
|---|---|---|---|
| 头 | 含保留位、格式、decor、策略 | [0,10) | [502,512) |
| C0 索引 | 0x201081 | [10,34) | [478,502) |
| C1 索引 | 1 | [34,37) | [475,478) |
| C2 索引 | 2 | [37,40) | [472,475) |
| C0 anchor | 2047 | [40,51) | [461,472) |
| C1 anchor | 5 | [51,62) | [450,461) |
| C2 anchor | 1023 | [62,72) | [440,450) |
| C0 差分块 | 0xa5c6 | [72,88) | [424,440) |
| C1 差分块 | 0x12345678 | [88,118) | [394,424) |
| C2 差分块 | 0x123456789abc | [118,163) | [349,394) |

P1 的三个 ix_start 分别为 73、70、67，把它们加 405 就得到表中索引低位。anchor_start 为 141、130、120，加 320 得到 anchor 低位。

### 11.2　从索引到窗口

C0 从低到高每 3 位读一个 code，得到 `[1,0,2,0,1,0,0,1]`，对应 w 为 `[2,0,3,0,2,0,0,2]`。C1、C2 的 w 分别全为 2、3。三个通道最后一对均为 single。S1 的 L 按窗口 0～7 排为 `[24,21,10,12,2,10,4,8]`。

```text
P0 scan  = [10,4,2,12,8,10,24,21]
P0 P     = [0,10,14,16,28,36,46,70,91]
M        = [2,1,0,5,4,3,7,6]
P1 scan  = [2,4,10,10,8,12,21,24]
P1 P     = [0,2,6,16,26,34,46,67,91]
```

| g | 通道 | j 范围 | s | 长度 | P0 有效区间 | P1 有效区间 |
|---:|---|---|---:|---:|---|---|
| 0 | C0 | 0～2 | 2 | 10 | [72,82) | [424,434) |
| 1 | C0 | 3～4 | 6 | 4 | [82,86) | [434,438) |
| 2 | C0 | 5～7 | 4 | 2 | [86,88) | [438,440) |
| 3 | C1 | 0～2 | 3 | 12 | [88,100) | [394,406) |
| 4 | C1 | 3～4 | 7 | 8 | [100,108) | [406,414) |
| 5 | C1 | 5～7 | 5 | 10 | [108,118) | [414,424) |
| 6 | C2 | 0～3 | 0 | 24 | [118,142) | [349,373) |
| 7 | C2 | 4～7 | 1 | 21 | [142,163) | [373,394) |

单看 P1 的 g=4，先扣 C0 的 16 位，再扣 C1 内 g=5 的 10 位，高界为 512−72−16−10=414。再扣自身 8 位，低址为 406，即 `440−P[5]`。窗口 7 从 bit 406 对齐取 64 位，两个有效 pair 的 local 分别为 0、4，只消费 bit 406～413。两个包各用 72+91=163 位，各自取整 21 B，总计 42 B，满足 CBMD=2。

### 11.3　从样本到输出字

C0 第一个 pair 取 0xa5c6 低四位 0110，先取低两位 10 得 −2，再取 01 得 +1。第二对宽度为 0，第三对的起点仍为 bit 4。下表用带符号十进制表示 S3 的非根 delta，后续按字段无符号模值显示。每项顺序均为 (C0,C1,C2)。

| k | S3 两包相同 | S4 | S5 | S6 亦即 P0 的 S7 | P1 的 S7 |
|---:|---|---|---|---|---|
| 0 | (2047,5,1023) | (2047,5,1023) | (2047,5,1023) | (2047,5,1023) | (4,5,1) |
| 1 | (−2,0,−4) | (2045,5,1019) | (2045,5,1019) | (2045,5,1019) | (2,5,1021) |
| 2 | (1,−2,−1) | (2047,2046,1019) | (2046,3,1018) | (2046,3,1018) | (1,3,1019) |
| 7 | (0,1,−2) | (3,2,1023) | (2047,1,1021) | (2046,6,1020) | (4,6,1023) |

k=0 的 P1 执行 `(2047+5) & 2047=4` 和 `(1023+(5>>1)) & 1023=1`。按 `(C2<<22) | (C1<<11) | C0` 拼字，P0 首字为 0xffc02fff，P1 首字为 0x00402804。下面是 m_error=0 时的四次 m_data 握手，前两行来自 P0，后两行来自 P1。

```text
ff0037feff802ffeff4027fbff0037ffff0017fefe801ffefec02ffdffc02fff
ff0037fd00002fff01002fff00403fff00003ffeffc047feff403800ffc03fff
ffc0300400002803ffc027ffffc03005ff401000fec01801ff40280200402804
ffc0300300802804018028040100380600c0380500c040060000380700803806
```

保持输入不变，仅改 CBMD 为 3 或 4，都会因大小关系错误而得到四拍全零。另三种独立变体均用 CBMD=2，分别置 D[0]、置 D[511]、翻转 D[506]。前两种击中两端保留位，最后一种把 P1 的格式从 9 改为 8，使两包格式不一致。此时 P1 解出 33 B，也违反模式 2 的单包大小条件。每种变体四拍 error 均为 1。

### 11.4　时钟沿和空流水延迟

T0 为首拍输入握手的上升沿。假设复位后空机，后续拍连续，输出始终 ready，各缓冲无阻塞。下表列接受事件的时钟沿。设 Jreg 为三个可选解析寄存点的开启数，默认 3。

| 模式 | 建 ctx | 关键事件 | 首拍，全开 | 首拍，全旁路 |
|---|---|---|---|---|
| Raw | T4 | T0～T3 收满，T4 写输出槽 | T5 | T5 |
| Clear | T1 | T2 接受请求，T3 写回 | T4 | T4 |
| DIC 1 | T0 | T1 P1 入队，T2 解析端接受 P1 | T11 | T8 |
| DIC 2、3、4 | T0 | T2 P1 入队，T3 解析端接受 P1 | T12 | T9 |
| DIC 5 | T0 | T3 P1 入队，T4 解析端接受 P1 | T13 | T10 |

若 DIC 有 b 拍输入，P1 在 T(b+1) 进入解析端，经过 Jreg 个可选边界与六个固定边界，首拍输出在 `T(b+7+Jreg)`。无反压时另三拍依次为首拍后 1、2、3 拍。不能把该延迟套到等待前序单元或缓存已满的情况。

以 CBMD=5、默认寄存为例，逐拍跟踪决定首拍可用时间的 P1。表中写缓冲表示在该沿写入，下一拍可从缓冲读出。

| 沿 | 本单元事件 |
|---|---|
| T0 | 低 32 B、ctx、P0 32 B 快照入队 |
| T1 | 中 32 B、P0 64 B 快照入队，解析前一快照 |
| T2 | 高 32 B、P0 96 B 最终快照入队 |
| T3 | P1 96 B 最终快照入队，释放输入槽 |
| T4、T5、T6 | P1 依次写 INDEX、OFFSET、LAYOUT |
| T7 | P1 写 S3 输出缓冲 |
| T8～T11 | 依次写 S4、S5、S6、S7 |
| T12 | P1 写 REG OUT |
| T13 | P1 被 u_out 接受并旁路到队首判断，输出 P0 低 256 位 |
| T14～T16 | 依次输出剩余三拍，T16 退休 |

若 T13 起 m_ready=0，P1 仍可被 u_out 接受，T13 后从已存的槽继续输出相同首拍。只在真正的输出握手后移动 beat。若 P0 在首个快照已成功，则 T5 写 S3 输出，T6、T7 消费并丢弃其余 P0 快照，T7 清该包 sent。P1 的时刻不变。

<a id="s12"></a>

## 12　重建检查与验收

### 12.1　从常量表到 RTL

建议将格式表写成本地常量，按 f、通道、组、pair、成员静态生成映射。运行时只选择当前格式的连接结果和宽度。每级的组合变量以所在级的元数据驱动。接通数据前先验证以下不变量。

| 检查点 | 必须满足 |
|---|---|
| 静态布局 | 对 14 个有效格式，所有 pos 切片不重叠，恰好覆盖 512 位。G[8]=ΣJ，T 为 0～7 的排列 |
| 最大组长 | 令所有合法 w=W，逐组统计实际成员数乘 W，必须不超过对应 B。每组 pair 数不超过物理容量 |
| 两端布局 | 每个通道内各非空组按 g 连续递增。P0 的首差分低址 H，P1 的最后一个通道低址 R−used |
| 流控 | cnt∈[0,2]，count∈[0,N]，相同 ID 退休前不能再次 push。停顿后未复位时 valid 和负载稳定 |
| 去重 | 每个 DIC 上下文 P0、P1 各返回一次。最终快照被消费后对应 sent=0 |
| 模加 | 对各 f、各字，按字段切分后独立加再截位，应与第 9 节整个 32 位结果相同 |
| 错误 | 任何包失败、格式不等或大小不符时整单元四拍均报错且为零，后续单元的拍号和 ID 不受污染 |

仓库里的实现使用显式定宽 logic、独立命名的负载字段、本地格式常量和具名 generate。每行声明一个变量，每个时序或组合过程只驱动一个目标，状态机采用三段式。保持 `de_rs_reg` 的深度、握手时刻和数据拼接顺序。参见 [RTL 编写规范](../rtl/STYLE.md)。

### 12.2　测试方法和范围

用附录 B 对完整合法分帧输入构建参考队列。输入收到 LAST 时压入预期 1024 位和错误位，输出仅在握手时比较相应的 256 位。测试中固定 Clear 配置。若运行时更新配置，按 3.5 的请求握手时刻采样。对有效停顿周期另外比较前一拍的 valid、data、sop、last、error。复位清空期望队列和拍号。

建议覆盖全局及逐对策略、0 位及满宽、fmt11 C3 非法码、fmt14 尾样本、窗口跨字、P0 提前完成和跳过快照、P1 反向索引、32/64/96 B 大小边界、连续不同格式、输出首末拍阻塞及同编号复用。在仓库根目录可使用以下入口。

```bash
python3 tests/check_rtl_style.py
bash tests/run_de_rs_reg.sh
bash tests/run_uddc_parser.sh
bash tests/run_uddc_simd.sh
bash tests/run_uddc.sh
UDDC_PARSE_INDEX_REG=0 UDDC_PARSE_OFFSET_REG=0 UDDC_PARSE_LAYOUT_REG=0 bash tests/run_uddc.sh
```

**本报告的交叉检查**使用 tests/uddc_generate.py 产生的 908 个单元和 tests/uddc_latency_vectors.py 的 1,698 个单元。附录 B 逐条比较 raw 与 error。将 2,606 个单元串起来，在 N=4 的 RTL 仿真中分别启用和旁路全部三个可选边界，随机插入输入空拍与输出反压。两次各通过 10,424 拍数据、错误、分帧、顺序和稳定性检查及 9 个复位恢复场景。第 11 节单独用一个正确样本和五个变体做连续输入输出测试，两种配置均通过。该组仿真取 N=4，模块默认 N=8。周期表基于无阻塞握手，未据此推算工艺频率或面积。

<a id="ports"></a>

## 附录 A　可直接建立文件的 SystemVerilog 接口

以下为空模块骨架，顺序与解码部分的编译清单一致。每个模块各存为同名 .sv，填入主体时保留端口方向与维度。三个宏默认定义放在 uddc_channel_split 所在文件的模块声明之前。复用已有模块时请避免重复定义。

### de_rs_reg

```systemverilog
module de_rs_reg #(
    parameter logic [31:0] NORST = 32'd1,
    parameter logic [31:0] PLD_W = 32'd256
) (
    input logic aclk_i,
    input logic aresetn_i,
    input logic valid_i,
    input logic ready_i,
    input logic [PLD_W-1:0] payload_i,
    output logic ready_o,
    output logic valid_o,
    output logic [PLD_W-1:0] payload_o
);
endmodule
```

### uddc_dec_split

```systemverilog
module uddc_dec_split
    #(
        parameter logic [31:0] UNIT_ID_W = 4,
        parameter logic [31:0] UNIT_SLOTS = 8
    )
    (
        input logic clk,
        input logic rst_n,
        input logic s_valid,
        output logic s_ready,
        input logic [255:0] s_data,
        input logic s_sop,
        input logic s_last,
        input logic s_has_data,
        input logic [3:0] s_cbmd,
        output logic ctx_valid,
        input logic ctx_ready,
        output logic [UNIT_ID_W - 1:0] ctx_unit_id,
        output logic [3:0] ctx_cbmd,
        output logic [1023:0] ctx_raw,
        output logic pkg_valid,
        input logic pkg_ready,
        output logic [UNIT_ID_W - 1:0] pkg_unit_id,
        output logic pkg_pkg_id,
        output logic [3:0] pkg_cbmd,
        output logic [767:0] pkg_region,
        output logic [6:0] pkg_available_bytes,
        output logic pkg_final,
        output logic clear_valid,
        input logic clear_ready,
        output logic [UNIT_ID_W - 1:0] clear_unit_id,
        output logic [3:0] clear_index,
        input logic retire_valid,
        input logic [UNIT_ID_W - 1:0] retire_unit_id
    );
endmodule
```

### uddc_clear_recon

```systemverilog
module uddc_clear_recon
    #(
        parameter logic [31:0] UNIT_ID_W = 4
    )
    (
        input logic clk,
        input logic rst_n,
        input logic [9:0][127:0] cfg_clear_pattern,
        input logic s_valid,
        output logic s_ready,
        input logic [UNIT_ID_W - 1:0] s_unit_id,
        input logic [3:0] s_index,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic [1023:0] m_raw
    );
endmodule
```

### uddc_parse_stage

```systemverilog
module uddc_parse_stage #(
    parameter logic REGISTERED = 1'b1,
    parameter logic [31:0] DATA_WIDTH = 1
) (
    input logic clk,
    input logic rst_n,
    input logic s_valid,
    output logic s_ready,
    input logic [DATA_WIDTH-1:0] s_data,
    output logic m_valid,
    input logic m_ready,
    output logic [DATA_WIDTH-1:0] m_data
);
endmodule
```

### uddc_channel_split

```systemverilog
`ifndef UDDC_PARSE_OFFSET_REG
`define UDDC_PARSE_OFFSET_REG 1
`endif
`ifndef UDDC_PARSE_INDEX_REG
`define UDDC_PARSE_INDEX_REG 1
`endif
`ifndef UDDC_PARSE_LAYOUT_REG
`define UDDC_PARSE_LAYOUT_REG 1
`endif

module uddc_channel_split
    #(
        parameter logic [31:0] UNIT_ID_W = 4,
        parameter logic OFFSET_REGISTERED = `UDDC_PARSE_OFFSET_REG,
        parameter logic INDEX_REGISTERED = `UDDC_PARSE_INDEX_REG,
        parameter logic LAYOUT_REGISTERED = `UDDC_PARSE_LAYOUT_REG
    )
    (
        input logic clk,
        input logic rst_n,
        input logic s_valid,
        output logic s_ready,
        input logic [UNIT_ID_W - 1:0] s_unit_id,
        input logic s_pkg_id,
        input logic [3:0] s_cbmd,
        input logic [767:0] s_region,
        input logic [6:0] s_available_bytes,
        input logic s_final,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic m_pkg_id,
        output logic [3:0] m_fmt,
        output logic m_decor,
        output logic [511:0] m_samples,
        output logic [6:0] m_size_bytes,
        output logic m_error
    );
endmodule
```

### uddc_simd_add32

```systemverilog
module uddc_simd_add32 (
    input logic [31:0] a,
    input logic [31:0] b,
    input logic [7:0] carry_enable,
    output logic [31:0] sum
);
endmodule
```

### uddc_delta_cal

```systemverilog
module uddc_delta_cal
    #(
        parameter logic [31:0] UNIT_ID_W = 4
    )
    (
        input logic clk,
        input logic rst_n,
        input logic s_valid,
        output logic s_ready,
        input logic [UNIT_ID_W - 1:0] s_unit_id,
        input logic s_pkg_id,
        input logic [3:0] s_fmt,
        input logic s_decor,
        input logic [511:0] s_samples,
        input logic [6:0] s_size_bytes,
        input logic s_error,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic m_pkg_id,
        output logic [3:0] m_fmt,
        output logic [511:0] m_pixels,
        output logic [6:0] m_size_bytes,
        output logic m_error
    );
endmodule
```

### uddc_reconstruct_pixel

```systemverilog
module uddc_reconstruct_pixel
    #(
        parameter logic [31:0] UNIT_ID_W = 4
    )
    (
        input logic clk,
        input logic rst_n,
        input logic s_valid,
        output logic s_ready,
        input logic [UNIT_ID_W - 1:0] s_unit_id,
        input logic s_pkg_id,
        input logic [3:0] s_fmt,
        input logic [511:0] s_pixels,
        input logic [6:0] s_size_bytes,
        input logic s_error,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic m_pkg_id,
        output logic [3:0] m_fmt,
        output logic [511:0] m_raw,
        output logic [6:0] m_size_bytes,
        output logic m_error
    );
endmodule
```

### uddc_dic_dec

```systemverilog
module uddc_dic_dec
    #(
        parameter logic [31:0] UNIT_ID_W = 4
    )
    (
        input logic clk,
        input logic rst_n,
        input logic s_valid,
        output logic s_ready,
        input logic [UNIT_ID_W - 1:0] s_unit_id,
        input logic s_pkg_id,
        input logic [3:0] s_cbmd,
        input logic [767:0] s_region,
        input logic [6:0] s_available_bytes,
        input logic s_final,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic m_pkg_id,
        output logic [3:0] m_fmt,
        output logic [511:0] m_raw,
        output logic [6:0] m_size_bytes,
        output logic m_error
    );
endmodule
```

### uddc_package_out

```systemverilog
module uddc_package_out
    #(
        parameter logic [31:0] UNIT_ID_W = 4,
        parameter logic [31:0] UNIT_SLOTS = 8
    )
    (
        input logic clk,
        input logic rst_n,
        input logic ctx_valid,
        output logic ctx_ready,
        input logic [UNIT_ID_W - 1:0] ctx_unit_id,
        input logic [3:0] ctx_cbmd,
        input logic [1023:0] ctx_raw,
        input logic pkg_valid,
        output logic pkg_ready,
        input logic [UNIT_ID_W - 1:0] pkg_unit_id,
        input logic pkg_pkg_id,
        input logic [3:0] pkg_fmt,
        input logic [511:0] pkg_raw,
        input logic [6:0] pkg_size_bytes,
        input logic pkg_error,
        input logic clear_valid,
        output logic clear_ready,
        input logic [UNIT_ID_W - 1:0] clear_unit_id,
        input logic [1023:0] clear_raw,
        output logic m_valid,
        input logic m_ready,
        output logic [255:0] m_data,
        output logic m_sop,
        output logic m_last,
        output logic m_error,
        output logic retire_valid,
        output logic [UNIT_ID_W - 1:0] retire_unit_id
    );
endmodule
```

### uddc_dec_core

```systemverilog
module uddc_dec_core
    #(
        parameter logic [31:0] UNIT_ID_W = 4,
        parameter logic [31:0] UNIT_SLOTS = 8
    )
    (
        input logic clk,
        input logic rst_n,
        input logic s_valid,
        output logic s_ready,
        input logic [255:0] s_data,
        input logic s_sop,
        input logic s_last,
        input logic s_has_data,
        input logic [3:0] s_cbmd,
        input logic [9:0][127:0] cfg_clear_pattern,
        output logic m_valid,
        input logic m_ready,
        output logic [255:0] m_data,
        output logic m_sop,
        output logic m_last,
        output logic m_error
    );
endmodule
```

<a id="model"></a>

## 附录 B　可执行的整单元功能模型

将下方代码保存为 `uddc_reference.py`。Python 3.8 及以上可直接运行，无第三方依赖。`decode(mode,x,patterns)` 的 x 是按接收拍号左移 256×i 后按位或出的整数。patterns 含十个无符号 128 位整数，返回值是 `(raw1024,error)`。模型一次处理收齐的完整 unit，以串行前驱关系验证最终数据。输入/输出拍和停顿由第 3、10、11 节的规则单独检查。模型不模拟中间快照、队列或周期。

```python
# Python 3.8+，数据以无符号整数传递，最低位编号 0。
W = [(), (8,), (16,), (32,), (16,)*4, (32,)*4, (8,8),
     (16,16), (24,8), (11,11,10), (8,)*4, (10,10,10,2),
     (32,32), (32,8,24), (32,)*3]
ROW = [0,8,8,4,4,2,8,4,4,4,4,4,4,4,1]
COLOR = {4,5,9,10,11}

def mask(n):
    return (1 << n) - 1

def read_package(x, R, reverse):
    pos = R if reverse else 0
    def take(n):
        nonlocal pos
        lo = pos-n if reverse else pos
        if lo < 0 or lo+n > R:
            raise ValueError('region')
        pos += -n if reverse else n
        return (x >> lo) & mask(n)

    reserved, f, decor = take(2), take(4), take(1)
    if reserved or not 1 <= f <= 14:
        raise ValueError('header')
    ws = W[f]
    ns = [6,5,5] if f == 14 else [512//sum(ws)] * len(ws)
    strategy = [take(1) for w in ws]
    widths = []
    for w,n,pair in zip(ws, ns, strategy):
        q = 5 if w == 32 else 4 if w >= 16 else 3
        codes = take(q * (n//2 if pair else 1))
        lane = []
        for j in range(n//2):
            ix = (codes >> (q*j if pair else 0)) & mask(q)
            dw = 0 if ix == 0 else w if ix == mask(q) else ix+1
            if dw > w or (ix == mask(q) and w <= mask(q)):
                raise ValueError('index')
            lane.append(dw)
        widths.append(lane)
    anchors = [take(w) for w in ws]
    values = []
    for c,(w,n) in enumerate(zip(ws,ns)):
        dw = [widths[c][j//2] for j in range(n-1)]
        block = take(sum(dw))
        v = [anchors[c]]
        for k,b in enumerate(dw,1):
            d = block & mask(b)
            block >>= b
            if b and d >> (b-1):
                d -= 1 << b
            pred = k-1 if k % ROW[f] else k-ROW[f]
            v.append((v[pred]+d) & mask(w))
        values.append(v)
    if decor and f in COLOR:
        for c in (0,2):
            for k in range(ns[c]):
                green = values[1][k] >> int(f == 9 and c == 2)
                values[c][k] = (values[c][k]+green) & mask(ws[c])
    raw = sum(v << (k*sum(ws) + sum(ws[:c]))
              for c,plane in enumerate(values) for k,v in enumerate(plane))
    size = ((R-pos if reverse else pos)+7)//8
    return f,size,raw

def decode(mode, x, patterns):
    if mode == 0:
        return x & mask(1024), 0
    if mode >= 6:
        return sum((patterns[mode-6] & mask(128)) << (128*i)
                   for i in range(8)), 0
    R = [0,256,512,512,512,768][mode]
    try:
        f0,a,p0 = read_package(x,R,False)
        f1,b,p1 = read_package(x,R,True)
    except ValueError:
        return 0,1
    total = a+b
    ok = (False, total <= 32,
          32 < total <= 64 and a <= 32 and b <= 32,
          32 < total <= 64 and a < 32 < b,
          32 < total <= 64 and b < 32 < a,
          64 < total <= 96)[mode]
    if not ok or not a or not b or f0 != f1:
        return 0,1
    return p0 | (p1 << 512), 0

if __name__ == "__main__":
    lo = 0x0000000000000000000000048d159e26af12345678a5c6ffc02fff44804204a4
    hi = 0x270804204affe017ffa5c648d159e2468acf1357800000000000000000000000
    x = lo | (hi << 256)
    patterns = [0] * 10
    raw, error = decode(2, x, patterns)
    expected = [
        0xff0037feff802ffeff4027fbff0037ffff0017fefe801ffefec02ffdffc02fff,
        0xff0037fd00002fff01002fff00403fff00003ffeffc047feff403800ffc03fff,
        0xffc0300400002803ffc027ffffc03005ff401000fec01801ff40280200402804,
        0xffc0300300802804018028040100380600c0380500c040060000380700803806,
    ]
    assert error == 0
    for i, beat in enumerate(expected):
        assert ((raw >> (256*i)) & mask(256)) == beat
    for mode, data in [(2,x|1), (3,x), (4,x), (2,x|(1<<511)), (2,x^(1<<506))]:
        assert decode(mode, data, patterns) == (0,1)
    assert decode(0, raw, patterns) == (raw,0)
    patterns[9] = 0x0123456789abcdef
    assert decode(15, 0, patterns) == (patterns[9]*(mask(1024)//mask(128)),0)
    print("PASS")
```

若要复现第 12 节的向量检查，仓库测试使用的第 i 项 Clear 图样为 `sum((0x10203040+i+j) << (32*j) for j in range(4))`。每行向量为十进制 CBMD、十六进制输入、十六进制期望 raw、十进制 error，依次与 decode 的结果比较。
