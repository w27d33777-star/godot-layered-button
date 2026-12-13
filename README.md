# Godot Layered Button

**0.1.0-rc.1** · [中文](#中文) · [English](#english) · [Integration example / 接入代码](#example)

[MIT 许可证 / MIT License](LICENSE) · Copyright (c) 2026 w27d33777

## 中文

每个按钮只有一个原生 `BaseButton`。底形、厚度、边缘、图标、文字、焦点环和外伸星芒是七个可独立调整的图层。按压时只有视觉层移动，点击范围始终由按钮的矩形决定。

### 运行示例

1. 解压整个包。在 Godot 项目管理器选择「导入」，打开 `godot-layered-button/project.godot`。实测环境为 Windows 11 x64、Godot **4.5.stable.official.876b29033** 标准版和兼容渲染器。
2. 等待三个 SVG 导入完成，按 **F5**。默认场景为 `demo/main.tscn`。无需安装插件、字体或设置自动加载。
3. 左侧 Lagoon、右侧 Solar，每列有 190 × 60 和 322 × 80 两种尺寸。点击按钮后观察下方的激活计数。按住时计数不变，在按钮内松开增加一次。拖出松开、点击矩形外的星芒或禁用后点击，计数均不变。

| 按键 | 用途 |
|---|---|
| Tab | 切换焦点，紫色轮廓指示当前按钮 |
| Enter 或空格 | 激活焦点按钮 |
| S | 交换两列皮肤，沿用现有实例与信号连接 |
| L | 切换长短文案，超长单行文字显示省略号 |
| D | 全部禁用或恢复 |

### 放入干净工程

复制 `addons/layered_button/` 和 `demo/skins/` 到目标项目的相同位置。新建以 `Control` 为根的场景，挂上[下方脚本](#example)，保存并运行该场景。已有同名全局类 `LayeredButton` 的工程需先处理命名冲突。

- 在加入场景树前设置 `definition_path` 和 `semantic_text`。加入已就绪的父节点后可调用 `load_definition()`、`apply_definition()` 和 `set_component_text()`。
- 业务只连接一次 `pressed`。`button_down`、`button_up` 和 `tap_sound_requested` 用于反馈。换皮无需重连。换皮会重建视觉子节点，持有图层引用时应重新查找。
- 复制 `demo/skins/lagoon.json` 试改下表字段。`hit_size` 是最小尺寸，示例中实际点击矩形取决于 `size`。父节点若裁剪内容，外伸装饰可能被裁掉。
- 只使用项目内受信任的皮肤和贴图。移动贴图后同步修改 JSON 中的 `res://` 路径。仅四个脚本构成运行组件，可自备符合示例格式的字典或皮肤。JSON 读取使用 `FileAccess`，本包未验收导出产物。

## English

Each instance owns one native `BaseButton`. Its seven layers draw depth, face, rim, icon, caption, focus ring and a spark. Press feedback transforms the visuals while the rectangular input target stays in place.

### Run the demo

1. Extract the complete archive. In Godot Project Manager, import `godot-layered-button/project.godot`. Tested on Windows 11 x64 with standard Godot **4.5.stable.official.876b29033**, Compatibility renderer.
2. Wait for the three SVG imports, then press **F5** to run `demo/main.tscn`. No plugin, autoload or font installation is required.
3. Try Lagoon and Solar at 190 × 60 and 322 × 80. The counter advances once on release inside the target. Holding, releasing outside, clicking the overflow spark or clicking a disabled button leaves the count unchanged.

| Key | Action |
|---|---|
| Tab | Move focus and show a purple ring |
| Enter or Space | Activate the focused button |
| S | Swap skins in place while retaining signal connections |
| L | Toggle long captions with single-line ellipsis |
| D | Disable or enable all four buttons |

### Use in a clean project

Copy `addons/layered_button/` and `demo/skins/` to the same paths in your project. Create a scene with a `Control` root, attach the [example script](#example), save and run the scene. Resolve any existing global class named `LayeredButton` first.

- Assign `definition_path` and `semantic_text` before adding the node. Once ready, use `load_definition()`, `apply_definition()` or `set_component_text()`.
- Connect your business action to `pressed` once. Reserve `button_down`, `button_up` and `tap_sound_requested` for feedback. A skin swap rebuilds the visual children. Fetch fresh layer references afterwards.
- Duplicate `demo/skins/lagoon.json` to experiment. `hit_size` sets the minimum size. The root's `size` defines the rectangular hit area. Clipping on ancestors may hide overflow.
- Use trusted, project-local skins and textures. Update `res://` references in JSON if you move assets. Only the four addon scripts are required with your own definition. JSON is read via `FileAccess`. Exported builds were not tested.

## Example

```gdscript
extends Control

const ButtonScript := preload("res://addons/layered_button/layered_button.gd")
var action := ButtonScript.new()
var solar := false

func _ready() -> void:
	action.position = Vector2(48, 56)
	action.size = Vector2(190, 60)
	action.definition_path = "res://demo/skins/lagoon.json"
	action.semantic_text = "Swap"
	add_child(action)
	action.pressed.connect(_swap)

func _swap() -> void:
	solar = not solar
	var skin := "solar" if solar else "lagoon"
	action.load_definition("res://demo/skins/%s.json" % skin)
	action.set_component_text("Again")
	print("Skin ", skin)
```

| 图层 / Layer | 可修改字段 / Fields | 效果 / Effect |
|---|---|---|
| `base` | `color`, `shape`, `corner_radius` | 底色与轮廓 / Face and outline |
| `depth`, `rim` | `offsets`, `outline_color` | 厚度与亮边 / Depth and highlight |
| `icon` | `resource`, `offsets` | 图标与位置 / Icon and placement |
| `text` | `font_size`, `color`, `ellipsis` | 可编辑标签 / Live label |
| `spark` | `visible`, `offsets`, `scale` | 外伸装饰 / Overflow ornament |
| `ring` | `states.focused.ring.visible` | 键盘焦点 / Keyboard focus |

## Tests / 测试

在包含 `project.godot` 的目录执行。将 `godot` 换成本机 Godot 可执行文件，Windows 终端建议用控制台版本。  
From the folder containing `project.godot`, substitute the path to your Godot executable. Use the console binary on Windows for readable output.

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/run.gd
godot --path .
```

期望测试退出码为 0，且没有脚本或引擎错误。视口模拟输入的结果不代表真机触屏、其他引擎版本或其他平台的验收。  
Expect test exit code 0, no engine or script errors and the following summary. The runner uses viewport events. Physical touch, other engine versions and other platforms remain unverified.

```text
RESULT passed=90 failed=0 callbacks=21 expected=21
```
