<p align="center">
  <strong>简体中文</strong>　·　<a href="README.en.md">English</a>
</p>

<h1 align="center">
  <img src="docs/images/aegis-grid.jpg" alt="星轨协议 · Aegis Grid" width="100%">
</h1>

<p align="center">
  <strong>Windows x64 · Linux x64 · Web</strong> · 单人 / 桌面端 2 至 4 人合作 · 简体中文 / English · 试玩版 0.11.0
</p>

<p align="center">
  <a href="#下载试玩">下载试玩</a> · <a href="#王牌试炼">王牌试炼</a> · <a href="#联机航程">联机航程</a> · <a href="docs/试玩说明.md">飞行手册</a> · <a href="#从源码运行">运行源码</a>
</p>

**《星轨协议》** 是一款以惯性飞行为核心的 2D 弹幕射击游戏。松开 <kbd>W</kbd>，星舰沿原来的方向滑行。你可以掉头朝追兵开火，也可以趁高速转向时按下 <kbd>Shift</kbd>，用一道漂移尾迹拦住迎面而来的子弹。光束会穿透尾迹，记得给自己留条退路。

## 下载试玩

**[在 itch.io 直接试玩](https://timechess.itch.io/aegis-grid)** · **[下载桌面版](https://github.com/timechess/aegis-grid/releases)** · [0.11.0 更新日志](docs/releases/0.11.0.md)

准备好键盘和鼠标。网页版可玩全部单人模式，想和朋友组队，请下载同一版本的 Windows 或 Linux 客户端。

**首次出航**　长按空格或鼠标左键可加快启动。按提示用 **1** 或 **2** 选择飞行助手的性格，看到接入提示后按任意键进入舰桥。选择「单舰行动 → 星轨协议」开始第一局。想先练漂移和冲撞，可以从「操作规程 → 飞行实训」进入七课教程。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/bridge.jpg"><img src="docs/images/0.11.0/bridge.jpg" alt="舰桥上的单舰行动与编队协同入口" width="100%"></a><br>
      舰桥上的单舰行动与编队协同入口
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/departure.jpg"><img src="docs/images/0.11.0/departure.jpg" alt="星舰点火，掠过行星上空" width="100%"></a><br>
      星舰点火，掠过行星上空
    </td>
  </tr>
</table>

<details>
<summary>下载文件、启动方式与本地网页试玩</summary>

在发布页的 **Assets** 中选择对应的 ZIP。桌面版请完整解压，保留程序旁的 WebRTC 库。

| 平台 | 下载文件 | 启动方式 |
| --- | --- | --- |
| Windows x64 | `Aegis-Grid-Windows-x86_64.zip` | 双击 `Aegis Grid.exe` |
| Linux x86_64 | `Aegis-Grid-Linux-x86_64.zip` | 在解压目录执行 `./AegisGrid.x86_64` |
| Web | `Aegis-Grid-Web.zip` | 上传到静态网站，或解压后启动本地 HTTP 服务 |

Linux 解压工具若丢失执行权限，先执行 `chmod +x AegisGrid.x86_64`。本机网页试玩可在 Web 解压目录运行 `python3 -m http.server 8000 --bind 127.0.0.1`，再打开 [本地页面](http://127.0.0.1:8000/)。浏览器需支持 WebGL 2，点击游戏后开始接收输入和播放声音。

</details>

## 单人航程

### 在弹幕中掉头

选择常规、高危或极危宙域，迎战 **15 波敌舰**。击败第 15 波首领，航程就此通关。每局从七位首领中抽出四位，分别在第 **4、8、14、15** 波登场。先清掉护卫，再找机会破招。终战还要提防「残星追刻」——首领会接连记下你飞过的三个位置，稍后向这些位置发动攻击。绕回原路前，先看看身后的落点。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/butterfly.jpg"><img src="docs/images/0.11.0/butterfly.jpg" alt="双相镜蝶 · 击碎冰蓝镜像，打断突袭" width="100%"></a><br>
      双相镜蝶 · 击碎冰蓝镜像，打断突袭
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/jellyfish.jpg"><img src="docs/images/0.11.0/jellyfish.jpg" alt="提灯水母 · 换位时盯住金色双瞳，找出本体" width="100%"></a><br>
      提灯水母 · 换位时盯住金色双瞳，找出本体
    </td>
  </tr>
</table>

### 在休整港改装星舰

开局先选策略，再看这一局能买到哪些插件。图鉴收录 **18 个协议、148 款插件**，舰上只有 **8 个装配位**。凑齐三件同款普通插件就能合成一件精锐，再从三件奖励中挑一件。出击前可以查看下一波编队，决定是补盾，还是把最后一个位置留给火力。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/shop.jpg"><img src="docs/images/0.11.0/shop.jpg" alt="休整港 · 刷新货架，或冻结商品留到下一港" width="100%"></a><br>
      休整港 · 刷新货架，或冻结商品留到下一港
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/loadout.jpg"><img src="docs/images/0.11.0/loadout.jpg" alt="舰体装配 · 对照货舱，调整八个槽位" width="100%"></a><br>
      舰体装配 · 对照货舱，调整八个槽位
    </td>
  </tr>
</table>

- **喜欢漂移**，试试彗尾航社。三件套让尾迹喷出焰流，两秒内烧中同一目标三次，就能引发聚爆。
- **喜欢近身**，试试破阵舰团。带盾逼近，接触前点火。弹开后重新瞄准，再点一次火，最多能接出五连撞。
- **击败前三位首领**，每次都能从三件插件中免费选一件，奖励依次为 3 阶、5 阶和 6 阶。每件都附带一项持续到终局的「苦难」。拿走插件前，先看清它会让敌舰更耐打，还是让炮火更凶。

## 王牌试炼

在极危宙域通关「星轨协议」或「自律航程」，就能带着这套装配进入「单舰行动 → 王牌试炼」。最多可保留 **19 套**候选构筑，替换时仍会保留原航程记录。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/trial.jpg"><img src="docs/images/0.11.0/trial.jpg" alt="词条树 · 按 F 查看全图，按 Tab 收放详情" width="100%"></a><br>
      词条树 · 按 F 查看全图，按 Tab 收放详情
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/lyre.jpg"><img src="docs/images/0.11.0/lyre.jpg" alt="鸣弦天琴 · 在光弦收紧前变向" width="100%"></a><br>
      鸣弦天琴 · 在光弦收紧前变向
    </td>
  </tr>
</table>

**自己决定七场首领战有多难。** 从 46 个通用词条和 7 个首领专属词条中选档，最高难度 134。给衔尾天龙选上「不灭龙骨」，就只有龙首能受伤。给鸣弦天琴选上「命运交响曲」，半血后还要在常规攻击间躲开额外的光弦。

**七位首领各打一遍，连胜七场就能点亮所选档位的通关印记。** 此后可以继续冲击连胜纪录，战败也不会丢掉印记。只有击败首领后才能保存离开，进入下一战就会消耗这份存档。战斗中退出或战败，本次试炼即告结束。

## 其他单人玩法

| 从「单舰行动」进入 | 玩法 |
| --- | --- |
| 深空远征 | 全程手动驾驶，不靠港。每波结束后从三份补给中选一份。打完第 15 波可继续远征，此后每四波迎战一位首领 |
| 自律航程 | 你选策略、买插件、改装星舰，飞行助手负责驾驶和开火。策略决定初始防线强度，第 15 波决胜 |
| 战术演训场 | 自由换装，练习操舰和火力搭配，无需担心波次推进或防线损失 |

## 联机航程

Windows 和 Linux 支持 **2 至 4 人局域网合作**，可以手动驾驶，也可以组队跑自律航程。每人各守一个防区，先清场的队友能接手其他防区的残敌。四场首领战共享本体和部位耐久，你打掉一节龙骨，队友那边也会同步消失。

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/dragon.jpg"><img src="docs/images/0.11.0/dragon.jpg" alt="联手迎战衔尾天龙 · 集火同一部位" width="100%"></a><br>
      联手迎战衔尾天龙 · 集火同一部位
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/link.jpg"><img src="docs/images/0.11.0/link.jpg" alt="终战前共享协议 · 为全队补强连珠" width="100%"></a><br>
      终战前共享协议 · 为全队补强连珠
    </td>
  </tr>
</table>

第 15 波前，每人可以共享一项已激活的次要协议。同一协议的件数和层数分别取最高值。例如，一人有 3 件 99 层连珠，另一人有 2 件 125 层，合起来全队就能用上 **3 件 125 层**的效果。

终战开始时，参战队员的剩余防线合并计算。三分钟后，每点防线再争取一秒。阵亡后可以观战，只要还有队友在战斗，**30 秒后就能满甲、满盾、满燃料返场**。

**如何组队**　房主从「编队协同」选择模式，点击「广播建队」，端口留空即可自动分配。队友在「局域网房间」列表中加入，也可输入 `IP:端口` 直连。房主选好难度，全员准备后即可出航。房间没有密码，请使用可信网络。详见[组队与部署](docs/0.9/组队与部署.md)。

## 驾驶

| 操作 | 按键 |
| --- | --- |
| 转动舰首、瞄准 | 移动鼠标 |
| 推进，松开后滑行 | <kbd>W</kbd> |
| 主炮连射 | 按住鼠标左键 |
| 加力，高速转向时点火漂移 | <kbd>Shift</kbd> |
| 启动超频 | <kbd>空格</kbd> |
| 休整港刷新或冻结 | <kbd>R</kbd> 或 <kbd>F</kbd> |
| 三连发现 | 单击领取，或 <kbd>←</kbd> <kbd>→</kbd> 选择、<kbd>Enter</kbd> 确认 |
| 敌人图鉴 | 方向键或滚轮浏览，<kbd>空格</kbd> 切换战术或技能页 |
| 星舰配置 | <kbd>Esc</kbd> 查看插件与协议。单人战斗暂停，王牌试炼可在暂停时查看所选词条 |
| 联机表情 | 点按 <kbd>T</kbd> 打开，或按住指向表情，松开发送 |
| 全部静音或仅静音配乐 | <kbd>M</kbd> 或 <kbd>B</kbd> |

从舰桥或暂停菜单打开「设置」，可以切换语言、全屏和精简动效，选择飞行助手安或灰，分别调节音乐、音效和语音音量，或单独开关字幕。桌面版可选择窗口尺寸，网页版随嵌入区域缩放。右侧可改绑八项操作，选「应用」保存，按 <kbd>Esc</kbd> 取消。

<details>
<summary>存档、续玩与备份</summary>

单人航程、深空远征和单人自律航程在战斗中退出后，从本波开头继续。王牌试炼仅能在击败首领后保存，进入下一战即消耗存档。战败或战斗中退出即结束试炼。备份前请退出游戏，复制相应目录里的 `voyage-*`、`survival-*`、`auto-*`、`rush-*` 和 `settings.cfg`。

```text
Windows    %APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
Linux      ~/.local/share/godot/app_userdata/星轨协议 · 试玩版
```

网页版使用浏览器站点存储，与桌面存档独立。Linux 设置了 XDG_DATA_HOME 时，使用该目录代替 ~/.local/share。

</details>

## 从源码运行

用 **Godot 4.8 标准版**导入 [project.godot](project.godot)，等待资源导入完成后按 <kbd>F5</kbd>。工程使用 GL Compatibility 渲染器。主场景是 [Game.tscn](src/app/Game.tscn)。

<details>
<summary>测试与三端导出</summary>

在 PowerShell 7 中进入项目根目录。将 Godot 控制台程序加入 PATH，或给脚本传入 `-Godot` 和程序的完整路径。打包需要 Python 3.9 或更高版本，以及所选平台的 Godot 4.8 导出模板。

桌面发布统一使用 Godot 4.8 stable 和 GDNC。Windows x64 构建机首次打包或更新编译器后，运行 `python tools/install_gdnc.py`，再用下方脚本导出。脚本在临时工程内编译游戏和联机脚本，检查原生库及 WebRTC 依赖。解压时保留整个目录，不能只复制可执行文件。Web 版继续使用 4.8 单线程模板。

安装器会把四个原始压缩包保存在 `.local/gdnc-archives/`，每次使用前逐个核验 SHA-256。上游可能替换同名文件。校验不符时可将已备份的原包放回该目录，或核实新版插件、编译器和两端运行库后一起更新固定值。在 `main` 上运行发布工作流可供后续标签构建复用缓存。

```powershell
# 查看分组，日常回归运行 Core、Coop 和 AI
./tools/Test-FlightLab.ps1 -List
./tools/Test-FlightLab.ps1

# 改动插件后，单独验证基础规则和自律驾驶
./tools/Test-FlightLab.ps1 -Group Core,AI

# 联机回归，或启用图形设备跑日常回归
./tools/Test-FlightLab.ps1 -Group Coop
./tools/Test-FlightLab.ps1 -Graphics

# 单独研究平衡，导出逐波样本
./tools/Test-FlightLab.ps1 -Group Balance -Runs 60 -Seed 20261222 -CurveCsv ./curve.csv

# 真实双进程联机，完整跑过 15 波
python tools/test_coop.py --godot Godot_v4.8-stable_win64_console.exe --players 2

# 导出、启动检查、打包，默认写入 build/
./tools/Export-FlightLab.ps1

# 单独导出 Linux，并附上 itch 应用启动清单
./tools/Export-FlightLab.ps1 -Platforms Linux -Itch -OutputDirectory ./build/itch
```

[Test-FlightLab.ps1](tools/Test-FlightLab.ps1) 默认无界面运行，平衡组需单独选择。用 `-Suite Pilot,Visual` 仍可单独运行教程与视觉检查。[Export-FlightLab.ps1](tools/Export-FlightLab.ps1) 支持用 `-OutputDirectory` 指定输出目录。在 Linux 上可直接执行 `python3 tools/export.py --godot godot --platforms linux web`。省略平台参数时导出三端。

</details>

### 在 GitHub 发布

进入 **Actions → Game Release → Run workflow**，选择分支。默认读取工程版本，跑完测试后导出三端，检查 Web 包入口，分别在 Windows 和 Ubuntu 上启动桌面包，再将三个 ZIP 和 `SHA256SUMS.txt` 发布到 Releases。

- 只想试构建时，取消勾选「发布到 GitHub Releases」，在本次运行的 **Artifacts** 下载产物。
- 新版本可直接推送与工程版本匹配的标签，例如 `v0.11.0`。同一版本需要重新打包时，使用新标签，例如 `v0.11.0+1`。发布不会移动已有标签。

[工作流配置](.github/workflows/release.yml)

## 配乐

全套配乐共 13 首，涵盖标题、图鉴与记录、休整、三段普通战和七位首领的战斗。游戏按连击和超频状态实时调整四条分轨，首领换相时切入下一段变奏。原曲由 Suno 生成，经过本地剪辑、分轨和混音后接入游戏。成品音轨已随项目提供。详见[飞行手册](docs/试玩说明.md)和[配乐控制脚本](src/audio/FlightMusic.gd)。

## 战斗音效

逐光鳐换相时，每掠过一次，破风声就沿它的航线移动。提前打碎鸣弦天琴的弦钉，光弦与拨弦声会一起消失。命中时能听到短促的金属敲击。手动瞄准时，打中弱点会在准星四角闪出琥珀色标记。连射时相邻的命中声会合并，遇到来袭预警时配乐会短暂减弱。

[音效制作脚本](tools/ForgeCombat.py)在本地剪辑、分层混合 ElevenLabs 素材与合成音色。项目已包含成品音效，游玩时无需连接音频服务。

## 许可

除另有标注的第三方内容外，本项目采用 [GNU 通用公共许可证第 3 版](LICENSE)（`GPL-3.0-only`）。

- Flight Lab CN 是思源黑体 CN Medium 2.005 的重命名子集，适用 [SIL 开放字体许可证](assets/fonts/OFL.txt)。
- Godot 引擎适用 [MIT 许可证](docs/licenses/GODOT_LICENSE.txt)，另附[第三方声明](docs/licenses/GODOT_COPYRIGHT.txt)。
- 桌面版附带 [Godot WebRTC Native 与所用库的声明](addons/webrtc_native/NOTICE.md)和相应许可证。
