# 8×8 有符号 INT16 脉动阵列矩阵乘加

**Vivado 2024.1 · Verilog-2001 · Artix-7 xc7a100tcsg324-1**

本项目计算 `D = A × B + C`。A 和 B 是有符号 16 位矩阵，C 为有符号 32 位，累加器和 D 为有符号 40 位。64 个 PE 在 22 个计算周期内完成 512 次乘加。输入写入、启动和结果读出另计。

[设计与实验报告](docs/report.md) · [仿真日志](reports/xsim.log) · [资源对照表](reports/comparison.csv) · [布线后时序](reports/timing_routed.rpt)

## 在 Vivado 中打开

**在本机当前中文目录，双击 [open_vivado.cmd](open_vivado.cmd)。** Vivado 2024.1 在这里直接从中文路径启动综合曾出现 Tcl 崩溃。启动器用 `subst` 临时把本工程目录映射到一个空闲盘符，优先使用 V 盘，退出 Vivado 时解除映射。保持启动器窗口打开到 Vivado 正常退出。现有源码和 Vivado 工程仍在同一文件夹内。

**移动到其他电脑时**，将压缩包完整解压到短英文路径，如 `D:\fpga\sa8`，从 Vivado 的 File → Project → Open 打开 [vivado/sa8.xpr](vivado/sa8.xpr)。所有输入文件均按工程相对路径引用，不可只移动 XPR。压缩包使用干净的工程文件，未携带仿真缓存和旧运行目录，实测报告保存在 reports。

1. 检查 Design Sources 顶层为 `matmul_top`，Simulation Sources 顶层为 `tb_matmul`。
2. 选择 **Run Simulation → Run Behavioral Simulation**。工程配置运行至结束，若手动停止可用 Run All。控制台搜 `TEST_PASS`，主配置应显示 `checked=64768 latency=22`。
3. 关闭仿真，选择 **Run Synthesis**，完成后可用 Open Synthesized Design 查看原理图与资源。
4. 选择 **Run Implementation** 查看布线后时序。本次未指定开发板，约束只有时钟和接口延迟，未配置封装引脚、I/O 电平与配置电压，不要直接生成上板比特流。

如果已经打开本地完成布线的版本，可直接使用 Open Synthesized Design 或 Open Implemented Design。重新运行时先关闭同目录的其他 Vivado 会话。

## 命令行复现

在本目录打开 PowerShell，按需要运行。默认检测本机 E 盘安装目录、常见 C/D 盘安装目录以及 PATH。若路径不同，先设置 `$env:VIVADO_BAT` 为对应 2024.1 版 vivado.bat 的完整路径。

| 命令 | 用途 |
|---|---|
| `.\run.cmd open` | 打开工程，缺少 XPR 时自动创建 |
| `.\run.cmd create` | 根据 RTL、XDC、仿真文件重新生成 XPR |
| `.\run.cmd sim` | 使用工程的 sim_1 运行 XSim，检查通过标记，导出仿真日志和逐拍跟踪 |
| `.\run.cmd synth` | 重新建工程并执行综合，导出资源、时序及 DRC |
| `.\run.cmd impl` | 基于已有综合结果执行到 route_design，检查建立与保持时间 |
| `.\run.cmd build` | 重新建工程、综合并布线，不生成 bitstream |
| `.\run.cmd verify` | Python 生成独立参考数据，XSim 运行五组参数回归 |
| `.\run.cmd sweep` | 其余四组参数独立执行综合，主工程默认参数不变 |
| `python python/summary.py` | 对照仿真、时序、布线状态及综合报告，生成 comparison.csv |

`create`、`synth` 和 `build` 会重建 vivado 子目录中的工程设置。手工添加的文件或约束应同步写入 [scripts/create.tcl](scripts/create.tcl)。推荐完整复现顺序为 build → sim → verify → sweep → summary。先备份要保留的旧输出。

默认仿真已随包提供 [vectors.mem](sim/vectors.mem)，无须安装 Python 即可运行。重新生成可执行 `python python/golden.py`，只需 Python 3 标准库。verify 默认查找本机 E 盘 Anaconda 或 PATH 中的 python，可用 `$env:PYTHON_EXE` 指定解释器。若改用其他器件，可以在执行 build 前将 `$env:SA_PART` 设成已安装的完整器件型号，并重新核实资源与时序。

## 主机接口

时序均以时钟上升沿为准。各矩阵按行优先寻址，地址为 `8 × 行号 + 列号`，行列编号从 0 开始。

| 端口 | 方向、位宽 | 用法 |
|---|---|---|
| clk / rst | 输入，各 1 位 | 单时钟，同步高有效复位。复位终止运算，清控制和累加器，保留矩阵存储 |
| wr_en / wr_sel | 输入，1 / 2 位 | 空闲且 start 为 0 时写入。选择 0、1、2 分别写 A、B、C，3 忽略 |
| wr_addr / wr_data | 输入，8 / 32 位 | 地址 0 至 63，越界忽略。A、B 取低 16 位补码，C 使用全部 32 位 |
| start | 输入，1 位 | 空闲时发一个周期脉冲。该沿并行加载 C、预取首组 A/B，优先于写入 |
| busy / done | 输出，各 1 位 | 忙时忽略写入和再次启动。最后一次 MAC 后 busy 变低，done 拉高一拍 |
| rd_addr / rd_data | 输入 8 位，输出 40 位 | done 后空闲时提供读地址，下一上升沿后获得有符号结果。越界读零 |

上电后要完整写入 A、B、C 共 192 个元素，首次计算前不可依赖未初始化存储。连续复用相同矩阵时可以省去写入。结果保留在各 PE 内部，必须在下一次 start 前读完。done 拉高的那个沿完成最后一次累加，读口在紧随其后的空闲沿开始更新。

## 目录

```text
rtl/          mac_pe.v、systolic_array.v、matrix_feeder.v、matmul_top.v
sim/          tb_matmul.v、vectors.mem
constraints/  clock.xdc
scripts/      Vivado 工程创建、仿真、综合、布局布线、参数对照脚本
python/       golden.py、regress.py、summary.py
vivado/       sa8.xpr 与本地运行产物
reports/      原始结果、资源比较、周期跟踪
docs/         设计与实验报告
```

仿真中出现大数组 vectors 超过波形显示位数的提示，只影响把整张测试向量表加入波形窗口。建议观察 `clk`、`start`、`busy`、`done`、`mac_enable`、`dut.step`、`dut.a_valid`、`dut.b_valid` 和 `rd_data`。
