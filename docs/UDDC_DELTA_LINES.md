# uddc_delta_cal 逐行索引

[联合记忆网络](UDDC_SPLIT_DELTA_MAP.md) · [源文件](../rtl/uddc_delta_cal.sv) · [另一个模块](UDDC_SPLIT_LINES.md)

行号基于 `c7c3e12`，点击可定位源代码。每行表格对应一个完整表达式、一组关联声明或一段展开边界。空行与闭合符随相邻语句列出。格式号使用十进制，数组从下标 0 读起。


## 模块与握手

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [1–5](../rtl/uddc_delta_cal.sv#L1-L5) | `UNIT_ID_W` | 参数默认为 4，决定 unit 标签宽度，包号另占一位。 |
| [6–7](../rtl/uddc_delta_cal.sv#L6-L7) | `clk,rst_n` | 上升沿传输，低有效异步复位控制状态。复位期间禁止计入握手。 |
| [8–9](../rtl/uddc_delta_cal.sv#L8-L9) | `s_valid,s_ready` | 两者同高才接收输入。上游在等待时保持全部字段。 |
| [10–11](../rtl/uddc_delta_cal.sv#L10-L11) | `s_unit_id,s_pkg_id` | 前者选择 unit，后者区分两个 64B 包，交付时两者都要保留。 |
| [12–13](../rtl/uddc_delta_cal.sv#L12-L13) | `s_fmt,s_decor` | 格式决定预测与进位边界。decor 仅在最后一级有条件地参与颜色恢复。 |
| [14](../rtl/uddc_delta_cal.sv#L14) | `s_samples` | 直接接解析器 737 行的 m_samples。每通道第零项已经是锚点。 |
| [15–16](../rtl/uddc_delta_cal.sv#L15-L16) | `s_size_bytes,s_error` | 压缩包尺寸随包透传，输入错误使第一级格式清零。 |
| [17–18](../rtl/uddc_delta_cal.sv#L17-L18) | `m_valid,m_ready` | 与独立 REG OUT 握手。最后一级停顿时像素与元数据一起保持。 |
| [19–21](../rtl/uddc_delta_cal.sv#L19-L21) | `m_unit_id,m_pkg_id,m_fmt` | 输出身份与格式，后端需要区分两包并检查一致性。 |
| [22](../rtl/uddc_delta_cal.sv#L22) | `m_pixels` | 最终像素序。颜色已经恢复，没有单独的 m_decor 输出。 |
| [23–25](../rtl/uddc_delta_cal.sv#L23-L25) | `m_size_bytes,m_error` | 透传尺寸与错误，模块不推导新的包合法性。 |

## 格式与几何

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [26–27](../rtl/uddc_delta_cal.sv#L26-L27) | `CHANNELS` | 控制 172 的通道展开。需匹配解析器 265–269。 |
| [28](../rtl/uddc_delta_cal.sv#L28) | `CHANNELS[0]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [29](../rtl/uddc_delta_cal.sv#L29) | `CHANNELS[1]` | 展开 1 个通道，c 从 0 到 0。 |
| [30](../rtl/uddc_delta_cal.sv#L30) | `CHANNELS[2]` | 展开 1 个通道，c 从 0 到 0。 |
| [31](../rtl/uddc_delta_cal.sv#L31) | `CHANNELS[3]` | 展开 1 个通道，c 从 0 到 0。 |
| [32](../rtl/uddc_delta_cal.sv#L32) | `CHANNELS[4]` | 展开 4 个通道，c 从 0 到 3。 |
| [33](../rtl/uddc_delta_cal.sv#L33) | `CHANNELS[5]` | 展开 4 个通道，c 从 0 到 3。 |
| [34](../rtl/uddc_delta_cal.sv#L34) | `CHANNELS[6]` | 展开 2 个通道，c 从 0 到 1。 |
| [35](../rtl/uddc_delta_cal.sv#L35) | `CHANNELS[7]` | 展开 2 个通道，c 从 0 到 1。 |
| [36](../rtl/uddc_delta_cal.sv#L36) | `CHANNELS[8]` | 展开 2 个通道，c 从 0 到 1。 |
| [37](../rtl/uddc_delta_cal.sv#L37) | `CHANNELS[9]` | 展开 3 个通道，c 从 0 到 2。 |
| [38](../rtl/uddc_delta_cal.sv#L38) | `CHANNELS[10]` | 展开 4 个通道，c 从 0 到 3。 |
| [39](../rtl/uddc_delta_cal.sv#L39) | `CHANNELS[11]` | 展开 4 个通道，c 从 0 到 3。 |
| [40](../rtl/uddc_delta_cal.sv#L40) | `CHANNELS[12]` | 展开 2 个通道，c 从 0 到 1。 |
| [41](../rtl/uddc_delta_cal.sv#L41) | `CHANNELS[13]` | 展开 3 个通道，c 从 0 到 2。 |
| [42](../rtl/uddc_delta_cal.sv#L42) | `CHANNELS[14]` | 展开 3 个通道，c 从 0 到 2。 |
| [43](../rtl/uddc_delta_cal.sv#L43) | `CHANNELS[15]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [44–45](../rtl/uddc_delta_cal.sv#L44-L45) | `SAMPLE_WIDTH` | 与解析器 27–43 对齐。决定预测源和目标切片，也决定哪些进位必须被切断。 |
| [46](../rtl/uddc_delta_cal.sv#L46) | `SAMPLE_WIDTH[0]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [47](../rtl/uddc_delta_cal.sv#L47) | `SAMPLE_WIDTH[1]` | C0 起各占 8 位，像素步长 8 位。 |
| [48](../rtl/uddc_delta_cal.sv#L48) | `SAMPLE_WIDTH[2]` | C0 起各占 16 位，像素步长 16 位。 |
| [49](../rtl/uddc_delta_cal.sv#L49) | `SAMPLE_WIDTH[3]` | C0 起各占 32 位，像素步长 32 位。 |
| [50](../rtl/uddc_delta_cal.sv#L50) | `SAMPLE_WIDTH[4]` | C0 起各占 16, 16, 16, 16 位，像素步长 64 位。 |
| [51](../rtl/uddc_delta_cal.sv#L51) | `SAMPLE_WIDTH[5]` | C0 起各占 32, 32, 32, 32 位，像素步长 128 位。 |
| [52](../rtl/uddc_delta_cal.sv#L52) | `SAMPLE_WIDTH[6]` | C0 起各占 8, 8 位，像素步长 16 位。 |
| [53](../rtl/uddc_delta_cal.sv#L53) | `SAMPLE_WIDTH[7]` | C0 起各占 16, 16 位，像素步长 32 位。 |
| [54](../rtl/uddc_delta_cal.sv#L54) | `SAMPLE_WIDTH[8]` | C0 起各占 24, 8 位，像素步长 32 位。 |
| [55](../rtl/uddc_delta_cal.sv#L55) | `SAMPLE_WIDTH[9]` | C0 起各占 11, 11, 10 位，像素步长 32 位。 |
| [56](../rtl/uddc_delta_cal.sv#L56) | `SAMPLE_WIDTH[10]` | C0 起各占 8, 8, 8, 8 位，像素步长 32 位。 |
| [57](../rtl/uddc_delta_cal.sv#L57) | `SAMPLE_WIDTH[11]` | C0 起各占 10, 10, 10, 2 位，像素步长 32 位。 |
| [58](../rtl/uddc_delta_cal.sv#L58) | `SAMPLE_WIDTH[12]` | C0 起各占 32, 32 位，像素步长 64 位。 |
| [59](../rtl/uddc_delta_cal.sv#L59) | `SAMPLE_WIDTH[13]` | C0 起各占 32, 8, 24 位，像素步长 64 位。 |
| [60](../rtl/uddc_delta_cal.sv#L60) | `SAMPLE_WIDTH[14]` | C0 起各占 32, 32, 32 位，像素步长 96 位。 |
| [61](../rtl/uddc_delta_cal.sv#L61) | `SAMPLE_WIDTH[15]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [62–63](../rtl/uddc_delta_cal.sv#L62-L63) | `SAMPLES` | 与解析器 45–61 对齐。每个通道单独限定 k 的上界。 |
| [64](../rtl/uddc_delta_cal.sv#L64) | `SAMPLES[0]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [65](../rtl/uddc_delta_cal.sv#L65) | `SAMPLES[1]` | C0 起各有 64 个样本，分别需要 32 对。 |
| [66](../rtl/uddc_delta_cal.sv#L66) | `SAMPLES[2]` | C0 起各有 32 个样本，分别需要 16 对。 |
| [67](../rtl/uddc_delta_cal.sv#L67) | `SAMPLES[3]` | C0 起各有 16 个样本，分别需要 8 对。 |
| [68](../rtl/uddc_delta_cal.sv#L68) | `SAMPLES[4]` | C0 起各有 8, 8, 8, 8 个样本，分别需要 4, 4, 4, 4 对。 |
| [69](../rtl/uddc_delta_cal.sv#L69) | `SAMPLES[5]` | C0 起各有 4, 4, 4, 4 个样本，分别需要 2, 2, 2, 2 对。 |
| [70](../rtl/uddc_delta_cal.sv#L70) | `SAMPLES[6]` | C0 起各有 32, 32 个样本，分别需要 16, 16 对。 |
| [71](../rtl/uddc_delta_cal.sv#L71) | `SAMPLES[7]` | C0 起各有 16, 16 个样本，分别需要 8, 8 对。 |
| [72](../rtl/uddc_delta_cal.sv#L72) | `SAMPLES[8]` | C0 起各有 16, 16 个样本，分别需要 8, 8 对。 |
| [73](../rtl/uddc_delta_cal.sv#L73) | `SAMPLES[9]` | C0 起各有 16, 16, 16 个样本，分别需要 8, 8, 8 对。 |
| [74](../rtl/uddc_delta_cal.sv#L74) | `SAMPLES[10]` | C0 起各有 16, 16, 16, 16 个样本，分别需要 8, 8, 8, 8 对。 |
| [75](../rtl/uddc_delta_cal.sv#L75) | `SAMPLES[11]` | C0 起各有 16, 16, 16, 16 个样本，分别需要 8, 8, 8, 8 对。 |
| [76](../rtl/uddc_delta_cal.sv#L76) | `SAMPLES[12]` | C0 起各有 8, 8 个样本，分别需要 4, 4 对。 |
| [77](../rtl/uddc_delta_cal.sv#L77) | `SAMPLES[13]` | C0 起各有 8, 8, 8 个样本，分别需要 4, 4, 4 对。 |
| [78](../rtl/uddc_delta_cal.sv#L78) | `SAMPLES[14]` | C0 起各有 6, 5, 5 个样本，分别需要 3, 2, 2 对。 |
| [79](../rtl/uddc_delta_cal.sv#L79) | `SAMPLES[15]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [80–81](../rtl/uddc_delta_cal.sv#L80-L81) | `ROW_WIDTH` | 行宽 r 必须是二次幂。最长路径按 max(k%r+floor(k/r)) 计算，决定末级能否复用。 |
| [82](../rtl/uddc_delta_cal.sv#L82) | `ROW_WIDTH[0]` | 保留格式。无有效样本，禁止据此恢复像素。 |
| [83](../rtl/uddc_delta_cal.sv#L83) | `ROW_WIDTH[1]` | 行宽 8，最长路径 14 条边。S8 仍有预测加法。 |
| [84](../rtl/uddc_delta_cal.sv#L84) | `ROW_WIDTH[2]` | 行宽 8，最长路径 10 条边。S8 仍有预测加法。 |
| [85](../rtl/uddc_delta_cal.sv#L85) | `ROW_WIDTH[3]` | 行宽 4，最长路径 6 条边。S8 只透传。 |
| [86](../rtl/uddc_delta_cal.sv#L86) | `ROW_WIDTH[4]` | 行宽 4，最长路径 4 条边。S8 可按 decor 恢复颜色。 |
| [87](../rtl/uddc_delta_cal.sv#L87) | `ROW_WIDTH[5]` | 行宽 2，最长路径 2 条边。S8 可按 decor 恢复颜色。 |
| [88](../rtl/uddc_delta_cal.sv#L88) | `ROW_WIDTH[6]` | 行宽 8，最长路径 10 条边。S8 仍有预测加法。 |
| [89](../rtl/uddc_delta_cal.sv#L89) | `ROW_WIDTH[7]` | 行宽 4，最长路径 6 条边。S8 只透传。 |
| [90](../rtl/uddc_delta_cal.sv#L90) | `ROW_WIDTH[8]` | 行宽 4，最长路径 6 条边。S8 只透传。 |
| [91](../rtl/uddc_delta_cal.sv#L91) | `ROW_WIDTH[9]` | 行宽 4，最长路径 6 条边。S8 可按 decor 恢复颜色。 |
| [92](../rtl/uddc_delta_cal.sv#L92) | `ROW_WIDTH[10]` | 行宽 4，最长路径 6 条边。S8 可按 decor 恢复颜色。 |
| [93](../rtl/uddc_delta_cal.sv#L93) | `ROW_WIDTH[11]` | 行宽 4，最长路径 6 条边。S8 可按 decor 恢复颜色。 |
| [94](../rtl/uddc_delta_cal.sv#L94) | `ROW_WIDTH[12]` | 行宽 4，最长路径 4 条边。S8 只透传。 |
| [95](../rtl/uddc_delta_cal.sv#L95) | `ROW_WIDTH[13]` | 行宽 4，最长路径 4 条边。S8 只透传。 |
| [96](../rtl/uddc_delta_cal.sv#L96) | `ROW_WIDTH[14]` | 行宽 1，最长路径 5 条边。S8 只透传。 |
| [97](../rtl/uddc_delta_cal.sv#L97) | `ROW_WIDTH[15]` | 保留格式。无有效样本，禁止据此恢复像素。 |

## 四级流水与操作数 A

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [98–100](../rtl/uddc_delta_cal.sv#L98-L100) | `PIPELINE_STAGES,LAST_STAGE` | 四个寄存边界，局部编号 0～3 对应整机 S5～S8。修改级数还会改变最后一级的颜色条件。 |
| [101–104](../rtl/uddc_delta_cal.sv#L101-L104) | `stage_sums…stage_package_id` | 101 的 512 位部分和与 102–104 的格式、unit 和包号逐级配套。 |
| [105–107](../rtl/uddc_delta_cal.sv#L105-L107) | `stage_decor…stage_size_bytes` | 105 保留颜色开关至 S8 计算，106 保留错误，107 透传单包尺寸。 |
| [108–109](../rtl/uddc_delta_cal.sv#L108-L109) | `stage_valid,stage_ready` | 每级独立输出有效和输入就绪，两者分属不同端口。 |
| [110–111](../rtl/uddc_delta_cal.sv#L110-L111) | `s_ready` | 只看第零级输入是否有空间，输出堵塞不会组合传回。 |
| [112–114](../rtl/uddc_delta_cal.sv#L112-L114) | `m_valid,m_unit_id,m_pkg_id` | 112 由末级队首决定有效，113–114 同时输出身份。 |
| [115–118](../rtl/uddc_delta_cal.sv#L115-L118) | `m_fmt,m_size_bytes,m_error,m_pixels` | 115–117 取末级元数据，118 直接输出末级和。没有额外锚点加法。 |
| [119–123](../rtl/uddc_delta_cal.sv#L119-L123) | `prefix_stage` | 四套计算与缓冲静态展开。第一个寄存器已保存距离 1 的结果。 |
| [124–127](../rtl/uddc_delta_cal.sv#L124-L127) | `next_sums…next_package_id` | 124 是待写入的计算值，125–127 是与当前输入对应的格式和标签。 |
| [128–132](../rtl/uddc_delta_cal.sv#L128-L132) | `next_decor…input_sums` | 128–130 颜色、错误和尺寸，131–132 是输入端有效与本级操作数 A。 |
| [133–135](../rtl/uddc_delta_cal.sv#L133-L135) | `first_stage` | 134 接解析结果有效，135 读整条 samples，直接送加法器 A 端。 |
| [136](../rtl/uddc_delta_cal.sv#L136) | `next_format_id` | s_error 强制格式为零，保证后续选择保留格式分支。 |
| [137–141](../rtl/uddc_delta_cal.sv#L137-L141) | `next_unit_id…next_size_bytes` | 137–141 按序透传 unit、包号、decor、error、尺寸。这里不会额外把尺寸置零。 |
| [142–144](../rtl/uddc_delta_cal.sv#L142-L144) | `following_stage` | 后三级从前一级的 valid 和部分和取数。所有路径只读上一层结果。 |
| [145–151](../rtl/uddc_delta_cal.sv#L145-L151) | `next_format_id…next_size_bytes` | 145–150 同步读取前一级格式、unit、包号、decor、错误和尺寸。不能使用当前外部输入。 |
| [152](../rtl/uddc_delta_cal.sv#L152) | `DISTANCE` | 1 左移局部级号，四级分别跨过 1、2、4、8 条预测边。 |
| [153–155](../rtl/uddc_delta_cal.sv#L153-L155) | `operand_by_format,operand_b,packed_sum` | 153 是 16 套候选布线，154 是被选中的 B，155 汇集 16 个字的和。 |
| [156](../rtl/uddc_delta_cal.sv#L156) | `operand_b` | 只按当前输入格式选择 B，操作数 A 无需按格式选择。 |
| [157](../rtl/uddc_delta_cal.sv#L157) | `next_sums` | 错误或保留格式 0、15 时清数据，否则写入分段和。保留格式不会自行置 error。 |

## 预测祖先与颜色恢复

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [158–162](../rtl/uddc_delta_cal.sv#L158-L162) | `prediction_format` | 对每个格式静态构造 B。W 取本格式的通道位宽。根在 A 中，不能在越过根时再次读取。 |
| [163–167](../rtl/uddc_delta_cal.sv#L163-L167) | `BASE,STRIDE` | 163–166 累加前序通道宽度得到像素内基址，167 得到步长。与解析器 386–390 同构。 |
| [168](../rtl/uddc_delta_cal.sv#L168) | `COLOR` | 枚举可恢复颜色的格式。必须和解析器 272–274 的白名单一致。 |
| [169–171](../rtl/uddc_delta_cal.sv#L169-L171) | `reserved_format` | 无通道时整条 B 接零。157 还要屏蔽 A。 |
| [172–175](../rtl/uddc_delta_cal.sv#L172-L175) | `POS` | 172 展开有效通道，173 定切片宽度，174 枚举各自的 k，175 计算目标位地址。 |
| [176–178](../rtl/uddc_delta_cal.sv#L176-L178) | `COLUMN` | 取 k 的低 log₂(r) 位得列号。fmt14 的 r=1，列号恒为零。 |
| [179–180](../rtl/uddc_delta_cal.sv#L179-L180) | `DEPTH` | d 不超过列号时只左移 d。否则先左移到行首，再向上走 d−列号 行，每行跨 r 个样本。 |
| [181](../rtl/uddc_delta_cal.sv#L181) | `add_parent` | k≥DEPTH 才存在目标祖先。等号恰好命中根，小于时不能把地址钳到零。 |
| [182–183](../rtl/uddc_delta_cal.sv#L182-L183) | `SRC` | 182 以 k−DEPTH 代入同一通道布局，183 从上级 A 复制相同位宽给 B。这个分支优先于颜色。 |
| [184](../rtl/uddc_delta_cal.sv#L184) | `restore_color` | 仅当无目标祖先、位于最后一级、格式支持颜色且通道为 C0 或 C2 时进入。 |
| [185–188](../rtl/uddc_delta_cal.sv#L185-L188) | `GREEN` | 187 指向同像素 C1 的基址，188 仅对 fmt9 C2 加一位，取绿色 [10:1] 而非 [9:0]。 |
| [189–190](../rtl/uddc_delta_cal.sv#L189-L190) | `next_decor` | 使能时把绿色切片接入 B，否则 B=0。根样本也参与颜色恢复。 |
| [191–196](../rtl/uddc_delta_cal.sv#L191-L196) | `bypass` | 191–192 其余无祖先的字段加零。193–196 闭合选择、样本、通道和格式展开。 |

## 每级十六个分段加法器

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [197–201](../rtl/uddc_delta_cal.sv#L197-L201) | `word_add` | 16 个 32 位字并行。START=32×字序号，最大 480。掩码位 0～7 控制进入 8、10、11、16、20、22、24、30 位的进位。 |
| [202–204](../rtl/uddc_delta_cal.sv#L202-L204) | `carry_enable` | 每字各有组合选择器，由本级格式驱动。1 放行，0 截断。 |
| [205](../rtl/uddc_delta_cal.sv#L205) | `B6` | 格式 1、6、10 在 8、16、24 截断，四个字节分别回绕。 |
| [206](../rtl/uddc_delta_cal.sv#L206) | `F7` | 格式 2、4、7 仅在 16 截断，两个半字独立。 |
| [207](../rtl/uddc_delta_cal.sv#L207) | `BF` | 格式 8 在 24 截断，低 24 位和高 8 位分开。 |
| [208](../rtl/uddc_delta_cal.sv#L208) | `DB` | 格式 9 在 11、22 截断，形成 11+11+10。 |
| [209](../rtl/uddc_delta_cal.sv#L209) | `6D` | 格式 11 在 10、20、30 截断，保护最高两位通道。 |
| [210](../rtl/uddc_delta_cal.sv#L210) | `FF/FE` | 格式 13 偶数字是 C0 的 32 位，奇数字在 8 截断，分成 C1 的 8 位与 C2 的 24 位。 |
| [211–213](../rtl/uddc_delta_cal.sv#L211-L213) | `FF` | 默认贯通字内进位，适用格式 3、5、12、14。保留格式在 157 清零。 |
| [214–215](../rtl/uddc_delta_cal.sv#L214-L215) | `u_add` | 每个字实例化一个 uddc_simd_add32，A 直接来自本级输入的同位置 32 位。 |
| [216](../rtl/uddc_delta_cal.sv#L216) | `b` | B 为同字的预测源、颜色源或零，可在 183、190、192 追查。 |
| [217](../rtl/uddc_delta_cal.sv#L217) | `carry_enable` | 连接本字掩码。加法器用额外保护位实现进位门控。 |
| [218–220](../rtl/uddc_delta_cal.sv#L218-L220) | `sum` | 字结果直接拼回 packed_sum，不保留跨字进位。220 闭合字循环。 |

## 反压和事务边界

| 源码行 | 信号或操作 | 作用与依赖 |
|---|---|---|
| [221–223](../rtl/uddc_delta_cal.sv#L221-L223) | `output_ready` | 末级用下游 REG OUT 的输入 ready 作为本级出队许可。 |
| [224–226](../rtl/uddc_delta_cal.sv#L224-L226) | `following_ready` | 前三级各看下一级缓冲的输入 ready，不能直接使用 m_ready。 |
| [227–229](../rtl/uddc_delta_cal.sv#L227-L229) | `u_slice` | 每级一个两项缓冲，载荷 U+526 位。NORST=1 只复位控制状态，229 接时钟和复位。 |
| [230](../rtl/uddc_delta_cal.sv#L230) | `valid_i,ready_o` | 上游提供有效，当前缓冲返回可写。对第零级返回 111。 |
| [231](../rtl/uddc_delta_cal.sv#L231) | `ready_i,valid_o` | 下游允许读取，当前缓冲返回有效。末级 valid 接 112。 |
| [232](../rtl/uddc_delta_cal.sv#L232) | `payload_i` | 依次写入部分和、格式、unit、包号、decor、错误和尺寸。与解析器 S4 等宽但拼接顺序不同。 |
| [233–234](../rtl/uddc_delta_cal.sv#L233-L234) | `payload_o` | 233 同序拆出本级队首。有效时向下一计算级或输出接口提供完整事务。 |
| [235–238](../rtl/uddc_delta_cal.sv#L235-L238) | `endmodule` | 236–238 结束四级展开和模块。下一边界是 uddc_reconstruct_pixel 的独立 REG OUT。 |
