#!/usr/bin/env bash
# Helper to build and launch the FAST-LIO + Livox docker image on a Jetson
# (Orin NX, Ubuntu 22.04, arm64). Provides shortcuts for the common ROS1
# launch files. Run this from anywhere.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

IMAGE_NAME="${IMAGE_NAME:-fastlio_livox:noetic-arm64}"
CONTAINER_NAME="${CONTAINER_NAME:-fastlio_livox}"

usage() {
    cat <<EOF
Usage: $0 <command> [args]

Commands:
  build                    Build the docker image (context = repo root)
  shell                    Start an interactive bash shell in the container
  fastlio <yaml> [--no-rviz]
                           roslaunch fast_lio mapping_<yaml>.launch
                           e.g. 'avia', 'mid360', 'velodyne'
  driver2 <launch>         roslaunch livox_ros_driver2 <launch>
                           e.g. 'msg_MID360.launch', 'rviz_HAP.launch'
  all <lidar> [--no-rviz]  Launch driver2 + FAST_LIO together in one container.
                           <lidar> picks both msg_<LIDAR>.launch (driver2)
                           and mapping_<lidar>.launch (fast_lio).
                           Examples:
                             $0 all MID360            # with rviz
                             $0 all MID360 --no-rviz  # headless (ssh-friendly)
                             $0 all HAP --no-rviz
  exec <cmd...>            Run an arbitrary command inside a fresh container
  stop                     Stop & remove the running container

Live-edit config:
  Edit files under  docker/config/livox/          (driver2 *.json)
              and   docker/config/fastlio/        (FAST_LIO *.yaml)
              and   docker/config/fastlio_launch/ (FAST_LIO *.launch)
  on the host — they are bind-mounted into the container, so changes
  take effect on the next launch (no rebuild).

  Override the source dirs:
    LIVOX_CONFIG_DIR=/path/to/livox_configs      $0 driver2 ...
    FASTLIO_CONFIG_DIR=/path/to/fastlio_configs  $0 fastlio ...
    FASTLIO_LAUNCH_DIR=/path/to/fastlio_launch   $0 fastlio ...

Env overrides: IMAGE_NAME, CONTAINER_NAME,
               LIVOX_CONFIG_DIR, FASTLIO_CONFIG_DIR, FASTLIO_LAUNCH_DIR
EOF
}

docker_run_args() {
    # Allow X server (best-effort, ignored if no display)
    xhost +local: >/dev/null 2>&1 || true
    echo \
        --rm -it \
        --name "${CONTAINER_NAME}" \
        --network host \
        --ipc=host \
        --pid=host \
        --privileged \
        -e DISPLAY="${DISPLAY:-}" \
        -e QT_X11_NO_MITSHM=1 \
        -e ROS_MASTER_URI="${ROS_MASTER_URI:-http://localhost:11311}" \
        -v /tmp/.X11-unix:/tmp/.X11-unix \
        -v /etc/localtime:/etc/localtime:ro \
        -v /dev/bus/usb:/dev/bus/usb \
        -v "${REPO_ROOT}/FAST_LIO/PCD:/root/ws_fastlio/src/FAST_LIO/PCD" \
        -v "${REPO_ROOT}/FAST_LIO/Log:/root/ws_fastlio/src/FAST_LIO/Log" \
        -v "${FASTLIO_CONFIG_DIR:-${SCRIPT_DIR}/config/fastlio}:/root/ws_fastlio/src/FAST_LIO/config" \
        -v "${FASTLIO_LAUNCH_DIR:-${SCRIPT_DIR}/config/fastlio_launch}:/root/ws_fastlio/src/FAST_LIO/launch" \
        -v "${LIVOX_CONFIG_DIR:-${SCRIPT_DIR}/config/livox}:/root/ws_livox2/src/livox_ros_driver2/config"
}

cmd_build() {
    cd "${REPO_ROOT}"
    docker build -f docker/Dockerfile -t "${IMAGE_NAME}" .
}

cmd_run_in_container() {
    # Source all overlays then exec the user command
    local inner="$*"
    docker run $(docker_run_args) "${IMAGE_NAME}" \
        bash -lc "source /opt/ros/noetic/setup.bash && \
                  source /root/ws_livox/devel/setup.bash && \
                  source /root/ws_fastlio/devel/setup.bash && \
                  source /root/ws_livox2/devel/setup.bash --extend && \
                  ${inner}"
}

case "${1:-}" in
    build)    cmd_build ;;
    shell)    cmd_run_in_container "bash" ;;
    fastlio)
        [[ -z "${2:-}" ]] && { usage; exit 1; }
        rviz_arg=""
        [[ "${3:-}" == "--no-rviz" ]] && rviz_arg="rviz:=false"
        cmd_run_in_container "roslaunch fast_lio mapping_${2}.launch ${rviz_arg}"
        ;;
    driver2)
        [[ -z "${2:-}" ]] && { usage; exit 1; }
        cmd_run_in_container "roslaunch livox_ros_driver2 ${2}"
        ;;
    all)
        [[ -z "${2:-}" ]] && { usage; exit 1; }
        lidar="${2}"
        lidar_lc="$(echo "${lidar}" | tr '[:upper:]' '[:lower:]')"
        rviz_arg=""
        [[ "${3:-}" == "--no-rviz" ]] && rviz_arg="rviz:=false"
        # Single container: bring up roscore implicitly via roslaunch (driver2),
        # then launch FAST-LIO in foreground; trap exits to clean both up.
        cmd_run_in_container "\
            set -m; \
            roslaunch livox_ros_driver2 msg_${lidar}.launch & \
            DRV_PID=\$!; \
            trap 'kill -INT \$DRV_PID 2>/dev/null; wait \$DRV_PID 2>/dev/null' EXIT INT TERM; \
            sleep 3; \
            roslaunch fast_lio mapping_${lidar_lc}.launch ${rviz_arg}; \
        "
        ;;
    exec)
        shift
        cmd_run_in_container "$*"
        ;;
    stop)
        docker stop "${CONTAINER_NAME}" 2>/dev/null || true
        ;;
    *) usage; exit 1 ;;
esac
