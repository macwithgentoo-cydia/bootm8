#!/bin/bash

set -Eeuo pipefail

dir="$(cd "$(dirname "$0")" && pwd)"
bins="$dir/bins"
boot="$dir/boot"

ssh_mode=0
console_mode=0
verbose_mode=0
recovery_exit=0
dfu_only=0
no_pwn=0
no_reset=0
auto_poll=0
mount_fs=0
boot_args=""
local_port=2222
device_port=22
wait_sec=8
ssh_pass="alpine"
gh_host="https://github.com"
repo_slug="Zer0xDev/Kometa"

usage() {
    echo "bootm8 - tethered boot & ssh ramdisk tool for A8 devices"
    echo "usage: bootm8 [options]"
    echo "  -ssh                  boot ramdisk and connect via ssh"
    echo "  -c                    render ssh shell on device screen (requires -ssh, forces -v)"
    echo "  -m, --mount           auto run mount_filesystems on ssh connect"
    echo "  --boot-args <args>    set custom boot-args"
    echo "  -v                    enable verbose boot (-v)"
    echo "  --dfu                 run interactive dfu countdown helper"
    echo "  -r, --recovery        exit recovery mode and reboot normally"
    echo "  -p, --port <port>     local ssh port (default: 2222)"
    echo "  -d, --device-port <p> device ssh port (default: 22)"
    echo "  -w, --wait <sec>      seconds to wait for ramdisk boot (default: 8)"
    echo "  -b, --boot-dir <dir>  custom boot files folder"
    echo "  --bins <dir>          custom binaries folder"
    echo "  --pass <password>     ssh password (default: alpine)"
    echo "  --repo <user/repo>    custom github repo for bins (default: Zer0xDev/Kometa)"
    echo "  --no-pwn              skip gaster pwn"
    echo "  --no-reset            skip gaster reset"
    echo "  -y, --yes             skip prompts when waiting for dfu"
    echo "  -h, --help            show this help"
    exit 0
}

countdown() {
    local secs="$1"
    local msg="$2"
    while [ "$secs" -gt 0 ]; do
        printf "\r%-52s [%2ds]" "$msg" "$secs"
        sleep 1
        secs=$((secs - 1))
    done
    printf "\r%-52s [done]\n" "$msg"
}

dfu_helper() {
    echo ""
    echo "dfu helper (iphone 6/6+)"
    echo "- plug your iphone into your mac via usb"
    echo "- make sure the device is powered completely off"
    read -r -p "press enter when ready to start timer..."
    echo ""
    countdown 3 "get ready..."
    countdown 10 "hold power + home buttons..."
    countdown 10 "release power, keep holding home..."
    echo ""
    echo "checking for dfu device..."
}

while [ $# -gt 0 ]; do
    case "$1" in
        -ssh)
            ssh_mode=1
            shift
            ;;
        -c)
            console_mode=1
            shift
            ;;
        -m|--mount)
            mount_fs=1
            shift
            ;;
        -v)
            verbose_mode=1
            shift
            ;;
        --dfu)
            dfu_only=1
            shift
            ;;
        --boot-args)
            if [ -z "${2:-}" ]; then
                echo "error: --boot-args requires a value"
                exit 1
            fi
            boot_args="$2"
            shift 2
            ;;
        --boot-args=*)
            boot_args="${1#*=}"
            shift
            ;;
        -r|--recovery)
            recovery_exit=1
            shift
            ;;
        -p|--port)
            local_port="${2:-}"
            shift 2
            ;;
        -d|--device-port)
            device_port="${2:-}"
            shift 2
            ;;
        -w|--wait)
            wait_sec="${2:-}"
            shift 2
            ;;
        -b|--boot-dir)
            boot="${2:-}"
            shift 2
            ;;
        --bins)
            bins="${2:-}"
            shift 2
            ;;
        --pass)
            ssh_pass="${2:-}"
            shift 2
            ;;
        --repo)
            repo_slug="${2:-}"
            shift 2
            ;;
        --no-pwn)
            no_pwn=1
            shift
            ;;
        --no-reset)
            no_reset=1
            shift
            ;;
        -y|--yes)
            auto_poll=1
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "bootm8: unknown flag: $1"
            echo "run bootm8 -h for options"
            exit 1
            ;;
    esac
done

if [ "$console_mode" -eq 1 ] && [ "$ssh_mode" -eq 0 ]; then
    echo "bootm8: -c only works with -ssh"
    exit 1
fi

if [ "$mount_fs" -eq 1 ] && [ "$ssh_mode" -eq 0 ]; then
    echo "bootm8: --mount only works with -ssh"
    exit 1
fi

if [ "$console_mode" -eq 1 ] && [ "$ssh_mode" -eq 1 ]; then
    verbose_mode=1
fi

if [ "$verbose_mode" -eq 1 ]; then
    case " $boot_args " in
        *" -v "*) ;;
        *)
            if [ -z "$boot_args" ]; then
                boot_args="-v"
            else
                boot_args="$boot_args -v"
            fi
            ;;
    esac
fi

if [ "$EUID" -ne 0 ]; then
    exec sudo /bin/bash "$0" "$@"
fi

echo "bootm8"

if [ ! -d "$bins" ]; then
    echo "bins folder missing, downloading..."
    tmp="$dir/kometa_temp"
    rm -rf "$tmp"

    git clone --depth 1 "${gh_host}/${repo_slug}.git" "$tmp"

    if [ -d "$tmp/bins" ]; then
        cp -R "$tmp/bins" "$bins"
        chmod +x "$bins"/*
        xattr -cr "$bins" 2>/dev/null || true
        echo "bins downloaded successfully"
    else
        echo "error: bins folder not found"
        rm -rf "$tmp"
        exit 1
    fi

    rm -rf "$tmp"
fi

echo "checking required tools..."

if [ ! -f "$bins/irecovery" ]; then
    echo "error: irecovery is missing from $bins"
    exit 1
fi

if [ "$dfu_only" -eq 1 ]; then
    while true; do
        dfu_helper
        if "$bins/irecovery" -q >/dev/null 2>&1; then
            echo "dfu device detected!"
            exit 0
        fi
        echo "no device detected"
        read -r -p "try again? [Y/n] " retry
        case "$retry" in
            [nN]*) exit 1 ;;
        esac
    done
fi

if [ "$recovery_exit" -eq 0 ] && [ "$no_pwn" -eq 0 ] && [ ! -f "$bins/gaster" ]; then
    echo "error: gaster is missing from $bins"
    exit 1
fi

if [ "$ssh_mode" -eq 1 ] && [ ! -f "$bins/iproxy" ]; then
    echo "error: iproxy is missing from $bins"
    exit 1
fi

if [ "$recovery_exit" -eq 1 ]; then
    echo "exiting recovery mode..."
    "$bins/irecovery" -c "setenv auto-boot true"
    "$bins/irecovery" -c "saveenv"
    "$bins/irecovery" -c "reset"
    echo "done"
    exit 0
fi

echo "checking boot files..."

req_files=("iBSS.img4" "iBEC.img4" "devicetree.img4" "kernelcache.img4")
if [ "$ssh_mode" -eq 1 ]; then
    req_files+=("ramdisk.img4")
fi

for img in "${req_files[@]}"; do
    if [ ! -s "$boot/$img" ]; then
        echo "error: missing or empty $boot/$img"
        exit 1
    fi
done

echo "checking for dfu device..."

if ! "$bins/irecovery" -q >/dev/null 2>&1; then
    echo ""
    echo "no dfu device detected"
    if [ "$auto_poll" -eq 0 ]; then
        read -r -p "launch dfu helper? [y/N] " use_helper
        case "$use_helper" in
            [yY]*)
                dfu_helper
                ;;
            *)
                echo "please put your device into dfu mode manually"
                echo "make sure:"
                echo "- your usb cable is connected"
                echo "- your device is powered off"
                echo "- you are using a working usb port"
                echo ""
                read -r -p "press enter to check again..."
                ;;
        esac
    fi

    until "$bins/irecovery" -q >/dev/null 2>&1; do
        echo "waiting for dfu device..."
        sleep 2
    done
fi

echo "device detected"
killall -9 iproxy 2>/dev/null || true

if [ "$no_pwn" -eq 0 ]; then
    echo "pwning device..."
    "$bins/gaster" pwn
    sleep 1
    if [ "$no_reset" -eq 0 ]; then
        "$bins/gaster" reset
        sleep 1
    fi
fi

echo "sending boot files..."
"$bins/irecovery" -f "$boot/iBSS.img4"
sleep 1
"$bins/irecovery" -f "$boot/iBEC.img4"
sleep 1

if [ -n "$boot_args" ]; then
    echo "setting boot-args: $boot_args"
    "$bins/irecovery" -c "setenv boot-args $boot_args"
    sleep 1
fi

"$bins/irecovery" -f "$boot/devicetree.img4"
"$bins/irecovery" -c devicetree
sleep 1

if [ "$ssh_mode" -eq 1 ]; then
    "$bins/irecovery" -f "$boot/ramdisk.img4"
    "$bins/irecovery" -c ramdisk
    sleep 1
    if [ -s "$boot/trustcache.img4" ]; then
        "$bins/irecovery" -f "$boot/trustcache.img4"
        "$bins/irecovery" -c firmware
        sleep 1
    fi
fi

"$bins/irecovery" -f "$boot/kernelcache.img4"
sleep 2

echo "booting..."
"$bins/irecovery" -c bootx

if [ "$ssh_mode" -eq 1 ]; then
    echo "waiting ${wait_sec}s for ramdisk to boot..."
    sleep "$wait_sec"
    "$bins/iproxy" "$local_port" "$device_port" >/dev/null 2>&1 &
    iproxy_pid=$!
    trap 'kill "$iproxy_pid" 2>/dev/null || true' EXIT
    sleep 2

    echo "connecting to ssh..."
    ssh_opts=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p "$local_port")

    remote_cmd=""
    if [ "$mount_fs" -eq 1 ]; then
        remote_cmd="mount_filesystems; "
    fi

    if [ "$console_mode" -eq 1 ]; then
        remote_cmd="${remote_cmd}/bin/sh -i 2>&1 | tee /dev/console"
        if [ -f "$bins/sshpass" ]; then
            "$bins/sshpass" -p "$ssh_pass" ssh -tt "${ssh_opts[@]}" root@localhost "$remote_cmd"
        else
            ssh -tt "${ssh_opts[@]}" root@localhost "$remote_cmd"
        fi
    elif [ -n "$remote_cmd" ]; then
        remote_cmd="${remote_cmd}exec /bin/sh -i"
        if [ -f "$bins/sshpass" ]; then
            "$bins/sshpass" -p "$ssh_pass" ssh -tt "${ssh_opts[@]}" root@localhost "$remote_cmd"
        else
            ssh -tt "${ssh_opts[@]}" root@localhost "$remote_cmd"
        fi
    else
        if [ -f "$bins/sshpass" ]; then
            "$bins/sshpass" -p "$ssh_pass" ssh "${ssh_opts[@]}" root@localhost
        else
            ssh "${ssh_opts[@]}" root@localhost
        fi
    fi
fi
