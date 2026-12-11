FROM archlinux:base-devel

RUN pacman -Syu --noconfirm --needed \
        btrfs-progs \
        dosfstools \
        erofs-utils \
        git \
        just \
        mkosi \
        openssl \
        sbsigntools \
        systemd-ukify \
        zstd

WORKDIR /work
