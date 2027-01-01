#!/usr/bin/env bash
# Temporary: what ends the emulator? Notes its memory ten times a second and
# every signal that anyone sends to it.
pid=$(pgrep -f 'qemu-system' | head -1)
echo "WATCH emulator is $pid: $(tr '\0' ' ' < /proc/$pid/cmdline | cut -c1-200)"
sudo sh -c 'cd /sys/kernel/tracing && echo 8192 > buffer_size_kb; echo > trace
echo 1 > events/signal/signal_generate/enable
echo 1 > events/sched/sched_process_exit/enable
echo 1 > tracing_on'
(
  while [ -d /proc/$pid ]; do
    echo "$(date +%T.%2N) $(grep -E 'VmRSS|VmSize|Threads|VmSwap' /proc/$pid/status | tr -s '\t ' ' ' | tr '\n' ' ') free $(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo) MB fds $(ls /proc/$pid/fd 2>/dev/null | wc -l)"
    sleep 0.1
  done
  echo "$(date +%T.%2N) gone"
) > watch.txt 2>/dev/null &
# A busy emulator: when its launcher hangs, Android would ask about it.
adb shell settings put global hide_error_dialogs 1
python3 -u tool/try_on_android.py "$@"
code=$?
sleep 1
if [ $code != 0 ]; then
  echo "WATCH its memory"; awk 'NR % 20 == 1' watch.txt | tail -30; echo ...; tail -25 watch.txt
  echo "WATCH signals"
  sudo cat /sys/kernel/tracing/trace | grep -iE 'qemu|emulator|crashpad|netsim' | grep -vE 'sig=(17|23|18|28) ' | tail -40
  echo "WATCH journal"
  sudo journalctl --since '-4min' --no-pager 2>/dev/null | grep -iE 'oom|qemu|emulator|killed|segfault|memory' | tail -20
  echo "WATCH stack"; sudo coredumpctl --no-pager info 2>/dev/null | grep -A16 'Stack trace of thread' | head -36
fi
exit $code
