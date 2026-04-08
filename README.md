# noetic-fastlio-livox-arm

<p align="center">
  <img src="https://img.shields.io/badge/ROS-Noetic-22314E?logo=ros&logoColor=white" />
  <img src="https://img.shields.io/badge/arch-arm64-lightgrey" />
  <img src="https://img.shields.io/badge/Ubuntu-20.04_in_Docker-E95420?logo=ubuntu&logoColor=white" />
  <img src="https://img.shields.io/badge/Livox--SDK2-v1.3.0-0071C5" />
  <img src="https://img.shields.io/badge/FAST--LIO-2.0-success" />
  <img src="https://img.shields.io/badge/license-Apache_2.0-green" />
</p>

<p align="center">
  FAST-LIO + Livox SDK1/SDK2 + driver1/driver2 in Docker &nbsp;·&nbsp; for arm64 Linux hosts (Jetson)
</p>

<p align="center">
  <a href="#english">English</a> &nbsp;|&nbsp; <a href="#chinese">中文</a>
</p>

---

<a name="english"></a>

## Overview

ROS Noetic officially targets Ubuntu 20.04 only. If your arm64 host runs a
newer or different OS (e.g. Jetson Orin NX with Ubuntu 22.04), this image
lets you run **FAST-LIO** against any **Livox** LiDAR — HAP, Mid-360, the
modified **Mid-360S**, and the older Avia/Horizon/Mid-70 line — without
touching the host system.

The image bundles **both** Livox SDK generations and **both** ROS driver
generations in one container:

| Component | Role |
|---|---|
| Livox-SDK (v1) | Required to compile `livox_ros_driver` (driver1) |
| Livox-SDK2 v1.3.0 | Required by `livox_ros_driver2` (driver2, HAP / Mid-360 / Mid-360S) |
| livox_ros_driver | Compile-time dep for FAST-LIO; **not launched at runtime** |
| livox_ros_driver2 (modified) | Runtime driver, with added Mid-360S support |
| FAST_LIO | LiDAR-inertial odometry |

---

## Requirements

- arm64 (aarch64) Linux host
- Docker
- A Livox LiDAR (tested on Jetson Orin NX + Mid-360 / Mid-360S)

---

## Quick Start

**1. Clone**

```bash
git clone https://github.com/NKU-ISAN-LAB/noetic-fastlio-livox-arm.git
cd noetic-fastlio-livox-arm
```

All third-party sources (Livox-SDK, Livox-SDK2, livox_ros_driver,
livox_ros_driver2, FAST_LIO) are vendored in this repo at known-good,
locally-modified versions. Nothing is fetched from the network at build
time.

**2. Build the image**

```bash
./docker/run.sh build
```

> Build takes 20–40 min on a typical arm64 board (everything compiled from
> source against Noetic).

**3. Configure your LiDAR**

Edit the json on the host — it is bind-mounted into the container, no
rebuild needed:

```bash
$EDITOR docker/config/livox/MID360s_config.json
# set host_ip to your Jetson NIC IP, lidar_configs[].ip to the sensor IP
```

Same for FAST-LIO yaml / launch:

```bash
$EDITOR docker/config/fastlio/mid360.yaml
$EDITOR docker/config/fastlio_launch/mapping_mid360.launch
```

**4. Run**

```bash
# driver + FAST-LIO together, headless (ssh-friendly)
./docker/run.sh all MID360 --no-rviz

# or with rviz
./docker/run.sh all MID360
```

---

## `run.sh` Commands

| Command | Description |
|---|---|
| `./docker/run.sh build` | Build the docker image |
| `./docker/run.sh shell` | Interactive bash shell, all overlays sourced |
| `./docker/run.sh driver2 <launch>` | Run any driver2 launch file (`msg_MID360.launch`, `rviz_HAP.launch`, ...) |
| `./docker/run.sh fastlio <yaml> [--no-rviz]` | Run `mapping_<yaml>.launch` (`avia`, `mid360`, `velodyne`, ...) |
| `./docker/run.sh all <LIDAR> [--no-rviz]` | driver2 + FAST-LIO in one container (`MID360`, `HAP`, ...) |
| `./docker/run.sh exec <cmd...>` | Run an arbitrary command inside a fresh container |
| `./docker/run.sh stop` | Stop & remove the running container |

`--no-rviz` passes `rviz:=false` to the FAST-LIO launch file — use it for
remote SSH sessions with no X server.

---

## Live-editable Configuration

Three host directories are bind-mounted into the container, so edits take
effect on the next launch — **no rebuild**:

| Host path | Container path |
|---|---|
| `docker/config/livox/`         | driver2 config (`*.json`)  |
| `docker/config/fastlio/`       | FAST-LIO configs (`*.yaml`) |
| `docker/config/fastlio_launch/`| FAST-LIO launch files (`*.launch`) |

Override any of them at run time:

```bash
LIVOX_CONFIG_DIR=/path/to/configs        ./docker/run.sh driver2 msg_MID360.launch
FASTLIO_CONFIG_DIR=/path/to/yamls        ./docker/run.sh fastlio mid360
FASTLIO_LAUNCH_DIR=/path/to/launch_dir   ./docker/run.sh all MID360 --no-rviz
```

---

## Network Setup (Mid-360 example)

The driver communicates with the LiDAR over UDP. On the host:

```bash
# Set a static IP on the NIC connected to the LiDAR
sudo ip addr add 192.168.1.5/24 dev eth0
ping 192.168.1.183                # your sensor's IP
```

Then make sure `host_ip` in `docker/config/livox/MID360s_config.json` matches
that NIC IP and `lidar_configs[].ip` matches the sensor.

---

## Version Pins

| Component | Version |
|---|---|
| Base image | `arm64v8/ros:noetic-perception-focal` (Ubuntu 20.04) |
| Livox-SDK | commit `9306596` |
| Livox-SDK2 | v1.3.0 |
| livox_ros_driver | commit `3d240d5` |
| livox_ros_driver2 | modified for Mid-360S (in-tree) |
| FAST_LIO | commit `7cc4175` |

---

## Design Notes

**Three workspaces** — `livox_ros_driver` (driver1) is built in
`/root/ws_livox` purely as a compile-time dependency for FAST-LIO (it
provides the `livox_ros_driver/CustomMsg` type). `livox_ros_driver2` is
built by its own `build.sh` in a **separate** workspace
(`/root/ws_livox2`) because `build.sh` wipes its parent `build/` and
`devel/` directories. FAST-LIO lives in a third workspace
(`/root/ws_fastlio`).

**`--extend` sourcing** — `ws_fastlio` is built on top of `ws_livox` only,
so its `setup.bash` would clobber `ws_livox2` from `ROS_PACKAGE_PATH`. The
container sources `ws_livox2` last with `--extend` so all three overlays
remain visible at once.

**All sources vendored** — every third-party component (SDK1, SDK2,
driver1, driver2, FAST_LIO) is committed in-tree. `livox_ros_driver2` in
particular is locally modified to support the Mid-360S variant, so a
fresh upstream clone would not work. Vendoring everything also makes
builds fully reproducible and offline-friendly.

---

## License

Apache 2.0 — see [LICENSE](LICENSE).

Third-party licenses:
[Livox-SDK](https://github.com/Livox-SDK/Livox-SDK) (Apache 2.0) ·
[Livox-SDK2](https://github.com/Livox-SDK/Livox-SDK2) (MIT) ·
[livox_ros_driver](https://github.com/Livox-SDK/livox_ros_driver) (BSD-3) ·
[livox_ros_driver2](https://github.com/Livox-SDK/livox_ros_driver2) (MIT) ·
[FAST_LIO](https://github.com/hku-mars/FAST_LIO) (GPLv2) ·
[ros:noetic](https://hub.docker.com/_/ros) (BSD/Apache 2.0)

---

<hr id="chinese" />
<a name="chinese"></a>

## 概览

ROS Noetic 官方只支持 Ubuntu 20.04。如果你的 arm64 主机运行的是更新或不同的操作系统
（例如 Jetson Orin NX + Ubuntu 22.04），这个镜像可以让你在不修改宿主机的情况下，针对任意
**Livox** 雷达运行 **FAST-LIO** —— 包括 HAP、Mid-360、修改版的 **Mid-360S**，以及更早
的 Avia/Horizon/Mid-70 系列。

镜像在同一个容器内同时打包了 **两代 SDK** 和 **两代 ROS 驱动**：

| 组件 | 作用 |
|---|---|
| Livox-SDK (v1) | 编译 `livox_ros_driver`（driver1）所需 |
| Livox-SDK2 v1.3.0 | `livox_ros_driver2`（driver2，HAP / Mid-360 / Mid-360S）所需 |
| livox_ros_driver | FAST-LIO 的编译依赖；**运行时不启动** |
| livox_ros_driver2（已修改） | 运行时实际使用的驱动，新增了 Mid-360S 支持 |
| FAST_LIO | 激光-惯性里程计 |

---

## 环境要求

- arm64 (aarch64) Linux 主机
- Docker
- 一台 Livox 雷达（已测试：Jetson Orin NX + Mid-360 / Mid-360S）

---

## 快速开始

**1. 克隆仓库**

```bash
git clone https://github.com/NKU-ISAN-LAB/noetic-fastlio-livox-arm.git
cd noetic-fastlio-livox-arm
```

所有第三方源码（Livox-SDK、Livox-SDK2、livox_ros_driver、livox_ros_driver2、
FAST_LIO）都已经以本地修改版的形式直接放在仓库里，构建过程中不会从网络拉取任何代码。

**2. 构建镜像**

```bash
./docker/run.sh build
```

> 在典型 arm64 开发板上构建需要 20–40 分钟（全部基于 Noetic 从源码编译）。

**3. 配置雷达**

在宿主机上编辑 json 即可，配置文件被绑定挂载进容器，无需重新构建：

```bash
$EDITOR docker/config/livox/MID360s_config.json
# host_ip 改成你 Jetson 网卡的 IP，lidar_configs[].ip 改成雷达的 IP
```

FAST-LIO 的 yaml 和 launch 同理：

```bash
$EDITOR docker/config/fastlio/mid360.yaml
$EDITOR docker/config/fastlio_launch/mapping_mid360.launch
```

**4. 运行**

```bash
# 驱动 + FAST-LIO 一条命令同时起，headless（适合 ssh 远程）
./docker/run.sh all MID360 --no-rviz

# 或者带 rviz
./docker/run.sh all MID360
```

---

## `run.sh` 命令一览

| 命令 | 说明 |
|---|---|
| `./docker/run.sh build` | 构建镜像 |
| `./docker/run.sh shell` | 进入交互式 shell，所有 overlay 都已 source |
| `./docker/run.sh driver2 <launch>` | 运行任意 driver2 launch 文件 |
| `./docker/run.sh fastlio <yaml> [--no-rviz]` | 运行 `mapping_<yaml>.launch` |
| `./docker/run.sh all <LIDAR> [--no-rviz]` | 同一个容器里同时启动 driver2 和 FAST-LIO |
| `./docker/run.sh exec <cmd...>` | 在新容器里执行任意命令 |
| `./docker/run.sh stop` | 停止并移除运行中的容器 |

`--no-rviz` 会向 FAST-LIO launch 文件传 `rviz:=false`，适合无 X server 的 ssh 场景。

---

## 可在线编辑的配置

下面三个宿主机目录会被绑定挂载进容器，编辑后下次启动即可生效，**无需重建镜像**：

| 宿主机路径 | 容器内路径 |
|---|---|
| `docker/config/livox/`         | driver2 配置（`*.json`） |
| `docker/config/fastlio/`       | FAST-LIO 配置（`*.yaml`） |
| `docker/config/fastlio_launch/`| FAST-LIO launch 文件（`*.launch`） |

可以通过环境变量在运行时切换源目录：

```bash
LIVOX_CONFIG_DIR=/path/to/configs        ./docker/run.sh driver2 msg_MID360.launch
FASTLIO_CONFIG_DIR=/path/to/yamls        ./docker/run.sh fastlio mid360
FASTLIO_LAUNCH_DIR=/path/to/launch_dir   ./docker/run.sh all MID360 --no-rviz
```

---

## 网络设置（以 Mid-360 为例）

驱动通过 UDP 与雷达通信。在宿主机上：

```bash
# 给连接雷达的网卡配置静态 IP
sudo ip addr add 192.168.1.5/24 dev eth0
ping 192.168.1.183                # 雷达的 IP
```

然后确认 `docker/config/livox/MID360s_config.json` 里的 `host_ip` 与该网卡 IP 一致，
`lidar_configs[].ip` 与雷达 IP 一致。

---

## 版本锁定

| 组件 | 版本 |
|---|---|
| 基础镜像 | `arm64v8/ros:noetic-perception-focal`（Ubuntu 20.04） |
| Livox-SDK | commit `9306596` |
| Livox-SDK2 | v1.3.0 |
| livox_ros_driver | commit `3d240d5` |
| livox_ros_driver2 | 修改版，新增 Mid-360S 支持（随仓库提供） |
| FAST_LIO | commit `7cc4175` |

---

## 设计说明

**三个工作空间** — `livox_ros_driver`（driver1）放在 `/root/ws_livox`，仅作为
FAST-LIO 的编译依赖（提供 `livox_ros_driver/CustomMsg` 数据类型），运行时不会启动。
`livox_ros_driver2` 用它自带的 `build.sh` 在另一个独立工作空间 `/root/ws_livox2`
中构建，因为 `build.sh` 会清空其父目录的 `build/` 和 `devel/`。FAST-LIO 在第三个
工作空间 `/root/ws_fastlio` 中构建。

**用 `--extend` 串接 overlay** — `ws_fastlio` 只在 `ws_livox` 之上构建，所以它的
`setup.bash` 会把 `ws_livox2` 从 `ROS_PACKAGE_PATH` 中覆盖掉。容器在最后用 `--extend`
方式 source `ws_livox2`，从而保证三个 overlay 同时可见。

**所有源码都随仓库提供** — 五个第三方组件（SDK1、SDK2、driver1、driver2、FAST_LIO）
全部直接 vendor 到本仓库中。其中 `livox_ros_driver2` 是为支持 Mid-360S 而本地修改过的版本，
直接拉上游代码无法使用。把所有源码 vendor 进来同时也保证了构建的可复现性，并且支持离线构建。

---

## 许可证

Apache 2.0 — 详见 [LICENSE](LICENSE)。

第三方许可：
[Livox-SDK](https://github.com/Livox-SDK/Livox-SDK)（Apache 2.0）·
[Livox-SDK2](https://github.com/Livox-SDK/Livox-SDK2)（MIT）·
[livox_ros_driver](https://github.com/Livox-SDK/livox_ros_driver)（BSD-3）·
[livox_ros_driver2](https://github.com/Livox-SDK/livox_ros_driver2)（MIT）·
[FAST_LIO](https://github.com/hku-mars/FAST_LIO)（GPLv2）·
[ros:noetic](https://hub.docker.com/_/ros)（BSD/Apache 2.0）
