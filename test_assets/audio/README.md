# 多音轨播放器测试音频包

这是完全程序化合成的测试素材包，不含第三方录音。每条素材约 45 秒、
44.1kHz、双声道，覆盖 WAV、M4A/AAC、MP3 和 FLAC。生成环境记录在
`manifest.json`；压缩文件的容器字节可重复性依赖 NumPy/FFmpeg 版本和编码器
实现，即使 PCM 等价，也不能推断跨版本 SHA256 相同。

## 安全生成

在项目根目录运行：

```sh
python3 test_assets/generate.py --verify-only
python3 test_assets/generate.py --force
```

默认输出目录由脚本自身位置解析为 `test_assets/audio`，也可使用
`--out /path/to/output` 指定目录。生成器只管理 manifest、README 和明确列出的
六个音频文件；不会递归删除输出目录。若目标文件已经存在，必须显式使用
`--force`；生成会先写入 staging 目录，完整生成、decode 和元数据验证成功后
才替换已知目标文件，替换失败会尽力恢复原文件。`--verify-only` 严格只读，
不会创建 staging、写 manifest 或修改音频。

## 工具版本与验证

- Python：3.13.7
- NumPy：2.3.3
- FFmpeg/ffprobe：见 `manifest.json`
- 必须可用的 FFmpeg encoder：`aac`、`flac`、`libmp3lame`

每个文件都会执行完整 FFmpeg decode-to-null，并验证容器、codec、时长、采样率、
声道、字节大小和 SHA256。缺少依赖或 encoder 时会在任何输出修改前失败，
不会静默降级为 WAV。

## 播放器 fixture 映射

- 1 播放器：`track_01_low_pulse.wav`
- 4 播放器：素材 1–4，各自独立路径
- 8 播放器：素材 1–6，再复用素材 1、2；复用路径不复制二进制文件

具体顺序以 manifest 的 `player_scenarios` 为准。

## 声音特征与用途

1. `track_01_low_pulse.wav`：每 2 秒低频脉冲；轨道存在、暂停/恢复。
2. `track_02_warm_pad.m4a`：持续暖色 pad 与两音 motif；连续播放、音量。
3. `track_03_glass_chimes.mp3`：每 5 秒左到右三连高音；高频、立体声。
4. `track_04_pink_noise.flac`：持续呼吸粉红噪声；背景、音量底噪。
5. `track_05_wood_clicks.wav`：每 3 秒“三下 + 两下”；seek 与节奏感知。
6. `track_06_stereo_beacon.mp3`：左右交替扫频；声道映射和平衡。

45 秒素材只能用于功能兼容性和短集成测试，不能作为 Task 2.5 的四长轨性能
基线，也不能作为 Task 10.3 的一小时性能证据。
