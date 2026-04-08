# FAST-LIO + Livox (SDK1/SDK2 + driver1/driver2) for ARM64 (Jetson Orin NX, Ubuntu 22.04 host)
# Built on ROS Noetic (Ubuntu 20.04 focal) inside container.
#
# Build context MUST be the repo root (../) so that SDK/, driver/, FAST_LIO/ are visible.
# See run.sh for the exact build command.

FROM arm64v8/ros:noetic-perception-focal

ENV DEBIAN_FRONTEND=noninteractive
SHELL ["/bin/bash", "-c"]

# ---- System / build deps -------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake git wget curl vim \
        libpcl-dev libeigen3-dev \
        ros-noetic-pcl-ros ros-noetic-pcl-conversions \
        ros-noetic-tf ros-noetic-tf2 ros-noetic-tf2-ros \
        ros-noetic-rviz ros-noetic-cv-bridge \
        python3-catkin-tools python3-rosdep \
    && rm -rf /var/lib/apt/lists/*

# =========================================================================
# 1) Livox-SDK (v1) — required by livox_ros_driver (driver1)
# =========================================================================
COPY SDK/Livox-SDK /opt/Livox-SDK
RUN cd /opt/Livox-SDK && mkdir -p build && cd build && \
    cmake .. && make -j"$(nproc)" && make install && ldconfig

# =========================================================================
# 2) Livox-SDK2 — required by livox_ros_driver2 (driver2, MID-360 etc.)
# =========================================================================
COPY SDK/Livox_SDK2_V1.3.0 /opt/Livox-SDK2
RUN cd /opt/Livox-SDK2 && mkdir -p build && cd build && \
    cmake .. && make -j"$(nproc)" && make install && ldconfig

# =========================================================================
# 3) Workspace 1: livox_ros_driver (needed by FAST_LIO at compile time)
# =========================================================================
RUN mkdir -p /root/ws_livox/src
COPY driver/livox_ros_driver /root/ws_livox/src/livox_ros_driver
RUN source /opt/ros/noetic/setup.bash && \
    cd /root/ws_livox && \
    catkin_make -DCMAKE_BUILD_TYPE=Release -j"$(nproc)"

# =========================================================================
# 4) Workspace 2: livox_ros_driver2 (built via its own build.sh ROS1)
#    Layout required by build.sh: <ws>/src/livox_ros_driver2
# =========================================================================
RUN mkdir -p /root/ws_livox2/src
COPY driver/livox_ros_driver2 /root/ws_livox2/src/livox_ros_driver2
RUN source /opt/ros/noetic/setup.bash && \
    cd /root/ws_livox2/src/livox_ros_driver2 && \
    ./build.sh ROS1

# =========================================================================
# 5) FAST_LIO — depends on livox_ros_driver (workspace 1)
# =========================================================================
RUN mkdir -p /root/ws_fastlio/src
COPY FAST_LIO /root/ws_fastlio/src/FAST_LIO
RUN source /opt/ros/noetic/setup.bash && \
    source /root/ws_livox/devel/setup.bash && \
    cd /root/ws_fastlio && \
    catkin_make -DCMAKE_BUILD_TYPE=Release -j"$(nproc)"

# ---- Entry env -----------------------------------------------------------
RUN echo "source /opt/ros/noetic/setup.bash"            >> /root/.bashrc && \
    echo "source /root/ws_livox/devel/setup.bash"        >> /root/.bashrc && \
    echo "source /root/ws_fastlio/devel/setup.bash"      >> /root/.bashrc && \
    echo "source /root/ws_livox2/devel/setup.bash --extend" >> /root/.bashrc && \
    echo "export LD_LIBRARY_PATH=/usr/local/lib:\${LD_LIBRARY_PATH}" >> /root/.bashrc

WORKDIR /root/ws_fastlio
CMD ["/bin/bash"]
