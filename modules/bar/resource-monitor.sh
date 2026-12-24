#!/usr/bin/env bash
# Muestreo ligero de CPU, RAM, GPU, swap/zram, red y perfil de energía.
# Una sola instancia global; entrega una línea por segundo.
set -u

sysfs="${CAPARAZON_SYSFS:-/sys}"
nvidia_load=0
nvidia_next=0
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

    # GPU AMD (amdgpu) por sysfs. Si no hay dato, queda en 0.
    gpu=
    for f in "$sysfs"/class/drm/card*/device/gpu_busy_percent; do
        if [[ -r "$f" ]]; then
            gpu=$(<"$f")
            break
        fi
    done
    # El driver de NVIDIA no publica la carga en sysfs: sólo nvidia-smi la da.
    # Se consulta cada 3 s y únicamente a las gráficas despiertas, porque en un
    # portátil híbrido nvidia-smi las encendería. Si es secundaria y está libre
    # se esperan 15 s: el driver necesita unos 10 sin consultas para apagarla.
    if [[ -z "$gpu" ]]; then
        if (( tick >= nvidia_next )); then
            nvidia_load=0
            nvidia_next=$((tick + 3))
            nvidia_wait=0
            for d in "$sysfs"/bus/pci/drivers/nvidia/*:*; do
                [[ -r "$d/power/runtime_status" ]] || continue
                [[ "$(<"$d/power/runtime_status")" == active ]] || continue
                load=$(timeout 2 nvidia-smi -i "${d##*/}" \
                    --query-gpu=utilization.gpu \
                    --format=csv,noheader,nounits 2>/dev/null | head -n 1)
                [[ "$load" =~ ^[0-9]+$ ]] || load=0
                (( load > nvidia_load )) && nvidia_load=$load
                if [[ -r "$d/boot_vga" && "$(<"$d/boot_vga")" == 0 ]]; then
                    nvidia_wait=1
                fi
            done
            if (( nvidia_wait && nvidia_load == 0 )); then
                nvidia_next=$((tick + 15))
            fi
        fi
        gpu=$nvidia_load
    fi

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
    if [[ -n "${iface:-}" ]]; then
        rx=0
        tx=0
        [[ -r "/sys/class/net/$iface/statistics/rx_bytes" ]] && read -r rx < "/sys/class/net/$iface/statistics/rx_bytes"
        [[ -r "/sys/class/net/$iface/statistics/tx_bytes" ]] && read -r tx < "/sys/class/net/$iface/statistics/tx_bytes"

        if [[ "$iface" == "${prev_iface:-}" && -n "${prev_rx:-}" && -n "${prev_tx:-}" ]]; then
            bytes=$(( (rx - prev_rx) + (tx - prev_tx) ))
            if (( bytes < 0 )); then
                bytes=0
            fi

            net=$(( bytes * 8 * 100 / (speed * 1000000) ))
            if (( net > 100 )); then
                net=100
            fi
        fi

        prev_iface=$iface
        prev_rx=$rx
        prev_tx=$tx
    fi

    # Perfil de energía, cada 6 s. Se lee directo de power-profiles-daemon
    # (3 ms); caparazon-wm arranca varios procesos de Python (0,7 s de CPU) y
    # solo se usa si ese servicio no responde.
    if (( tick % 6 == 1 )); then
        profile=$(busctl --system --timeout=1 get-property \
            net.hadess.PowerProfiles /net/hadess/PowerProfiles \
            net.hadess.PowerProfiles ActiveProfile 2>/dev/null)
        profile=${profile#s \"}
        profile=${profile%\"}
        if [[ -z "$profile" ]]; then
            profile=$(caparazon-wm power-profile 2>/dev/null \
                | sed -n 's/.*"profile": *"\([^"]*\)".*/\1/p')
        fi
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

    printf '%s %s %s %s %s %s %s\n' \
        "$cpu" "$ram" "$gpu" "$swap" "$net" "$power_profile" "$temp"
    sleep 1
done
