#!/usr/bin/env bash
# Muestreo ligero de CPU, RAM, GPU, swap/zram, red y perfil de energía.
# Una sola instancia global; entrega una línea por segundo.
set -u

prev_total=
prev_idle=
prev_rx=
prev_tx=
prev_iface=
power_profile=balanced
tick=0

while true; do
    tick=$((tick + 1))

    # CPU agregada desde /proc/stat.
    read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat || break
    total=$((user + nice + system + idle + iowait + irq + softirq + steal))
    idle_total=$((idle + iowait))

    if [[ -n "${prev_total:-}" ]]; then
        delta=$((total - prev_total))
        idle_delta=$((idle_total - prev_idle))
        if (( delta > 0 )); then
            cpu=$((100 * (delta - idle_delta) / delta))
        else
            cpu=0
        fi
    else
        cpu=0
    fi

    prev_total=$total
    prev_idle=$idle_total

    # RAM y swap/zram desde /proc/meminfo sin subshells ni awk.
    mem_total=0
    mem_available=0
    swap_total=0
    swap_free=0
    while IFS=": " read -r key val _; do
        case "$key" in
            MemTotal) mem_total=$val ;;
            MemAvailable) mem_available=$val ;;
            SwapTotal) swap_total=$val ;;
            SwapFree) swap_free=$val ;;
        esac
    done < /proc/meminfo

    if (( mem_total > 0 )); then
        ram=$((100 * (mem_total - mem_available) / mem_total))
    else
        ram=0
    fi

    if (( swap_total > 0 )); then
        swap=$((100 * (swap_total - swap_free) / swap_total))
    else
        swap=0
    fi

    # GPU AMD (amdgpu). Si no hay dato, queda en 0.
    gpu=0
    for f in /sys/class/drm/card*/device/gpu_busy_percent; do
        if [[ -r "$f" ]]; then
            gpu=$(<"$f")
            break
        fi
    done

    # Red: interfaz por defecto en cache (evita llamar a ip/awk cada segundo).
    if [[ -z "${iface:-}" || ! -d "/sys/class/net/$iface" ]]; then
        iface=""
        if [[ -r /proc/net/route ]]; then
            while read -r ifn dest _; do
                if [[ "$dest" == "00000000" ]]; then
                    iface="$ifn"
                    break
                fi
            done < /proc/net/route
        fi
        if [[ -z "$iface" ]]; then
            for d in /sys/class/net/*; do
                bn="${d##*/}"
                if [[ "$bn" != "lo" && "$bn" != "*" ]]; then
                    iface="$bn"
                    break
                fi
            done
        fi

        speed=1000
        if [[ -n "${iface:-}" && -r "/sys/class/net/$iface/speed" ]]; then
            read -r speed < "/sys/class/net/$iface/speed" 2>/dev/null || speed=1000
            if ! [[ "$speed" =~ ^[0-9]+$ ]] || (( speed <= 0 )); then
                speed=1000
            fi
        fi
    fi

    net=0
    rx_rate=0
    tx_rate=0
    if [[ -n "${iface:-}" ]]; then
        rx=0
        tx=0
        [[ -r "/sys/class/net/$iface/statistics/rx_bytes" ]] && read -r rx < "/sys/class/net/$iface/statistics/rx_bytes"
        [[ -r "/sys/class/net/$iface/statistics/tx_bytes" ]] && read -r tx < "/sys/class/net/$iface/statistics/tx_bytes"

        if [[ "$iface" == "${prev_iface:-}" && -n "${prev_rx:-}" && -n "${prev_tx:-}" ]]; then
            rx_rate=$(( rx - prev_rx ))
            tx_rate=$(( tx - prev_tx ))
            (( rx_rate < 0 )) && rx_rate=0
            (( tx_rate < 0 )) && tx_rate=0
            bytes=$(( rx_rate + tx_rate ))

            # Escala por tramos para que el tráfico bajo también mueva el anillo:
            # 0-100 KB/s -> 1-20 %, 100 KB/s-1 MB/s -> 20-45 %,
            # 1-10 MB/s -> 45-75 %, 10 MB/s-velocidad del enlace -> 75-100 %.
            if (( bytes <= 0 )); then
                net=0
            elif (( bytes <= 102400 )); then
                net=$(( 1 + bytes * 19 / 102400 ))
            elif (( bytes <= 1048576 )); then
                net=$(( 20 + (bytes - 102400) * 25 / 946176 ))
            elif (( bytes <= 10485760 )); then
                net=$(( 45 + (bytes - 1048576) * 30 / 9437184 ))
            else
                max_bytes=$(( speed * 125000 ))
                (( max_bytes <= 10485760 )) && max_bytes=125000000
                net=$(( 75 + (bytes - 10485760) * 25 / (max_bytes - 10485760) ))
                (( net > 100 )) && net=100
            fi
        fi

        prev_iface=$iface
        prev_rx=$rx
        prev_tx=$tx
    fi

    # Perfil de energía; lo consulta caparazon-wm (Solid en Plasma,
    # power-profiles-daemon en niri) cada 6 s para ahorrar CPU y D-Bus.
    if (( tick % 6 == 1 )); then
        profile=$(caparazon-wm power-profile 2>/dev/null \
            | sed -n 's/.*"profile": *"\([^"]*\)".*/\1/p')
        case "$profile" in
            performance|balanced|power-saver) power_profile=$profile ;;
        esac
    fi

    # Temperatura de la CPU: sensor k10temp/corelist de /sys/class/hwmon.
    # Se mide en miligrados; el script entrega los grados.
    temp=0
    for h in /sys/class/hwmon/hwmon*; do
        name=""
        [[ -r "$h/name" ]] && read -r name < "$h/name"
        case "$name" in
            coretemp|k10temp|zenpower)
                if [[ -r "$h/temp1_input" ]]; then
                    read -r milli < "$h/temp1_input"
                    temp=$((milli / 1000))
                fi
                break
                ;;
        esac
    done

    printf '%s %s %s %s %s %s %s %s %s\n' \
        "$cpu" "$ram" "$gpu" "$swap" "$net" "$power_profile" "$temp" \
        "$rx_rate" "$tx_rate"
    sleep 1
done
