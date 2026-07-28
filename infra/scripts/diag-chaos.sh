#!/bin/bash
BINARY=$(find /var/lib/waagent/Microsoft.Azure.Chaos.ChaosLinuxAgent-1.0.449/bin/ -name 'ChaosLinuxAgent' 2>/dev/null | head -1)
echo "=BINARY=$BINARY"
echo "=LDD="
ldd $BINARY 2>&1
echo "=SETTINGS="
cat /var/lib/waagent/Microsoft.Azure.Chaos.ChaosLinuxAgent-1.0.449/config/1.settings 2>&1
echo "=WAAGENT-CHAOS="
grep -i chaos /var/log/waagent.log 2>/dev/null | tail -30
echo "=DONE="
