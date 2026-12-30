SPP=${SPP:-24} python3 -I -c "import sys; sys.argv=['x','--','/tmp/po/r','$1']; exec(open('/tmp/po/poster_render.py').read())" > /tmp/po/log_$1.txt 2>&1; grep -E "DONE|Error|Trace" /tmp/po/log_$1.txt
