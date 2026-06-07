# MouseGesture - 鼠标手势管理

一款 macOS 鼠标手势管理工具，用于定义和管理鼠标手势及对应操作。

## 功能特性

- **手势定义**: 自定义手势名称、方向模式和对应动作
- **三种动作类型**: 打开 URL、运行命令、键盘快捷键
- **手势可视化**: 测试区域可拖动鼠标查看手势轨迹
- **配置持久化**: 手势配置保存为 JSON 文件
- **导入/导出**: 支持将手势配置导出为 JSON 文件，或从文件导入

## 技术实现

- 手势配置使用 JSON 格式持久化存储 (~/.mouse_gesture_config.json)
- 方向模式: U=上, D=下, L=左, R=右 (例如 DR = 下+右)
- 手势轨迹可视化使用 CustomPaint 绘制
- 注意: 实际鼠标钩子需要 macOS 辅助功能 API，本应用仅提供 UI 和配置管理

## 系统要求

- macOS 12.0+

## 安装使用

```bash
flutter pub get
flutter build macos --release
```

## 主题颜色

主色调: #795548 (Material Brown)
