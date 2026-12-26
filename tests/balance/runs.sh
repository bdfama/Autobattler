cd "$(dirname "$0")/../.."
export XDG_DATA_HOME=$(mktemp -d) # An empty save: unlocks left by tests or play change what the runs offer.
one(){ [ -n "$ONLY" ] && [[ " $ONLY " != *" $1_$2_$3 "* ]] && return; REF=1 CLS=$1 SOLO=$2 YOU=$3 N=${N:-40} timeout 580 godot --headless --path . -s tests/balance/runs.gd 2>&1 | grep "SCRIPT\|reached\|^shop\|^a\|^love" > /tmp/o_$1_$2_$3.txt; }
rm -f /tmp/o_*; one warrior 0 0 & one mage 0 0 & one warrior 1 1 & one mage 1 1 & one warrior 0 1 & wait
for f in /tmp/o_*; do python3 - $f <<'P'
import sys,re
t=open(sys.argv[1]).read(); r=eval(re.search(r'reached (\[.*\])',t)[1]); n=len(r)
print(sys.argv[1][7:-4],'act1 %d%% act2 %d%% all %d%%'%tuple(100*sum(x>k for x in r)/n for k in(10,20,30)),'median',r[n//2],'|',' '.join(re.sub(r'(a\d k\d) n=(\d+) win (\d+)% median (\d+)s p90 \d+s cards ([\d.]+)',r'\1:\3%,\4s,\5c',l) for l in sorted(t.splitlines()) if re.match(r'a\d k[02]',l)), ''.join(re.findall(r'^love.*',t,re.M)), 'ERR' if 'SCRIPT' in t else '')
print('  ',*re.findall(r'^shop .*',t,re.M))
P
done
