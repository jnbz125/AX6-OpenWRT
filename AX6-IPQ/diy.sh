#!/bin/bash
# Git稀疏克隆，只克隆指定目录到本地
function git_sparse_clone() {
  branch="$1" repourl="$2" && shift 2
  git clone --depth=1 -b "$branch" --single-branch --filter=blob:none --sparse "$repourl"
  repodir=$(echo "$repourl" | awk -F '/' '{print $(NF)}')
  cd "$repodir" || exit 1
  # --no-cone 才能同时稀疏检出目录和单文件（如 easytier 的 version.mk）
  git sparse-checkout init --no-cone
  git sparse-checkout set "$@"
  mv -f "$@" ../package/
  cd .. && rm -rf "$repodir"
}

# Add packages
# EasyTier 组网（稀疏克隆，menuconfig 里自选 easytier / easytier-noweb）
git_sparse_clone main https://github.com/fightroad/luci-app-easytier easytier easytier-noweb luci-app-easytier version.mk

# Socat 端口转发 LuCI（Lienol 版，兼容新版 socat，配置用 luci_socat 不冲突）
git_sparse_clone main https://github.com/Lienol/openwrt-package luci-app-socat

# PassWall 科学上网（xiaorouji 源，替换 feeds 自带版本）
rm -rf feeds/packages/net/{xray-core,v2ray-geoip,v2ray-geodata,v2ray-geosite,v2ray-geosite-ir,sing-box,chinadns-ng,dns2socks,hysteria,ipt2socks,microsocks,naiveproxy,shadowsocks-rust,shadowsocksr-libev,simple-obfs,tcping,v2ray-plugin,xray-plugin,geoview,shadow-tls}
rm -rf feeds/luci/applications/luci-app-passwall
rm -rf package/openwrt-passwall-packages package/openwrt-passwall
git clone --depth 1 https://github.com/xiaorouji/openwrt-passwall-packages package/openwrt-passwall-packages
git clone --depth 1 https://github.com/xiaorouji/openwrt-package package/openwrt-passwall

# frp：用官方预编译包替换 Imm 源码编译（避免 node/host 编 WebUI 失败）
# 保留 feeds 里 Imm 的 files/（init、uci），LuCI 仍用官方 luci-app-frpc
DIY_DIR="$(cd "$(dirname "$0")" && pwd)"
FRP_SRC_MK="$DIY_DIR/frp/Makefile"
FRP_DST_DIR="feeds/packages/net/frp"
if [ ! -f "$FRP_SRC_MK" ]; then
  echo "ERROR: missing $FRP_SRC_MK" >&2
  exit 1
fi
if [ ! -d "$FRP_DST_DIR" ]; then
  echo "ERROR: missing $FRP_DST_DIR (run feeds install first)" >&2
  exit 1
fi
cp -f "$FRP_SRC_MK" "$FRP_DST_DIR/Makefile"
echo "frp: using official prebuilt binary Makefile ($(grep '^PKG_VERSION:=' "$FRP_DST_DIR/Makefile"))"

# frpc：LuCI 启用开关 + 默认关闭（避免未配置时连 127.0.0.1:7000 反复重启）
chmod +x "$DIY_DIR/frp/patch_enable.sh"
"$DIY_DIR/frp/patch_enable.sh" \
  "feeds/packages/net/frp/files" \
  "feeds/luci/applications/luci-app-frpc/htdocs/luci-static/resources/view/frpc.js"
#git clone --depth 1 https://github.com/jerrykuku/luci-theme-argon package/luci-theme-argon
#git clone --depth 1 https://github.com/jerrykuku/luci-app-argon-config package/luci-app-argon-config
#git clone --depth 1 https://github.com/sirpdboy/luci-app-ddns-go package/ddnsgo
#git clone --depth 1 https://github.com/sbwml/luci-app-mosdns package/mosdns
#git clone --depth 1 https://github.com/sbwml/luci-app-alist package/alist
#git clone --depth=1  https://github.com/kenzok8/small-package package/small-package
#git_sparse_clone main https://github.com/kiddin9/kwrt-packages luci-app-zerotier
#git_sparse_clone main https://github.com/kiddin9/kwrt-packages vlmcsd
#git_sparse_clone main https://github.com/kiddin9/kwrt-packages luci-app-vlmcsd
#git_sparse_clone main https://github.com/kiddin9/kwrt-packages luci-app-socat

# 替换luci-app-openvpn-server imm源的启动不了服务！
#rm -rf feeds/luci/applications/luci-app-openvpn-server
#git_sparse_clone main https://github.com/kiddin9/kwrt-packages luci-app-openvpn-server
# 调整 openvpn-server 到 VPN 菜单
#sed -i 's/services/vpn/g' package/luci-app-openvpn-server/luasrc/controller/*.lua
#sed -i 's/services/vpn/g' package/luci-app-openvpn-server/luasrc/model/cbi/openvpn-server/*.lua
#sed -i 's/services/vpn/g' package/luci-app-openvpn-server/luasrc/view/openvpn/*.htm

#git clone -b js https://github.com/papagaye744/luci-theme-design package/luci-theme-design

#删除库中的插件，使用自定义源中的包。
#rm -rf feeds/luci/themes/luci-theme-argon
#rm -rf feeds/luci/applications/luci-app-argon-config
#rm -rf feeds/luci/applications/luci-app-ddns-go
#rm -rf feeds/packages/net/ddns-go
#rm -rf feeds/packages/net/alist
#rm -rf feeds/luci/applications/luci-app-alist

#修改默认IP
#sed -i 's/192.168.1.1/192.168.123.1/g' package/base-files/files/bin/config_generate

#修改主机名
#sed -i "s/hostname='ImmortalWrt'/hostname='Redmi-AX6'/g" package/base-files/files/bin/config_generate

# OpenClash（用户选定启用）
git_sparse_clone master https://github.com/vernesong/OpenClash luci-app-openclash
sed -i 's/# CONFIG_PACKAGE_luci-app-openclash is not set/CONFIG_PACKAGE_luci-app-openclash=y/' .config
grep -q '^CONFIG_PACKAGE_luci-app-openclash=y' .config || echo 'CONFIG_PACKAGE_luci-app-openclash=y' >> .config

# 默认 LAN IP 改为 10.10.10.1（root 保持空密码，不设置默认密码）
sed -i 's/192.168.1.1/10.10.10.1/g' package/base-files/files/bin/config_generate

# smartdns 修复（Actions run 52706940728）：packages feed 的 smartdns 已改为 Rust 版，
# Makefile 引入 include/rust-package.mk，但本源码树无此文件，编译报 No such file / Error 2。
# .config 本就未启用 smartdns，故移除该包并强制关闭，避免 defconfig/默认依赖将其拉入编译；
# 同理移除其它引入 rust-package.mk 的 feed 包（源码树缺该文件时它们同样无法编译）。
# 不影响 OpenClash 启用、默认 IP 10.10.10.1 与 root 空密码。
if [ ! -f include/rust-package.mk ]; then
  grep -rl 'rust-package.mk' feeds/packages feeds/luci --include=Makefile 2>/dev/null | while read -r mk; do
    echo "removing feed package requiring rust-package.mk: $(dirname "$mk")"
    rm -rf "$(dirname "$mk")"
  done
  find package/feeds -xtype l -delete 2>/dev/null || true
fi
rm -rf feeds/packages/net/smartdns package/feeds/packages/smartdns
rm -rf feeds/luci/applications/luci-app-smartdns package/feeds/luci/luci-app-smartdns
sed -i -E 's/^CONFIG_PACKAGE_(smartdns|luci-app-smartdns)=y/# CONFIG_PACKAGE_\1 is not set/' .config

# ===== 精简：组网插件全部不要，代理只要 OpenClash =====
# 删除已克隆的组网/多余代理包源，避免被 defconfig 拉入；含 passwall 包源中的 smartdns
rm -rf package/openwrt-passwall package/openwrt-passwall-packages package/luci-app-passwall \
  package/openwrt-passwall-packages/smartdns \
  package/luci-app-easytier package/easytier package/easytier-noweb \
  package/luci-app-socat package/socat
# feeds 中的 smartdns / luci-app-smartdns（引用 rust-package.mk，会拉入 Rust 工具链）
rm -rf feeds/packages/net/smartdns feeds/luci/applications/luci-app-smartdns
# 剔除 package/ 下仍引用 rust-package.mk 的包（如 smartdns），防止解析时拉入 Rust
for mk in $(grep -rl 'rust-package\.mk' package --include=Makefile 2>/dev/null); do rm -rf "$(dirname "$mk")"; done
# 在 .config 中关闭 passwall 及全部子选项/底层包、组网与多余代理（保留 OpenClash）
if [ -f .config ]; then
  sed -i -E 's/^(CONFIG_PACKAGE_(luci-app-passwall[^=]*|sing-box|xray-core|chinadns-ng|geoview|haproxy|luci-app-zerotier|zerotier|luci-app-easytier|easytier[^=]*|luci-app-frpc|frpc|kmod-wireguard|wireguard-tools|luci-proto-wireguard|luci-app-socat|socat|smartdns|luci-app-smartdns|luci-app-ssr-plus[^=]*|shadowsocks[^=]*|trojan[^=]*|v2ray[^=]*|hysteria|tuic-client|naiveproxy|dns2socks|microsocks|ipt2socks|simple-obfs[^=]*))=[ym]$/# \1 is not set/' .config
  # 确保保留项启用：OpenClash、Argon、dnsmasq-full、ddns-go、UPnP、定时重启
  for p in luci-app-openclash luci-theme-argon luci-app-argon-config dnsmasq-full ddns-go luci-app-ddns-go luci-app-upnp luci-app-autoreboot; do
    if grep -q "^# CONFIG_PACKAGE_${p} is not set" .config; then
      sed -i "s/^# CONFIG_PACKAGE_${p} is not set/CONFIG_PACKAGE_${p}=y/" .config
    elif ! grep -q "^CONFIG_PACKAGE_${p}=y" .config; then
      echo "CONFIG_PACKAGE_${p}=y" >> .config
    fi
  done
fi
# 保留默认 IP 10.10.10.1 与 root 空密码
sed -i 's/192.168.1.1/10.10.10.1/g' package/base-files/files/bin/config_generate
sed -i 's|^root:[^:]*:|root::|' package/base-files/files/etc/shadow
