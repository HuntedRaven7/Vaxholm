FROM archlinux:base-devel

RUN pacman -Syu --noconfirm --needed \
        btrfs-progs \
        dosfstools \
        erofs-utils \
        git \
        just \
        mtools \
        mkosi \
        openssl \
        sbsigntools \
        systemd-ukify \
        zstd

WORKDIR /work
