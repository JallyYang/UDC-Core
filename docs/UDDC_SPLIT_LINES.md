# uddc_channel_split 逐行索引

[联合记忆网络](UDDC_SPLIT_DELTA_MAP.md) · [源文件](../rtl/uddc_channel_split.sv) · [另一个模块](UDDC_DELTA_LINES.md)

行号对应本版本的 `uddc_channel_split.sv`，点击可定位源代码。每行表格对应一个完整表达式、一组关联声明或一段展开边界。空行与闭合符随相邻语句列出。格式号使用十进制，数组从下标 0 读起。


## 模块与握手

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [1–5](../rtl/uddc_channel_split.sv#L1-L5) | `UNIT_ID_W` | 参数默认为 4，决定 unit 标签宽度，包号另占一位。 |
| [6–7](../rtl/uddc_channel_split.sv#L6-L7) | `clk,rst_n` | 上升沿传输，低有效异步复位控制状态。复位期间禁止计入握手。 |
| [8–9](../rtl/uddc_channel_split.sv#L8-L9) | `s_valid,s_ready` | 两者同高才接收输入。上游在等待时保持全部字段。 |
| [10–11](../rtl/uddc_channel_split.sv#L10-L11) | `s_unit_id,s_pkg_id` | 前者选择 unit，后者区分两个 64B 包，交付时两者都要保留。 |
| [12](../rtl/uddc_channel_split.sv#L12) | `s_cbmd` | 决定整片区域尺寸，见 237–244。 |
| [13](../rtl/uddc_channel_split.sv#L13) | `s_region` | 低位起存放整个区域，最多 768 位，后续窗口从这里取数。 |
| [14](../rtl/uddc_channel_split.sv#L14) | `s_available_bytes` | 当前已到达的前缀长度，245 行转为位。 |
| [15](../rtl/uddc_channel_split.sv#L15) | `s_final` | 该标签最后一次尝试。决定能否上报失败以及何时清除去重位。 |
| [16–17](../rtl/uddc_channel_split.sv#L16-L17) | `m_valid,m_ready` | S4 队首向 delta_cal 交付，和 S3 消费是两个事件。 |
| [18–19](../rtl/uddc_channel_split.sv#L18-L19) | `m_unit_id,m_pkg_id` | 解析失败也必须带回原标签。 |
| [20–21](../rtl/uddc_channel_split.sv#L20-L21) | `m_fmt,m_decor` | 决定后级的预测布线和 S8 颜色操作。 |
| [22](../rtl/uddc_channel_split.sv#L22) | `m_samples` | 512 位按像素交错放置。各通道 k=0 是锚点，k>0 是差分。 |
| [23–25](../rtl/uddc_channel_split.sv#L23-L25) | `m_size_bytes,m_error` | 单包占用字节数与失败标志。错误时尺寸为零。 |

## 格式、分组与窗口

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [26–27](../rtl/uddc_channel_split.sv#L26-L27) | `FORMAT_WIDTHS` | 每个格式一行，拼接最右是 C0。6 位可表示 32。 |
| [28](../rtl/uddc_channel_split.sv#L28) | `FORMAT_WIDTHS[0]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [29](../rtl/uddc_channel_split.sv#L29) | `FORMAT_WIDTHS[1]` | C0 起各占 8 位，像素步长 8 位。 |
| [30](../rtl/uddc_channel_split.sv#L30) | `FORMAT_WIDTHS[2]` | C0 起各占 16 位，像素步长 16 位。 |
| [31](../rtl/uddc_channel_split.sv#L31) | `FORMAT_WIDTHS[3]` | C0 起各占 32 位，像素步长 32 位。 |
| [32](../rtl/uddc_channel_split.sv#L32) | `FORMAT_WIDTHS[4]` | C0 起各占 16, 16, 16, 16 位，像素步长 64 位。 |
| [33](../rtl/uddc_channel_split.sv#L33) | `FORMAT_WIDTHS[5]` | C0 起各占 32, 32, 32, 32 位，像素步长 128 位。 |
| [34](../rtl/uddc_channel_split.sv#L34) | `FORMAT_WIDTHS[6]` | C0 起各占 8, 8 位，像素步长 16 位。 |
| [35](../rtl/uddc_channel_split.sv#L35) | `FORMAT_WIDTHS[7]` | C0 起各占 16, 16 位，像素步长 32 位。 |
| [36](../rtl/uddc_channel_split.sv#L36) | `FORMAT_WIDTHS[8]` | C0 起各占 24, 8 位，像素步长 32 位。 |
| [37](../rtl/uddc_channel_split.sv#L37) | `FORMAT_WIDTHS[9]` | C0 起各占 11, 11, 10 位，像素步长 32 位。 |
| [38](../rtl/uddc_channel_split.sv#L38) | `FORMAT_WIDTHS[10]` | C0 起各占 8, 8, 8, 8 位，像素步长 32 位。 |
| [39](../rtl/uddc_channel_split.sv#L39) | `FORMAT_WIDTHS[11]` | C0 起各占 10, 10, 10, 2 位，像素步长 32 位。 |
| [40](../rtl/uddc_channel_split.sv#L40) | `FORMAT_WIDTHS[12]` | C0 起各占 32, 32 位，像素步长 64 位。 |
| [41](../rtl/uddc_channel_split.sv#L41) | `FORMAT_WIDTHS[13]` | C0 起各占 32, 8, 24 位，像素步长 64 位。 |
| [42](../rtl/uddc_channel_split.sv#L42) | `FORMAT_WIDTHS[14]` | C0 起各占 32, 32, 32 位，像素步长 96 位。 |
| [43](../rtl/uddc_channel_split.sv#L43) | `FORMAT_WIDTHS[15]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [44–45](../rtl/uddc_channel_split.sv#L44-L45) | `FORMAT_SAMPLE_COUNTS` | 7 位可表示 64。计数包含锚点，实际差分少一个。 |
| [46](../rtl/uddc_channel_split.sv#L46) | `FORMAT_SAMPLE_COUNTS[0]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [47](../rtl/uddc_channel_split.sv#L47) | `FORMAT_SAMPLE_COUNTS[1]` | C0 起各有 64 个样本，分别需要 32 对。 |
| [48](../rtl/uddc_channel_split.sv#L48) | `FORMAT_SAMPLE_COUNTS[2]` | C0 起各有 32 个样本，分别需要 16 对。 |
| [49](../rtl/uddc_channel_split.sv#L49) | `FORMAT_SAMPLE_COUNTS[3]` | C0 起各有 16 个样本，分别需要 8 对。 |
| [50](../rtl/uddc_channel_split.sv#L50) | `FORMAT_SAMPLE_COUNTS[4]` | C0 起各有 8, 8, 8, 8 个样本，分别需要 4, 4, 4, 4 对。 |
| [51](../rtl/uddc_channel_split.sv#L51) | `FORMAT_SAMPLE_COUNTS[5]` | C0 起各有 4, 4, 4, 4 个样本，分别需要 2, 2, 2, 2 对。 |
| [52](../rtl/uddc_channel_split.sv#L52) | `FORMAT_SAMPLE_COUNTS[6]` | C0 起各有 32, 32 个样本，分别需要 16, 16 对。 |
| [53](../rtl/uddc_channel_split.sv#L53) | `FORMAT_SAMPLE_COUNTS[7]` | C0 起各有 16, 16 个样本，分别需要 8, 8 对。 |
| [54](../rtl/uddc_channel_split.sv#L54) | `FORMAT_SAMPLE_COUNTS[8]` | C0 起各有 16, 16 个样本，分别需要 8, 8 对。 |
| [55](../rtl/uddc_channel_split.sv#L55) | `FORMAT_SAMPLE_COUNTS[9]` | C0 起各有 16, 16, 16 个样本，分别需要 8, 8, 8 对。 |
| [56](../rtl/uddc_channel_split.sv#L56) | `FORMAT_SAMPLE_COUNTS[10]` | C0 起各有 16, 16, 16, 16 个样本，分别需要 8, 8, 8, 8 对。 |
| [57](../rtl/uddc_channel_split.sv#L57) | `FORMAT_SAMPLE_COUNTS[11]` | C0 起各有 16, 16, 16, 16 个样本，分别需要 8, 8, 8, 8 对。 |
| [58](../rtl/uddc_channel_split.sv#L58) | `FORMAT_SAMPLE_COUNTS[12]` | C0 起各有 8, 8 个样本，分别需要 4, 4 对。 |
| [59](../rtl/uddc_channel_split.sv#L59) | `FORMAT_SAMPLE_COUNTS[13]` | C0 起各有 8, 8, 8 个样本，分别需要 4, 4, 4 对。 |
| [60](../rtl/uddc_channel_split.sv#L60) | `FORMAT_SAMPLE_COUNTS[14]` | C0 起各有 6, 5, 5 个样本，分别需要 3, 2, 2 对。 |
| [61](../rtl/uddc_channel_split.sv#L61) | `FORMAT_SAMPLE_COUNTS[15]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [62–65](../rtl/uddc_channel_split.sv#L62-L65) | `GROUP_PAIR_BEGIN` | 9 个边界限定 8 个左闭右开区间。下标 8 是全包对数，空组重复边界。 |
| [66](../rtl/uddc_channel_split.sv#L66) | `GROUP_PAIR_BEGIN[0]` | G0～G7 对数为 0, 0, 0, 0, 0, 0, 0, 0，共 0 对。 |
| [67](../rtl/uddc_channel_split.sv#L67) | `GROUP_PAIR_BEGIN[1]` | G0～G7 对数为 4, 4, 4, 4, 4, 4, 4, 4，共 32 对。 |
| [68](../rtl/uddc_channel_split.sv#L68) | `GROUP_PAIR_BEGIN[2]` | G0～G7 对数为 2, 2, 2, 2, 2, 2, 2, 2，共 16 对。 |
| [69](../rtl/uddc_channel_split.sv#L69) | `GROUP_PAIR_BEGIN[3]` | G0～G7 对数为 1, 1, 1, 1, 1, 1, 1, 1，共 8 对。 |
| [70](../rtl/uddc_channel_split.sv#L70) | `GROUP_PAIR_BEGIN[4]` | G0～G7 对数为 2, 2, 2, 2, 2, 2, 2, 2，共 16 对。 |
| [71](../rtl/uddc_channel_split.sv#L71) | `GROUP_PAIR_BEGIN[5]` | G0～G7 对数为 1, 1, 1, 1, 1, 1, 1, 1，共 8 对。 |
| [72](../rtl/uddc_channel_split.sv#L72) | `GROUP_PAIR_BEGIN[6]` | G0～G7 对数为 4, 4, 4, 4, 4, 4, 4, 4，共 32 对。 |
| [73](../rtl/uddc_channel_split.sv#L73) | `GROUP_PAIR_BEGIN[7]` | G0～G7 对数为 2, 2, 2, 2, 2, 2, 2, 2，共 16 对。 |
| [74](../rtl/uddc_channel_split.sv#L74) | `GROUP_PAIR_BEGIN[8]` | G0～G7 对数为 2, 1, 1, 1, 1, 2, 4, 4，共 16 对。 |
| [75](../rtl/uddc_channel_split.sv#L75) | `GROUP_PAIR_BEGIN[9]` | G0～G7 对数为 3, 2, 3, 3, 2, 3, 4, 4，共 24 对。 |
| [76](../rtl/uddc_channel_split.sv#L76) | `GROUP_PAIR_BEGIN[10]` | G0～G7 对数为 4, 4, 4, 4, 4, 4, 4, 4，共 32 对。 |
| [77](../rtl/uddc_channel_split.sv#L77) | `GROUP_PAIR_BEGIN[11]` | G0～G7 对数为 4, 4, 4, 4, 3, 2, 3, 8，共 32 对。 |
| [78](../rtl/uddc_channel_split.sv#L78) | `GROUP_PAIR_BEGIN[12]` | G0～G7 对数为 1, 1, 1, 1, 1, 1, 1, 1，共 8 对。 |
| [79](../rtl/uddc_channel_split.sv#L79) | `GROUP_PAIR_BEGIN[13]` | G0～G7 对数为 1, 1, 1, 1, 4, 1, 1, 2，共 12 对。 |
| [80](../rtl/uddc_channel_split.sv#L80) | `GROUP_PAIR_BEGIN[14]` | G0～G7 对数为 1, 1, 1, 1, 1, 1, 1, 0，共 7 对。 |
| [81](../rtl/uddc_channel_split.sv#L81) | `GROUP_PAIR_BEGIN[15]` | G0～G7 对数为 0, 0, 0, 0, 0, 0, 0, 0，共 0 对。 |
| [82–84](../rtl/uddc_channel_split.sv#L82-L84) | `GROUP_WINDOW` | 按逻辑组号查物理窗口。每行是排列，空组也有唯一目的。 |
| [85](../rtl/uddc_channel_split.sv#L85) | `GROUP_WINDOW[0]` | G0～G7 分别接窗口 0, 1, 2, 3, 4, 5, 6, 7。 |
| [86](../rtl/uddc_channel_split.sv#L86) | `GROUP_WINDOW[1]` | G0～G7 分别接窗口 0, 1, 2, 3, 4, 5, 6, 7。 |
| [87](../rtl/uddc_channel_split.sv#L87) | `GROUP_WINDOW[2]` | G0～G7 分别接窗口 0, 1, 2, 3, 4, 5, 6, 7。 |
| [88](../rtl/uddc_channel_split.sv#L88) | `GROUP_WINDOW[3]` | G0～G7 分别接窗口 0, 1, 2, 3, 4, 5, 6, 7。 |
| [89](../rtl/uddc_channel_split.sv#L89) | `GROUP_WINDOW[4]` | G0～G7 分别接窗口 0, 4, 1, 5, 2, 6, 3, 7。 |
| [90](../rtl/uddc_channel_split.sv#L90) | `GROUP_WINDOW[5]` | G0～G7 分别接窗口 0, 4, 1, 5, 2, 6, 3, 7。 |
| [91](../rtl/uddc_channel_split.sv#L91) | `GROUP_WINDOW[6]` | G0～G7 分别接窗口 0, 1, 2, 6, 3, 4, 5, 7。 |
| [92](../rtl/uddc_channel_split.sv#L92) | `GROUP_WINDOW[7]` | G0～G7 分别接窗口 0, 1, 2, 6, 3, 4, 5, 7。 |
| [93](../rtl/uddc_channel_split.sv#L93) | `GROUP_WINDOW[8]` | G0～G7 分别接窗口 0, 4, 5, 6, 7, 1, 2, 3。 |
| [94](../rtl/uddc_channel_split.sv#L94) | `GROUP_WINDOW[9]` | G0～G7 分别接窗口 2, 6, 4, 3, 7, 5, 0, 1。 |
| [95](../rtl/uddc_channel_split.sv#L95) | `GROUP_WINDOW[10]` | G0～G7 分别接窗口 0, 4, 1, 5, 2, 6, 3, 7。 |
| [96](../rtl/uddc_channel_split.sv#L96) | `GROUP_WINDOW[11]` | G0～G7 分别接窗口 0, 2, 1, 3, 4, 6, 5, 7。 |
| [97](../rtl/uddc_channel_split.sv#L97) | `GROUP_WINDOW[12]` | G0～G7 分别接窗口 0, 1, 2, 6, 3, 4, 5, 7。 |
| [98](../rtl/uddc_channel_split.sv#L98) | `GROUP_WINDOW[13]` | G0～G7 分别接窗口 1, 2, 3, 7, 4, 5, 6, 0。 |
| [99](../rtl/uddc_channel_split.sv#L99) | `GROUP_WINDOW[14]` | G0～G7 分别接窗口 0, 1, 6, 2, 3, 4, 5, 7。 |
| [100](../rtl/uddc_channel_split.sv#L100) | `GROUP_WINDOW[15]` | G0～G7 分别接窗口 0, 1, 2, 3, 4, 5, 6, 7。 |
| [101–102](../rtl/uddc_channel_split.sv#L101-L102) | `WINDOW_BITS` | 关闭映射表后定义物理提取宽度。96+80+72×2+64×4=576 位。 |
| [103](../rtl/uddc_channel_split.sv#L103) | `WINDOW_PAIRS` | 前七窗各 4 对，末窗 8 对，分别决定 S3 的扫描级数及 S4 的并行拆对数。 |
| [104](../rtl/uddc_channel_split.sv#L104) | `METADATA_BITS` | U+795 位，包含两个标签字段、final、原始区域、两种边界、格式与颜色位。 |
| [105–106](../rtl/uddc_channel_split.sv#L105-L106) | `PAIR_BITS` | 36×6 位。只有最后一个窗口可越过常规四项，所以 4×slot+p 不会重叠。 |
| [107](../rtl/uddc_channel_split.sv#L107) | `S0_BITS` | 元数据加四个索引起点、策略、索引末端与错误。 |
| [108](../rtl/uddc_channel_split.sv#L108) | `S1_BITS` | 替换索引起点和策略，加入位宽和八个窗口实际长度。 |
| [109](../rtl/uddc_channel_split.sv#L109) | `S2_BITS` | 去掉 available，保留区域尺寸，加入锚点和窗口地址、包尺寸。 |
| [110](../rtl/uddc_channel_split.sv#L110) | `S3_BITS` | 去掉原始区域与地址，保存锚点、窗口、位宽、20 项半偏移以及标签和状态。 |
| [111](../rtl/uddc_channel_split.sv#L111) | `S4_BITS` | final 在 S3 消费时用完。输出 U+526 位。 |
| [112](../rtl/uddc_channel_split.sv#L112) | `WINDOW_BASE` | 前面各窗容量之和。末窗位于总线 [575:512]。 |
| [113](../rtl/uddc_channel_split.sv#L113) | `PACKAGE_TAGS` | 每个 unit 两个包，U=4 时有 32 位去重状态，与物理 slot 数分开。 |

## 组合量与寄存量

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [114–117](../rtl/uddc_channel_split.sv#L114-L117) | `s0_*_next` | 输入请求的 unit、方向和终态，送 670。 |
| [118–120](../rtl/uddc_channel_split.sv#L118-L120) | `s0_region*` | 原始数据、区域总位数、已收位数三者随快照传递。 |
| [121–125](../rtl/uddc_channel_split.sv#L121-L125) | `s0_header_*` | 包头长度、格式、颜色使能、策略、头错误。长度和头错误仅在本级合并使用。 |
| [126–128](../rtl/uddc_channel_split.sv#L126-L128) | `s0_index_*` | 四个起点和共同末端分别用于读取索引与定位锚点。error 直接传递头错误，长度由 S2 检查。 |
| [129–134](../rtl/uddc_channel_split.sv#L129-L134) | `s0_unit_id…available_bits` | 129–131 是 S0 队首身份，132–134 是同一快照数据和边界。 |
| [135–140](../rtl/uddc_channel_split.sv#L135-L140) | `s0_format_id…error` | 格式与 decor 继续传递，索引起点和策略供 S1 解码，末端和错误随包传播。 |
| [141–142](../rtl/uddc_channel_split.sv#L141-L142) | `s1_pair_width_next,s1_pair_width` | 141 是组合选出的物理位宽，142 是寄存值。组长计算读前者。 |
| [143–144](../rtl/uddc_channel_split.sv#L143-L144) | `s1_error_next,s1_window_length_next` | 一个累计错误位，八个实际位长。与 141 一并写入 S1。 |
| [145–150](../rtl/uddc_channel_split.sv#L145-L150) | `s1_unit_id…available_bits` | 145–147 标识快照，148–150 提供 S2 原数据和边界。 |
| [151–155](../rtl/uddc_channel_split.sv#L151-L155) | `s1_format_id…window_length` | 151–152 选择布局并携带颜色，153–155 给出索引末端、状态和物理长度。 |
| [156–159](../rtl/uddc_channel_split.sv#L156-L159) | `s2_*_next` | 四个局部锚点地址、八个全局窗口地址、向上取整尺寸和累计错误。 |
| [160–166](../rtl/uddc_channel_split.sv#L160-L166) | `s2_unit_id…decor` | 160–162 保持标签，163–164 供边缘切片，165–166 保持格式与颜色。 |
| [167–171](../rtl/uddc_channel_split.sv#L167-L171) | `s2_pair_width…error` | 位宽供组内扫描，两个地址数组供实际取位，尺寸和错误继续传递。 |
| [172–177](../rtl/uddc_channel_split.sv#L172-L177) | `s3_unit_id…decor` | S3 队首提供去重标签、final、输出格式选择及颜色开关。 |
| [178–181](../rtl/uddc_channel_split.sv#L178-L181) | `s3_anchors,s3_window_data` | 两对 next 与队首信号，分别承载 4×32 位锚点及 576 位窗口数据。 |
| [182–184](../rtl/uddc_channel_split.sv#L182-L184) | `s3_pair_width,s3_half_offset` | 位宽与半偏移由同一快照生成。183 是打拍前，184 是打拍后。 |
| [185–188](../rtl/uddc_channel_split.sv#L185-L188) | `s3_size_bytes…ready` | 最后两项元数据和队首接口。s3_ready 受去重判断影响。 |
| [189–193](../rtl/uddc_channel_split.sv#L189-L193) | `s4_*_next` | 交付前屏蔽错误的四个字段，错误标志本身取自 S3。 |
| [194–195](../rtl/uddc_channel_split.sv#L194-L195) | `s4_valid_next,s4_input_ready` | 前者表示要交付，后者表示 S4 有空位。写入需要二者同时成立。 |
| [196–201](../rtl/uddc_channel_split.sv#L196-L201) | `s0/s1/s2_valid,ready` | 三对队首握手，分别连接 S0→S1、S1→S2、S2→S3。 |
| [202–203](../rtl/uddc_channel_split.sv#L202-L203) | `emit_result,snapshot_consumed` | 是否需要响应与是否移除队首分开，重复快照可只消费。 |
| [204–205](../rtl/uddc_channel_split.sv#L204-L205) | `result_sent,snapshot_tag` | 每个标签一位历史状态。标签拼接见 646。 |
| [206–209](../rtl/uddc_channel_split.sv#L206-L209) | `s0_input_available_bits…channels` | 已收字节数换算的位数、192 位包头边缘和有效通道数。 |
| [210–213](../rtl/uddc_channel_split.sv#L210-L213) | `s0_header_sample_*…preceding` | 表查 W、N，再求每通道索引长度及之前通道长度和。 |
| [214–217](../rtl/uddc_channel_split.sv#L214-L217) | `s2_anchor_widths…used_bits` | 锚点位宽、锚点排他前缀、差分区边界及总消耗位数。 |
| [218–219](../rtl/uddc_channel_split.sv#L218-L219) | `s3_edge,s3_sample_widths` | 锚点取数源及掩码位宽，均由 S2 队首决定。 |
| [220–222](../rtl/uddc_channel_split.sv#L220-L222) | `s2_scan_lengths…reverse_base` | 各格式的扫描序列、含零起点的九个边界、反向差分区高界。 |
| [223–226](../rtl/uddc_channel_split.sv#L223-L226) | `s2_forward_start…window_addresses` | 两套起点共享四层扫描值（输入加三层求和），再按格式接回物理窗。 |
| [227](../rtl/uddc_channel_split.sv#L227) | `s4_expanded_pairs` | 每对两个 32 位扩展值。之后由 443、445 截为实际通道宽度。 |
| [228–229](../rtl/uddc_channel_split.sv#L228-L229) | `s1_length_single,s1_narrow_nonzero` | 普通四对的单尾标志与 fmt11 C3 八个 code==1 判定位。 |
| [230](../rtl/uddc_channel_split.sv#L230) | `s4_format_samples` | 16 套组合接线候选，仅选中一个 512 位结果进入 S4。 |

## S0　包头与索引坐标

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [231–236](../rtl/uddc_channel_split.sv#L231-L236) | `s0_*_next` | 233–236 按序复制 unit、包号、final 和原区域，不依据解析成功与否修改身份。 |
| [237–244](../rtl/uddc_channel_split.sv#L237-L244) | `s_cbmd` | 239–241 将 1、2～4、5 映射到 256、512、768 位。242 以 0 表示非法区域。 |
| [245](../rtl/uddc_channel_split.sv#L245) | `s0_input_available_bits` | 低端拼三个零，7 位字节数无损变为 10 位位数。 |
| [246–247](../rtl/uddc_channel_split.sv#L246-L247) | `s0_available_bits_next` | 直接传递已收位数。区域上限独立传递，见 503–506。 |
| [248–253](../rtl/uddc_channel_split.sv#L248-L253) | `s0_header_edge` | 最长索引末端 107，最长锚点末端 179。正向固定取低 192 位。 |
| [254–261](../rtl/uddc_channel_split.sv#L254-L261) | `s0_header_edge` | 反向按 256、512 或 768 位区域取顶端 192 位。非法模式也落默认分支，279 行会报错。 |
| [262](../rtl/uddc_channel_split.sv#L262) | `s0_format_id_next` | 跳过两位保留位，反向取 189:186，正向取 5:2。字段内部位序保持。 |
| [263–271](../rtl/uddc_channel_split.sv#L263-L271) | `s0_header_channels` | 265–268 按一至四通道分类。269 让格式 0、15 的通道数为零。 |
| [272–274](../rtl/uddc_channel_split.sv#L272-L274) | `s0_decor_next` | 取边缘第七位，与 4、5、9、10、11 的白名单相与。其他格式置位也只会屏蔽。 |
| [275–277](../rtl/uddc_channel_split.sv#L275-L277) | `s0_strategy_next` | 反向 C0 来自位 184，正向 C0 来自位 7。高位中未使用的策略由 310 屏蔽。 |
| [278](../rtl/uddc_channel_split.sv#L278) | `s0_header_size_bits` | 保留位、格式、decor 合计 7 位，另加每通道一位策略。 |
| [279](../rtl/uddc_channel_split.sv#L279) | `s0_header_error` | 拒绝区域大小为零的非法 CBMD。 |
| [280](../rtl/uddc_channel_split.sv#L280) | `s0_header_channels` | 通道数为零表示格式 0 或 15。 |
| [281–282](../rtl/uddc_channel_split.sv#L281-L282) | `reserved` | 检查 pkg1 的 [191:190] 或 pkg0 的 [1:0] 是否非零。 |
| [283–287](../rtl/uddc_channel_split.sv#L283-L287) | `FORMAT_*` | 取当前输入格式的 W 和 N，按通道并行展开。 |
| [288–291](../rtl/uddc_channel_split.sv#L288-L291) | `s0_index_preceding` | 从零开始依次生成 0、L0、L0+L1、L0+L1+L2，均不包含自身。 |
| [292–294](../rtl/uddc_channel_split.sv#L292-L294) | `s0_index_end_next` | 头长加 C3 之前的累计长度，再加 C3 自身索引长度。结果是距外缘的距离。 |
| [295](../rtl/uddc_channel_split.sv#L295) | `s0_error_next` | 只传递 s0_header_error。S2 的总长包含包头和所有索引。 |
| [296–304](../rtl/uddc_channel_split.sv#L296-L304) | `index_channel` | 展开四套组合逻辑。299–302 分别保存 W、N、索引宽度和数量，303–304 区分外缘距离与窗口坐标。 |
| [305–306](../rtl/uddc_channel_split.sv#L305-L306) | `sample_width,sample_count` | 取当前通道的 W、N，包括空通道的零值。 |
| [307–308](../rtl/uddc_channel_split.sv#L307-L308) | `index_width` | W=32 用 5 位，16 或 24 用 4 位，其余用 3 位。 |
| [309](../rtl/uddc_channel_split.sv#L309) | `index_count` | pair 策略取 floor(N/2)，global 只读一个码。N=5 时有 4 个差分、2 对。 |
| [310–311](../rtl/uddc_channel_split.sv#L310-L311) | `s0_index_lengths` | 空通道强制为零。其余用数量乘码宽，最长 96 位。 |
| [312](../rtl/uddc_channel_split.sv#L312) | `start_from_edge` | 头长加之前各通道索引长度，单位为位。 |
| [313–317](../rtl/uddc_channel_split.sv#L313-L317) | `index_start` | 313–314 反向用 107 减外缘距离再减自身长度，正向保留距离。315 将低地址交给 S0。 |

## S1　译码、跨级静态布线与组长

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [318–321](../rtl/uddc_channel_split.sv#L318-L321) | `s1_edge_indexes` | 每份快照只解一次位宽。索引源宽 107，使用已寄存区域。 |
| [322–323](../rtl/uddc_channel_split.sv#L322-L323) | `s1_widths,s1_invalid` | 通道号、通道内对号二维索引。每项一个 6 位宽度及一个非法标志。 |
| [324–325](../rtl/uddc_channel_split.sv#L324-L325) | `s1_routed_*` | 为各格式预接物理位宽和单尾标志，运行时选择见 457–458。 |
| [326–327](../rtl/uddc_channel_split.sv#L326-L327) | `s1_error_next` | 所有有效对的非法位做归约或，再并入 S0 的错误。 |
| [328–337](../rtl/uddc_channel_split.sv#L328-L337) | `s1_edge_indexes` | 329 取正向低 107 位。332–334 分别选 [255:149]、[511:405]、[767:661]，均与 313 使用同一局部坐标。 |
| [338–341](../rtl/uddc_channel_split.sv#L338-L341) | `MAX_PAIRS` | C0 最多 32 对、C1 最多 16 对、C2 和 C3 最多 8 对，超出部分静态裁去。 |
| [342–345](../rtl/uddc_channel_split.sv#L342-L345) | `field` | 342–344 给出 W、码宽和全一码。160 位可容纳最宽形式的 32×5 位选择器。 |
| [346–347](../rtl/uddc_channel_split.sv#L346-L347) | `sample_width,index_bits` | 用 S0 队首格式重建码宽，必须与 307–308 相同。 |
| [348](../rtl/uddc_channel_split.sv#L348) | `terminal` | 5 位左移再减一，码宽为 5 时截断后回绕为 31。 |
| [349](../rtl/uddc_channel_split.sv#L349) | `field` | 将该通道索引起点移到 bit 0，高位补零。后续只采纳有效对。 |
| [350–354](../rtl/uddc_channel_split.sv#L350-L354) | `decode_pair` | 外层枚举 32 个位置，静态上限内声明最终码、逐对码及解码后位宽。 |
| [355–356](../rtl/uddc_channel_split.sv#L355-L356) | `pair_code` | 分别按 5、4、3 位定长切片，窄码零扩展。pair_id=0 始终从低端取。 |
| [357](../rtl/uddc_channel_split.sv#L357) | `code` | pair 选独立码，global 对低五位用 terminal 掩码，从而隔离相邻字段。 |
| [358–359](../rtl/uddc_channel_split.sv#L358-L359) | `width` | 零码不占差分位，全一码暂取 W，普通码加一。是否合法另由 365–366 决定。 |
| [360](../rtl/uddc_channel_split.sv#L360) | `s1_widths` | 写入通道内对号，438 再路由到物理窗。 |
| [361–364](../rtl/uddc_channel_split.sv#L361-L364) | `s1_narrow_nonzero` | C3 使用已经选过策略的 code==1，供 fmt11 专用计数。其他非零码不能视为合法。 |
| [365–366](../rtl/uddc_channel_split.sv#L365-L366) | `s1_invalid` | 仅检查真实存在的对。拒绝 w>W 以及全一码且 W≤terminal，后者能拦截 W=2 的码 7。 |
| [367–373](../rtl/uddc_channel_split.sv#L367-L373) | `unused` | 超出该通道静态最大对数时，宽度与非法标志都接零，避免误报。 |
| [374–378](../rtl/uddc_channel_split.sv#L374-L378) | `map_format` | 16 套静态映射同时服务 S1、S2、S4。代码相邻不代表使用同一拍的数据。 |
| [379–380](../rtl/uddc_channel_split.sv#L379-L380) | `COUNTS,WIDTHS` | 按展开常量 fmt_id 查表，避免运行时重新计算布线。 |
| [381–384](../rtl/uddc_channel_split.sv#L381-L384) | `CHANNEL_FIRST` | 381–383 累加前三个通道的对数。384 从低至高排列通道全局起始对号。 |
| [385–390](../rtl/uddc_channel_split.sv#L385-L390) | `BASE,STRIDE` | 386–389 由之前的通道宽度求像素内偏移，390 合计为像素步长。对应 D163–167。 |
| [391–396](../rtl/uddc_channel_split.sv#L391-L396) | `anchor_slot` | 只为有效通道布线，393–394 截取锚点低 W 位写 k=0。这里使用 S3 队首。 |
| [397–399](../rtl/uddc_channel_split.sv#L397-L399) | `invalid_format` | 格式 0 和 15 无锚点或差分布线，整条候选接零。 |
| [400–404](../rtl/uddc_channel_split.sv#L400-L404) | `FIRST,LIMIT,SLOT` | 每组取起止全局对号和物理窗口，LIMIT 不包含在组内。 |
| [405](../rtl/uddc_channel_split.sv#L405) | `C` | 用起点与三个通道分界比较。非空组完全属于这个通道。 |
| [406–407](../rtl/uddc_channel_split.sv#L406-L407) | `W,CHANNEL_END` | 截位用通道原始宽度，通道右边界等于起点加对数。 |
| [408–412](../rtl/uddc_channel_split.sv#L408-L412) | `unused_window` | 静态空组的扫描长度和物理地址都接零。与有效组恰巧全是零码有区别。 |
| [413–417](../rtl/uddc_channel_split.sv#L413-L417) | `lower_bound` | 遍历 g 之前及自身，找起始对号恰为通道起点的组 lo。 |
| [418–420](../rtl/uddc_channel_split.sv#L418-L420) | `upper_bound` | 从 g 往后找最后一个非空、右边界等于通道末端的组 hi，避开重复空边界。 |
| [421–422](../rtl/uddc_channel_split.sv#L421-L422) | `MIRROR,REVERSE_SLOT` | 在同一通道内取 lo+hi−g，再查镜像组的物理窗。镜像两次返回 g。 |
| [423–424](../rtl/uddc_channel_split.sv#L423-L424) | `s2_scan_lengths` | 反向取镜像窗口的实际长度，正向取本窗。该数组下标是扫描序号。 |
| [425–431](../rtl/uddc_channel_split.sv#L425-L431) | `s2_window_addresses` | 425–426 把反向镜像序号或正向原序号的起点送回原 SLOT。427–431 收束静态边界搜索。 |
| [432–435](../rtl/uddc_channel_split.sv#L432-L435) | `PAIR_ID` | 枚举窗内 p。只有 FIRST+p 落在区间内才减通道起点，得到通道内对号。 |
| [436–437](../rtl/uddc_channel_split.sv#L436-L437) | `SAMPLE,SINGLE` | 首成员 k=1+2j，跳过锚点。若 k+1 正好等于 N，则第二成员不存在。 |
| [438](../rtl/uddc_channel_split.sv#L438) | `s1_routed_widths` | 把通道对宽送到物理槽 4×SLOT+p。实际使用的是 S0 的译码结果。 |
| [439–441](../rtl/uddc_channel_split.sv#L439-L441) | `s1_routed_single` | 仅前四对进入常规组长树。额外四对由 472–485 专用处理。 |
| [442–443](../rtl/uddc_channel_split.sv#L442-L443) | `POS` | 按像素步长定位第一个成员，取 S4 扩展结果低 W 位。和 D175 的地址相同。 |
| [444–446](../rtl/uddc_channel_split.sv#L444-L446) | `second_member` | 非单尾才写下一像素同一通道，间隔 STRIDE 位。 |
| [447–452](../rtl/uddc_channel_split.sv#L447-L452) | `inactive` | 有物理容量但没有真实成员时，448 清宽度，450 清常规单尾标志。不能写入像素。 |
| [453–456](../rtl/uddc_channel_split.sv#L453-L456) | `endgenerate` | 依次闭合对、组、格式三重静态展开，运行时只有格式选择。 |
| [457–458](../rtl/uddc_channel_split.sv#L457-L458) | `s1_pair_width_next,s1_length_single` | 两个选择器都用 s0_format_id，保证实际长度和寄存的位宽属于同一快照。 |
| [459–464](../rtl/uddc_channel_split.sv#L459-L464) | `window_length` | 每个物理窗并行计算。四个 7 位贡献量和一个 7 位常规总长。 |
| [465–467](../rtl/uddc_channel_split.sv#L465-L467) | `w` | 按物理槽号读取当前组合宽度，不能用上一快照的 s1_pair_width。 |
| [468–469](../rtl/uddc_channel_split.sv#L468-L469) | `pair_lengths` | 单尾贡献 w，完整对拼低位零得到 2w，7 位可表示 64。 |
| [470–471](../rtl/uddc_channel_split.sv#L470-L471) | `normal_length` | 先两两相加，再组合两半。合法输入的总长不超过本窗容量。 |
| [472–478](../rtl/uddc_channel_split.sv#L472-L478) | `narrow_channel` | 只有窗口 7 生成特殊路径。count 表示前七对中非零对数，first、second、low 是两位部分计数。 |
| [479–480](../rtl/uddc_channel_split.sv#L479-L480) | `first,second` | 分别将 b0～b2 和 b3～b5 三个单比特相加，各得 0～3。 |
| [481](../rtl/uddc_channel_split.sv#L481) | `low` | 两个部分计数的最低位再加 b6，得到个位及其进位。 |
| [482–483](../rtl/uddc_channel_split.sv#L482-L483) | `count` | 低位直接取 low[0]，高两位累加三个权重为 2 的进位，范围 0～7。 |
| [484–485](../rtl/uddc_channel_split.sv#L484-L485) | `s1_window_length_next` | fmt11 选择 4×count+2×b7，最大 30 位。其他格式窗口 7 仍用普通路径。 |
| [486–490](../rtl/uddc_channel_split.sv#L486-L490) | `regular_channel` | 窗口 0～6 始终用普通树。以上结果进入 688。 |

## S2　布局与边界

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [491–495](../rtl/uddc_channel_split.sv#L491-L495) | `s2_anchor_widths` | 锚点总按 W 保存，不能用差分宽度 w。由 S1 格式查表。 |
| [496–499](../rtl/uddc_channel_split.sv#L496-L499) | `s2_anchor_preceding` | 496–499 分别得到 0、W0、W0+W1、W0+W1+W2，单位为位。 |
| [500](../rtl/uddc_channel_split.sv#L500) | `s2_anchors_end` | 索引末端加全部锚点位数，记为 H。8 位能覆盖最大 179。 |
| [501](../rtl/uddc_channel_split.sv#L501) | `s2_used_bits` | H 加全部八组实际长度，包含头部和锚点，排除字节填充。 |
| [502](../rtl/uddc_channel_split.sv#L502) | `s2_window_addr_next` | 选中当前格式的八个物理地址。布线定义在 425–426。 |
| [503–506](../rtl/uddc_channel_split.sv#L503-L506) | `s2_error_next` | 保留前级错误，拒绝零消耗或超出区域的包。已收位数下限按方向选择，pkg0 用包总长，pkg1 用区域容量。 |
| [507](../rtl/uddc_channel_split.sv#L507) | `s2_size_bytes_next` | 加 7 后右移三位等于向上取整，最终错误由 641 清零。 |
| [508–512](../rtl/uddc_channel_split.sv#L508-L512) | `layout_channel` | 按通道分别保留距外缘的起止距离，均为 8 位。 |
| [513–514](../rtl/uddc_channel_split.sv#L513-L514) | `anchor_start_from_edge,anchor_end_from_edge` | 先加本通道之前的锚点宽度，再加自身宽度得到末端。 |
| [515–518](../rtl/uddc_channel_split.sv#L515-L518) | `s2_anchor_start_next` | 无通道给零。反向从 192 减末端，正向直接用起点。该坐标只用于 560。 |
| [519–522](../rtl/uddc_channel_split.sv#L519-L522) | `s2_reverse_base` | 从区域上界 R 减 H，得到反向差分区的开区间高界。 |
| [523](../rtl/uddc_channel_split.sv#L523) | `s2_group_prefix[0]` | 空前缀为零，保证正向第一组从 H 开始。 |
| [524–526](../rtl/uddc_channel_split.sv#L524-L526) | `s2_length_scan[0]` | 从扫描顺序表选出当前格式，将各长度扩为 10 位。 |
| [527–530](../rtl/uddc_channel_split.sv#L527-L530) | `add_prior_group` | 距离 1、2、4 逐层读取上一层自身及前驱。三层都在 S2 内组合完成。 |
| [531–534](../rtl/uddc_channel_split.sv#L531-L534) | `pass_group` | 前驱不存在时直通，不越过第 0 组。 |
| [535](../rtl/uddc_channel_split.sv#L535) | `s2_group_prefix[g+1]` | 此处和包含扫描位置 g，最后一项供 501 求总长。 |
| [536](../rtl/uddc_channel_split.sv#L536) | `s2_forward_start` | 正向使用 H+P[g]，排除当前组。 |
| [537–539](../rtl/uddc_channel_split.sv#L537-L539) | `s2_reverse_start` | 反向用 R−H−P[g+1]，包含当前组。426 再按镜像关系接回物理编号。 |

## S3　锚点、对齐窗口与半偏移

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [540–545](../rtl/uddc_channel_split.sv#L540-L545) | `s3_edge` | 读取 S2 保存的区域。正向锚点窗口从第零位开始。 |
| [546–553](../rtl/uddc_channel_split.sv#L546-L553) | `s3_edge` | 反向依据 S2 区域位数截取最高 192 位。与 255–259 一致，但通常属于不同快照。 |
| [554](../rtl/uddc_channel_split.sv#L554) | `s3_sample_widths` | 用 S2 格式得到每个锚点的 W。 |
| [555–558](../rtl/uddc_channel_split.sv#L555-L558) | `mask` | 全一右移 32−W。空通道移 32 得零，W=32 不移动。 |
| [559–562](../rtl/uddc_channel_split.sv#L559-L562) | `s3_anchors_next` | 错误则全零，否则右移局部地址后保留低 W 位，锚点无需符号扩展。 |
| [563–566](../rtl/uddc_channel_split.sv#L563-L566) | `BITS,WORDS` | 八套窗口独立对齐。64 位窗读三字，其他窗读四字，以覆盖最多 31 位偏移。 |
| [567–570](../rtl/uddc_channel_split.sv#L567-L570) | `candidates,padded_region,address,BASE` | 24 个候选起点、补零数据源、区域绝对地址和目标总线基址。两种地址不可混用。 |
| [571](../rtl/uddc_channel_split.sv#L571) | `padded_region` | 在高端添 WORDS−1 个零字，最后一个候选也有足够切片宽度。 |
| [572–574](../rtl/uddc_channel_split.sv#L572-L574) | `source_word` | 枚举起点字 0～23，固定连接连续 WORDS 个 32 位字。候选区间允许重叠。 |
| [575–576](../rtl/uddc_channel_split.sv#L575-L576) | `s3_window_data_next` | 取本窗绝对地址，高五位选候选，低五位作右移量。低 BITS 位放到 BASE。 |
| [577–581](../rtl/uddc_channel_split.sv#L577-L581) | `PAIRS,LEVELS` | 每对之前的有效对均为完整对，所以只存累计位宽。四对用两层，八对用三层。 |
| [582–584](../rtl/uddc_channel_split.sv#L582-L584) | `width_scan` | 第零层直接取 S2 的物理对宽，6 位。这里和窗口对齐并行。 |
| [585–587](../rtl/uddc_channel_split.sv#L585-L587) | `add_prior_pair` | 距离 1、2、可选 4。每层把前一层中相邻两段的宽度相加。 |
| [588–591](../rtl/uddc_channel_split.sv#L588-L591) | `pass_pair` | 越过组首时直通，得到包含本对的位宽前缀。 |
| [592–597](../rtl/uddc_channel_split.sv#L592-L597) | `s3_half_offset_next` | 对 p≥2 取前一项，排除本对。下标 0～13 给窗 0～6，14～19 给窗 7。594–597 结束静态展开。 |

## S4　差分、交付与去重

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [598–604](../rtl/uddc_channel_split.sv#L598-L604) | `BITS,BASE,PAIRS` | 沿用 S3 的窗口规格和位置，由同一组常量决定并行提取数量。 |
| [605–606](../rtl/uddc_channel_split.sv#L605-L606) | `aligned` | 从 S3 队首取本窗，位 0 正对第一个成员。 |
| [607–610](../rtl/uddc_channel_split.sv#L607-L610) | `extract_pair` | 每对单独保留 6 位编码宽度、7 位局部起点、64 位双成员数据。 |
| [611–613](../rtl/uddc_channel_split.sv#L611-L613) | `width` | mask 与 sign_index 用于两个成员。位宽取同拍 S3 的物理槽，不能直接用 S1。 |
| [614–615](../rtl/uddc_channel_split.sv#L614-L615) | `first_pair` | 第零对从窗口最低位读。 |
| [616–617](../rtl/uddc_channel_split.sv#L616-L617) | `second_pair` | 第二对只需首对宽度乘二，直接拼低位零。 |
| [618–620](../rtl/uddc_channel_split.sv#L618-L620) | `later_pair` | 后续对读寄存的半偏移再乘二。对应写端 593。 |
| [621](../rtl/uddc_channel_split.sv#L621) | `pair_data` | 以局部起点右移，保留最多两个 32 位成员。较窄窗口尾部空位补零。 |
| [622–623](../rtl/uddc_channel_split.sv#L622-L623) | `mask,sign_index` | 构造低 w 位掩码，符号位下标取 w−1 低五位。w=0 下标回绕到 31，由 632 禁止填充。 |
| [624–626](../rtl/uddc_channel_split.sv#L624-L626) | `signed_delta` | 每个成员有独立的低位数据和符号填充位，只有宽度相同。 |
| [627–628](../rtl/uddc_channel_split.sv#L627-L628) | `low_member` | 第一成员位于低 32 位内，额外位稍后由 mask 清掉。 |
| [629–631](../rtl/uddc_channel_split.sv#L629-L631) | `high_member` | 右移 w 后取低 32 位。w=32 时取原高半，单尾结果不会接到 445。 |
| [632–637](../rtl/uddc_channel_split.sv#L632-L637) | `s4_expanded_pairs` | 632 禁止零宽度填充，633 拼接保留位与高位符号。最终截位和布线回看 442–446。 |
| [638–642](../rtl/uddc_channel_split.sv#L638-L642) | `s4_*_next` | 639–642 在错误时分别清格式、decor、尺寸、样本。正常时用 S3 格式选择已排好的总线。 |
| [643–646](../rtl/uddc_channel_split.sv#L643-L646) | `snapshot_tag` | 拼接 unit 和方向，同一 unit 两包各有独立去重位。 |
| [647](../rtl/uddc_channel_split.sv#L647) | `emit_result` | 还未交付且成功或 final 才需要输出。此条件未包含 valid。 |
| [648](../rtl/uddc_channel_split.sv#L648) | `s3_ready` | 不需交付就放行，否则必须有 S4 空位。允许重复快照越过满的输出队列而被丢弃。 |
| [649](../rtl/uddc_channel_split.sv#L649) | `snapshot_consumed` | 只有 S3 队首有效且被接收才改变去重状态。 |
| [650](../rtl/uddc_channel_split.sv#L650) | `s4_valid_next` | 表示有结果待写。S4 满时可持续为高，实际写还要 s4_input_ready。 |
| [651–655](../rtl/uddc_channel_split.sv#L651-L655) | `result_sent[tag]` | 每个可能标签展开独立寄存位，异步复位首先清零。 |
| [656](../rtl/uddc_channel_split.sv#L656) | `snapshot_consumed` | 仅更新已消费快照命中的标签，其他标签保持。 |
| [657](../rtl/uddc_channel_split.sv#L657) | `s3_final_snapshot` | final 清零优先，即使这也是首次成功或一次被抑制的重复。 |
| [658–662](../rtl/uddc_channel_split.sv#L658-L662) | `emit_result` | 非最终成功入队才置位。非最终错误不更新。659–662 结束时序块及标签展开。 |

## 五个两项缓冲的字段顺序

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [663–665](../rtl/uddc_channel_split.sv#L663-L665) | `u_s0_find_index` | S0 保存输入的第一份寄存副本。所有拼接从高位到低位排列。 |
| [666–668](../rtl/uddc_channel_split.sv#L666-L668) | `S0握手` | 666 接共用时钟复位，667 接外部请求，668 接 S1 输入。 |
| [669–673](../rtl/uddc_channel_split.sv#L669-L673) | `S0写` | 670 身份，671 数据与边界，672 索引位置、策略、末端、错误。 |
| [674–679](../rtl/uddc_channel_split.sv#L674-L679) | `S0读` | 675–677 对称解包。S1 使用队首组合译码，不能读取 s0_*_next。 |
| [680–681](../rtl/uddc_channel_split.sv#L680-L681) | `u_s1_index_to_window_length` | S1 对宽和组长共用一次译码。 |
| [682–684](../rtl/uddc_channel_split.sv#L682-L684) | `S1握手` | 682 时钟复位，683 接 S0 队首，684 接 S2 输入。 |
| [685–689](../rtl/uddc_channel_split.sv#L685-L689) | `S1写` | 686–687 继承快照与格式，688 换入物理位宽、索引末端、累计错误和窗口长度。 |
| [690–695](../rtl/uddc_channel_split.sv#L690-L695) | `S1读` | 691–693 原序解包供 S2 计算。阻塞时位宽与原始区域一起保持。 |
| [696–697](../rtl/uddc_channel_split.sv#L696-L697) | `u_s2_cal_window_addr` | S2 寄存布局，后续不再检查已收长度。 |
| [698–700](../rtl/uddc_channel_split.sv#L698-L700) | `S2握手` | 698 时钟复位，699 接 S1 队首，700 接 S3 输入。 |
| [701–705](../rtl/uddc_channel_split.sv#L701-L705) | `S2写` | 702 身份，703 保留区域、区域长度和格式信息，704 附位宽、两套地址、尺寸和错误。 |
| [706–711](../rtl/uddc_channel_split.sv#L706-L711) | `S2读` | 707–709 同序解包，区域与绝对地址供窗口选择，局部地址供锚点。 |
| [712–713](../rtl/uddc_channel_split.sv#L712-L713) | `u_s3_extract_window` | S3 保存对齐结果，原始 768 位区域到此为止。 |
| [714–716](../rtl/uddc_channel_split.sv#L714-L716) | `S3握手` | 714 时钟复位，715 接 S2 队首，716 由 648 的条件控制消费。 |
| [717–720](../rtl/uddc_channel_split.sv#L717-L720) | `S3写` | 718 身份与格式，719 锚点、窗口、对宽、半偏移、尺寸与错误。 |
| [721–725](../rtl/uddc_channel_split.sv#L721-L725) | `S3读` | 722–723 同序解包。去重、拆对和错误屏蔽都看同一队首。 |
| [726–727](../rtl/uddc_channel_split.sv#L726-L727) | `u_s4_extract_delta` | S4 只保存真正要交付的结果。 |
| [728–730](../rtl/uddc_channel_split.sv#L728-L730) | `S4握手` | 728 时钟复位，729 接有条件的新响应，730 连接下游 delta_cal 的输入。 |
| [731–734](../rtl/uddc_channel_split.sv#L731-L734) | `S4写` | 732 保留标签及屏蔽后的格式、decor，733 携带样本、尺寸和原始错误标志。 |
| [735–739](../rtl/uddc_channel_split.sv#L735-L739) | `S4读` | 736–737 解出 a_*。无 final、无独立 anchor 总线。 |
| [740–741](../rtl/uddc_channel_split.sv#L740-L741) | `endmodule` | 解析边界结束。后续从 delta_cal 第 135 行读取同一个样本布局。 |
