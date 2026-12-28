#!/usr/bin/env bash
echo "HOST: $(hostname)"
echo "USER: $(whoami)"
echo "TIME: $(date '+%H:%M:%S')"
echo "UPTIME: $(uptime -p 2>/dev/null | sed 's/up //')"
echo "LOAD: $(cut -d' ' -f1-3 /proc/loadavg)"
mem_total=$(awk '/MemTotal/{print $2}' /proc/meminfo)
mem_avail=$(awk '/MemAvailable/{print $2}' /proc/meminfo)
mem_used=$(( (mem_total - mem_avail) / 1024 ))
mem_total_m=$(( mem_total / 1024 ))
echo "MEM: ${mem_used}M/${mem_total_m}M"
echo "TASKS: $(ls /proc 2>/dev/null | grep -c '^[0-9]')"
echo "KERNEL: $(uname -r | cut -c1-24)"
